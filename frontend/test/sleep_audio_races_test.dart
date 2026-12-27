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
  Completer<void>? pausing;
  Completer<void>? stopping;

  @override
  Future<void> pause({required int generation}) async {
    await super.pause(generation: generation);
    await pausing?.future;
  }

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
  late FakeAppClock clock;
  late SessionAuthState live;
  late List<SleepSessionResult> results;

  setUp(() {
    engine = _DelayedEngine();
    store = _DelayedStore();
    live = _authorized;
    results = [];
    clock = FakeAppClock.fromBeijing(2026, 12, 26, 21);
    audio = SleepAudioController(
      clock: clock,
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
    'C03: timer finishing during the stop query keeps the new tier',
    () async {
      await audio.playOrResume();
      final gen = audio.currentGeneration;
      final end = audio.totalMs;
      final position = Completer<int?>();
      engine.position = position;
      final changing = audio.confirmChangeTimerMinutes(15);
      await emit(
        SleepEngineEventType.completed,
        generation: gen,
        playedMs: end,
      );
      position.complete(end);
      await changing;
      expect(results.single.endReason, SleepEndReason.timerEnded);
      expect(results.single.seconds, 1800);
      expect(audio.selectedMinutes, 15);
      expect(audio.state, SleepPlaybackState.idle);
      expect(engine.startCallCount, 1);
    },
  );

  test(
    'C03: an old change request cannot reset a replacement session',
    () async {
      await audio.playOrResume();
      final end = audio.totalMs;
      final position = Completer<int?>();
      engine.position = position;
      final changing = audio.confirmChangeTimerMinutes(15);
      await emit(SleepEngineEventType.completed, playedMs: end);
      await audio.playOrResume();
      final replacement = audio.sessionId;
      position.complete(end);
      await changing;
      expect(audio.sessionId, replacement);
      expect(audio.selectedMinutes, 30);
      expect(audio.isPlaying, isTrue);
      expect(results, hasLength(1));
    },
  );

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

  for (final type in [
    SleepEngineEventType.interrupted,
    SleepEngineEventType.failed,
  ]) {
    test('C04: ${type.name} before resume ack keeps paused progress', () async {
      await audio.playOrResume();
      await progress(299999);
      await audio.pause();
      final id = audio.sessionId;
      final ack = Completer<SleepEngineStartAck>();
      engine.pendingStartCompleter = ack;
      final resuming = audio.playOrResume();
      await emit(type, playedMs: 300001);
      ack.complete(const SleepEngineStartAck(accepted: true, playedMs: 300001));
      expect(await resuming, isFalse);
      expect(audio.sessionId, id);
      expect(audio.playedMs, 299999);
      final raw = store.readString(kSleepRecoveryStorageKey)!;
      expect(jsonDecode(raw)['confirmedPlayedMs'], 299999);
      expect((await audio.stop())!.isQualified, isFalse);
    });
  }

  for (final type in [
    SleepEngineEventType.paused,
    SleepEngineEventType.interrupted,
    SleepEngineEventType.completed,
    SleepEngineEventType.failed,
  ]) {
    test(
      'C05: ${type.name} confirms a frame even if pause query times out',
      () async {
        await audio.playOrResume();
        final atEnd = type == SleepEngineEventType.completed;
        final confirmed = atEnd ? audio.totalMs : 300012;
        await progress(confirmed - 100);
        final position = Completer<int?>();
        engine.position = position;
        final pausing = audio.pause();
        await emit(type, playedMs: confirmed);
        position.complete(null);
        await pausing;
        expect(audio.playedMs, confirmed);
        if (atEnd) {
          expect(audio.isEnded, isTrue);
          expect(results.single.endReason, SleepEndReason.timerEnded);
        } else {
          expect(audio.isPaused, isTrue);
          await emit(type, playedMs: confirmed + 1000);
          expect(audio.playedMs, confirmed);
          expect((await audio.stop())!.seconds, 300);
        }
        expect(results.single.isQualified, isTrue);
        expect(engine.startCallCount, 1);
      },
    );
  }

  test('C05: a buffering pause cannot add an unconfirmed frame', () async {
    await audio.playOrResume();
    await progress(299999);
    await emit(SleepEngineEventType.bufferingChanged, buffering: true);
    final barrier = Completer<void>();
    engine.pausing = barrier;
    final pausing = audio.pause();
    await emit(SleepEngineEventType.paused, playedMs: 300000);
    barrier.complete();
    await pausing;
    expect(audio.buffering, isFalse);
    expect(audio.playedMs, 299999);
    expect((await audio.stop())!.isQualified, isFalse);
  });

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

  for (final resume in [false, true]) {
    test('C05: rapid pause then ${resume ? "resume" : "stop"} keeps the exact '
        'confirmed position', () async {
      await audio.playOrResume();
      await progress(299900);
      final id = audio.sessionId;
      final position = Completer<int?>();
      engine.position = position;
      final pausing = audio.pause();
      final action = resume ? audio.playOrResume() : audio.stop();
      await Future<void>.delayed(Duration.zero);
      position.complete(300012);
      await pausing;
      await action;
      if (resume) {
        expect(audio.isPlaying, isTrue);
        expect(engine.lastStartOffsetMs, 300012);
        expect(audio.sessionId, id);
        await audio.stop();
      }
      expect(results.single.sessionId, id);
      expect(results.single.seconds, 300);
      expect(results.single.isQualified, isTrue);
    });
  }

  test(
    'C05: reaching the timer at pause cannot restart the finished audio',
    () async {
      await audio.playOrResume();
      final position = Completer<int?>();
      engine.position = position;
      final pausing = audio.pause();
      final resuming = audio.playOrResume();
      position.complete(audio.totalMs);
      await pausing;
      expect(await resuming, isFalse);
      expect(audio.isEnded, isTrue);
      expect(results.single.endReason, SleepEndReason.timerEnded);
      expect(engine.startCallCount, 1);
    },
  );

  for (final type in [
    SleepEngineEventType.paused,
    SleepEngineEventType.interrupted,
  ]) {
    test('C10: ${type.name} on the last frame ends the timer once', () async {
      await audio.playOrResume();
      final gen = audio.currentGeneration;
      await progress(audio.totalMs - 20);
      await emit(type, playedMs: audio.totalMs);
      await emit(
        SleepEngineEventType.completed,
        generation: gen,
        playedMs: audio.totalMs,
      );
      expect(audio.isEnded, isTrue);
      expect(results.single.endReason, SleepEndReason.timerEnded);
      expect(results.single.seconds, 1800);
      expect(engine.startCallCount, 1);
    });
  }

  test('C06: pending pause cannot resume after sign-out', () async {
    await audio.playOrResume();
    final position = Completer<int?>();
    engine.position = position;
    final pausing = audio.pause();
    final resuming = audio.playOrResume();
    await transition(const SessionAuthState.guest());
    position.complete(301000);
    await pausing;
    expect(await resuming, isFalse);
    expect(audio.state, SleepPlaybackState.idle);
    expect(engine.startCallCount, 1);
    expect(results, isEmpty);
    expect(store.readString(kSleepRecoveryStorageKey), isNull);
  });

  test(
    'C06: expiry exactly at 300s blocks the next checkpoint and save',
    () async {
      await transition(
        _authorized.copyWith(
          sessionExpiresAtMs: clock.nowUtc().millisecondsSinceEpoch + 300000,
        ),
      );
      await audio.playOrResume();
      clock.advance(const Duration(milliseconds: 299999));
      await progress(299999);
      expect(audio.saveEligible, isTrue);
      final key = kSleepRecoveryStorageKey;
      final previous = store.readString(key);
      expect(previous, isNotNull);
      clock.advance(const Duration(milliseconds: 1));
      await progress(300000);
      await audio.handleAppLifecycleState(AppLifecycleState.paused);
      expect(store.readString(key), previous);
      expect(audio.saveEligible, isFalse);
      expect(audio.saveNoticeText, contains('不保存播放记录'));
      final result = (await audio.stop())!;
      expect(result.isQualified, isTrue);
      expect(result.saveOutcome, SleepSaveOutcome.ineligibleGuestOrRevoked);
      expect(results.single.saveEligible, isFalse);
      expect(store.readString(key), isNull);
    },
  );

  test(
    'C06: same-account re-login after expiry only qualifies a new segment',
    () async {
      await transition(
        _authorized.copyWith(
          sessionExpiresAtMs: clock.nowUtc().millisecondsSinceEpoch + 300000,
        ),
      );
      await audio.playOrResume();
      clock.advance(const Duration(seconds: 300));
      await progress(300000);
      expect(audio.saveEligible, isFalse);
      live = _authorized; // The new token can precede the transition hook.
      expect(audio.saveEligible, isFalse);
      await transition(_authorized);
      expect(audio.isPlaying, isTrue);
      expect(store.readString(kSleepRecoveryStorageKey), isNull);
      expect((await audio.stop())!.saveEligible, isFalse);
      expect(results.single.saveEligible, isFalse);

      await audio.playOrResume();
      await progress(300000);
      expect((await audio.stop())!.saveEligible, isTrue);
    },
  );

  for (final replace in [false, true]) {
    test('C06: expiry during native stop (replacement=$replace)', () async {
      await transition(
        _authorized.copyWith(
          sessionExpiresAtMs: clock.nowUtc().millisecondsSinceEpoch + 301001,
        ),
      );
      await audio.playOrResume();
      clock.advance(const Duration(seconds: 301));
      await progress(301000);
      final stopping = Completer<void>();
      engine.stopping = stopping;
      final settling = audio.stop();
      await Future<void>.delayed(Duration.zero);
      expect(audio.isEnded, isTrue);
      if (replace) {
        audio.selectTimerMinutesDirect(15);
        await audio.playOrResume();
      }
      final replacementId = audio.sessionId;
      clock.advance(const Duration(milliseconds: 1));
      stopping.complete();
      final result = (await settling)!;
      expect(result.totalSec, 1800);
      expect(result.saveEligible, isFalse);
      expect(result.feedbackText, '这段播放未保存');
      expect(results, isEmpty);
      if (replace) {
        expect(audio.sessionId, replacementId);
        expect(audio.isPlaying, isTrue);
        expect(audio.lastResult, isNull);
      } else {
        expect(audio.lastResult, same(result));
        expect(audio.saveNoticeText, '这段播放未保存');
      }
    });
  }

  test('C06: receiving an expired session clears the current snapshot', () async {
    await audio.playOrResume();
    expect(store.readString(kSleepRecoveryStorageKey), isNotNull);
    await transition(
      _authorized.copyWith(
        sessionExpiresAtMs: clock.nowUtc().millisecondsSinceEpoch,
      ),
    );
    expect(store.readString(kSleepRecoveryStorageKey), isNull);
    await transition(_authorized);
    await progress(300000);
    expect((await audio.stop())!.saveEligible, isFalse);
  });

  test(
    'C06: expiry during load cannot bind a late start to a new login',
    () async {
      await transition(
        _authorized.copyWith(
          sessionExpiresAtMs: clock.nowUtc().millisecondsSinceEpoch + 100,
        ),
      );
      final ack = Completer<SleepEngineStartAck>();
      engine.pendingStartCompleter = ack;
      final starting = audio.playOrResume();
      clock.advance(const Duration(milliseconds: 100));
      ack.complete(const SleepEngineStartAck(accepted: true, playedMs: 0));
      expect(await starting, isTrue);
      expect(audio.saveEligible, isFalse);
      await transition(_authorized);
      await progress(300000);
      expect(store.readString(kSleepRecoveryStorageKey), isNull);
      expect((await audio.stop())!.saveEligible, isFalse);
    },
  );

  test('C08: an expired cold start discards recovery without replay', () async {
    await audio.playOrResume();
    await progress(300000);
    final saved = store.readString(kSleepRecoveryStorageKey)!;
    await audio.stop();
    await store.writeString(kSleepRecoveryStorageKey, saved);
    final restarted = SleepAudioController(
      clock: clock,
      store: store,
      engine: engine,
      authState: _authorized.copyWith(
        sessionExpiresAtMs: clock.nowUtc().millisecondsSinceEpoch,
      ),
      onSessionSettled: results.add,
    );
    addTearDown(restarted.dispose);
    expect(await restarted.restoreFromStorageIfAuthorized(), isFalse);
    expect(restarted.state, SleepPlaybackState.idle);
    expect(engine.startCallCount, 1);
    expect(results, hasLength(1));
    expect(store.readString(kSleepRecoveryStorageKey), isNull);
  });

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

  test(
    'C08: a discarded snapshot cannot resurrect a settled segment',
    () async {
      await audio.playOrResume();
      await progress(305000);
      final raw = store.readString(kSleepRecoveryStorageKey)!;
      await audio.stop();
      expect(audio.selectTimerMinutesDirect(15), isTrue);
      await store.writeString(kSleepRecoveryStorageKey, raw);
      expect(await audio.restoreFromStorageIfAuthorized(), isFalse);
      expect(audio.hasActiveSession, isFalse);
      expect(audio.selectedMinutes, 15);
      expect(store.readString(kSleepRecoveryStorageKey), isNull);
      expect(results, hasLength(1));
    },
  );

  test(
    'C08: new playback after recovery can settle in the same millisecond',
    () async {
      await audio.playOrResume();
      final restarted = SleepAudioController(
        clock: clock,
        store: store,
        engine: engine,
        authState: live,
      );
      addTearDown(restarted.dispose);
      expect(await restarted.restoreFromStorageIfAuthorized(), isTrue);
      final interrupted = restarted.lastResult!;
      expect(await restarted.playOrResume(), isTrue);
      expect(restarted.sessionId, isNot(interrupted.sessionId));
      expect(await restarted.stop(), isNotNull);
      expect(restarted.isEnded, isTrue);
    },
  );

  for (final (sessionId, start) in [
    ('sleep-bad-start', '2027-01-01T00:00:00.000Z'),
    ('sleep-bad-start', '2026-02-31T00:00:00.000Z'),
    ('sleep-bad-start', '2026-12-26T12:59:59.000Z'),
    ('sleep-bad-start', '1969-12-31T23:00:00.000Z'),
    ('x' * 65, '2026-12-26T12:00:00.000Z'),
    ('   ', '2026-12-26T12:00:00.000Z'),
  ]) {
    test('C08: reject invalid recovery ($sessionId, $start)', () async {
      final snapshot = SleepRecoverySnapshot(
        accountId: _authorized.accountId!,
        sessionId: sessionId,
        trackId: kDefaultSleepTrackId,
        totalSec: 900,
        startedAtUtcIso: start,
        confirmedPlayedMs: 305000,
        canSaveAtStart: true,
        consentVersion: _authorized.consentVersion,
      );
      await store.writeString(
        kSleepRecoveryStorageKey,
        jsonEncode(snapshot.toJson()),
      );
      expect(await audio.restoreFromStorageIfAuthorized(), isFalse);
      expect(audio.hasActiveSession, isFalse);
      expect(store.readString(kSleepRecoveryStorageKey), isNull);
      expect(results, isEmpty);
      expect(engine.startCallCount, 0);
    });
  }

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
