import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_controller.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_engine.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_models.dart';
import 'package:mochi_fit_sleep/core/session/session_auth_state.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';

import 'helpers/fake_clock.dart';
import 'helpers/fake_sleep_audio_engine.dart';

const _authorized = SessionAuthState(
  accountId: 'sleep-a',
  isLoggedIn: true,
  saveEnabled: true,
);

class _DelayedEngine extends FakeSleepAudioEngine {
  Completer<int?>? position;
  Completer<void>? stopping;

  @override
  Future<int?> currentPlayedMs() => position?.future ?? super.currentPlayedMs();

  @override
  Future<void> stop({required int generation}) async {
    await super.stop(generation: generation);
    await stopping?.future;
  }
}

class _DelayedStore extends InMemoryKeyValueStore {
  Completer<void>? writeBarrier;

  @override
  Future<void> writeString(String key, String value) async {
    await writeBarrier?.future;
    await super.writeString(key, value);
  }
}

void main() {
  late _DelayedEngine engine;
  late _DelayedStore store;
  late SleepAudioController audio;
  late SessionAuthState live;
  late List<SleepSessionResult> results;

  setUp(() {
    engine = _DelayedEngine();
    store = _DelayedStore();
    live = _authorized;
    results = [];
    audio = SleepAudioController(
      clock: FakeAppClock.fromBeijing(2026, 12, 26, 21),
      store: store,
      engine: engine,
      authState: live,
      readAuthState: () => live,
      onSessionSettled: results.add,
    );
  });

  tearDown(() async {
    audio.dispose();
    await engine.dispose();
  });

  Future<void> emit(
    SleepEngineEventType type, {
    int? generation,
    int? playedMs,
    bool? buffering,
    String? command,
  }) async {
    engine.emit(
      SleepAudioEngineEvent(
        type: type,
        generation: generation ?? audio.currentGeneration,
        playedMs: playedMs,
        buffering: buffering,
        remoteCommand: command,
      ),
    );
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> progress(int ms) =>
      emit(SleepEngineEventType.progress, playedMs: ms);

  Future<void> transition(SessionAuthState next) {
    live = next;
    return audio.updateAuthState(next);
  }

  for (final minutes in [15, 30, 60]) {
    test(
      'C09 controller: ${minutes}m fade, pause and single settlement',
      () async {
        final end = minutes * 60000;
        expect(audio.selectTimerMinutesDirect(minutes), isTrue);
        await audio.playOrResume();
        expect(engine.lastStartTotalMs, end);
        await progress(end - 15001);
        expect(audio.isInFadeOutWindow, isFalse);
        expect(audio.currentFadeGain(), 1.0);
        await progress(end - 15000);
        expect(audio.isInFadeOutWindow, isTrue);
        await progress(end - 7500);
        expect(audio.currentFadeGain(), 0.5);
        await emit(SleepEngineEventType.interrupted, playedMs: end - 7500);
        expect(audio.isPaused, isTrue);
        await progress(end);
        expect(audio.currentFadeGain(), 0.5);
        expect(engine.startCallCount, 1);
        await audio.playOrResume();
        expect(engine.lastStartOffsetMs, end - 7500);
        final gen = audio.currentGeneration;
        await progress(end);
        await emit(
          SleepEngineEventType.completed,
          generation: gen,
          playedMs: end,
        );
        await audio.handleAppLifecycleState(AppLifecycleState.paused);
        expect(audio.isEnded, isTrue);
        expect(audio.hasActiveSession, isFalse);
        expect(audio.currentFadeGain(), 0);
        expect(results.single.endReason, SleepEndReason.timerEnded);
        expect(results.single.seconds, minutes * 60);
        expect(engine.startCallCount, 2);
        expect(store.readString(kSleepRecoveryStorageKey), isNull);
        expect(audio.isBackgroundPromiseEnabled, isFalse);
      },
    );
  }

  test(
    'C04: a late start ack and remote stop cannot stop a newer session',
    () async {
      final ack = Completer<SleepEngineStartAck>();
      engine.pendingStartCompleter = ack;
      final starting = audio.playOrResume();
      final oldGen = audio.currentGeneration;
      await audio.cancelLoading();
      engine.pendingStartCompleter = null;
      await audio.playOrResume();
      ack.complete(const SleepEngineStartAck(accepted: true, playedMs: 0));
      expect(await starting, isFalse);
      expect(engine.lastStopGeneration, oldGen);
      await emit(
        SleepEngineEventType.remoteCommand,
        generation: oldGen,
        command: 'stop',
      );
      expect(audio.isPlaying, isTrue);
      await emit(SleepEngineEventType.remoteCommand, command: 'pause');
      await emit(
        SleepEngineEventType.remoteCommand,
        generation: oldGen,
        command: 'play',
      );
      expect(audio.isPaused, isTrue);
      expect(engine.startCallCount, 2);
      expect(results, isEmpty);
    },
  );

  test(
    'C05: hardware confirms 300s between periodic progress events',
    () async {
      await audio.playOrResume();
      await progress(299900);
      engine.reportedPlayedMs = 300012;
      final result = (await audio.stop())!;
      expect(result.seconds, 300);
      expect(result.endedAtMs - result.startAtMs, greaterThanOrEqualTo(300000));
      await audio.playOrResume();
      await progress(299900);
      await audio.pause();
      expect(audio.playedMs, 300012);
      await audio.playOrResume();
      expect(engine.lastStartOffsetMs, 300012);
      expect((await audio.stop())!.isQualified, isTrue);
    },
  );

  test(
    'C06: revocation during first load sticks after reauthorization',
    () async {
      final ack = Completer<SleepEngineStartAck>();
      engine.pendingStartCompleter = ack;
      final starting = audio.playOrResume();
      await transition(_authorized.copyWith(saveEnabled: false));
      await transition(_authorized);
      ack.complete(const SleepEngineStartAck(accepted: true, playedMs: 0));
      expect(await starting, isTrue);
      await progress(305000);
      expect(store.readString(kSleepRecoveryStorageKey), isNull);
      expect((await audio.stop())!.saveEligible, isFalse);
    },
  );

  test('C06: slow writes cannot recreate a revoked recovery file', () async {
    await audio.playOrResume();
    final write = Completer<void>();
    store.writeBarrier = write;
    await progress(299000);
    final revoked = transition(_authorized.copyWith(saveEnabled: false));
    write.complete();
    await revoked;
    await transition(_authorized);
    await progress(310000);
    await audio.handleAppLifecycleState(AppLifecycleState.paused);
    expect(store.readString(kSleepRecoveryStorageKey), isNull);
    expect((await audio.stop())!.saveEligible, isFalse);
  });

  test(
    'C06: live account changes while settlement is awaiting native stop',
    () async {
      await audio.playOrResume();
      await progress(301000);
      final stopping = Completer<void>();
      engine.stopping = stopping;
      final settling = audio.stop();
      await Future<void>.delayed(Duration.zero);
      expect(audio.isEnded, isTrue);
      // AuthController has changed but its transition hook is still pending.
      live = _authorized.copyWith(accountId: 'sleep-b');
      stopping.complete();
      await settling;
      expect(results, isEmpty);
      await audio.updateAuthState(live);
      expect(audio.state, SleepPlaybackState.idle);
      expect(store.readString(kSleepRecoveryStorageKey), isNull);
    },
  );

  test(
    'C08: recovery rejects a revoked and subsequently renewed consent',
    () async {
      await audio.playOrResume();
      await progress(308000);
      final raw = store.readString(kSleepRecoveryStorageKey)!;
      expect(jsonDecode(raw)['consentVersion'], _authorized.consentVersion);
      await audio.stop();
      await store.writeString(kSleepRecoveryStorageKey, raw);
      final restarted = SleepAudioController(
        clock: FakeAppClock.fromBeijing(2026, 12, 26, 22),
        store: store,
        engine: engine,
        authState: _authorized.copyWith(consentVersion: 3),
      );
      addTearDown(restarted.dispose);
      expect(await restarted.restoreFromStorageIfAuthorized(), isFalse);
      expect(store.readString(kSleepRecoveryStorageKey), isNull);
      expect(engine.startCallCount, 1);
    },
  );

  for (final versioned in [true, false]) {
    test(
      'C08: interrupted upload needs matching consent (versioned=$versioned)',
      () async {
        final data = SleepRecoverySnapshot(
          accountId: _authorized.accountId!,
          sessionId: 'sleep-interrupted',
          trackId: kDefaultSleepTrackId,
          totalSec: 1800,
          startedAtUtcIso: DateTime.utc(2026, 12, 26, 12).toIso8601String(),
          confirmedPlayedMs: 308000,
          canSaveAtStart: true,
          consentVersion: versioned ? _authorized.consentVersion : null,
        );
        await store.writeString(
          kSleepRecoveryStorageKey,
          jsonEncode(data.toJson()),
        );
        expect(await audio.restoreFromStorageIfAuthorized(), isTrue);
        expect(results.single.seconds, 308);
        expect(results.single.saveEligible, versioned);
        expect(results.single.interrupted, isTrue);
        expect(engine.startCallCount, 0);
        expect(await audio.restoreFromStorageIfAuthorized(), isFalse);
      },
    );
  }

  test(
    'C10: late lifecycle position does not advance a replacement session',
    () async {
      await audio.playOrResume();
      final position = Completer<int?>();
      engine.position = position;
      final resuming = audio.handleAppLifecycleState(AppLifecycleState.resumed);
      engine.position = null;
      await audio.stop();
      await audio.playOrResume();
      position.complete(601000);
      await resuming;
      expect(audio.playedMs, 0);
      expect(audio.isPlaying, isTrue);
    },
  );

  test(
    'C10: buffering and incomplete callbacks cannot fabricate playback',
    () async {
      await audio.playOrResume();
      await progress(299900);
      await emit(SleepEngineEventType.bufferingChanged, buffering: true);
      await emit(SleepEngineEventType.started, playedMs: 350000);
      await emit(SleepEngineEventType.completed, playedMs: audio.totalMs);
      expect(audio.isPlaying, isTrue);
      expect(audio.playedMs, 299900);
      await emit(SleepEngineEventType.bufferingChanged, buffering: false);
      await emit(SleepEngineEventType.completed);
      expect(results, isEmpty);
      expect((await audio.stop())!.isQualified, isFalse);
    },
  );
}
