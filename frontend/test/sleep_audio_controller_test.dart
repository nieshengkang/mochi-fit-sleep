import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_controller.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_engine.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_models.dart';
import 'package:mochi_fit_sleep/core/session/session_auth_state.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/features/workout/workout_controller.dart';
import 'package:mochi_fit_sleep/features/workout/workout_models.dart';

import 'helpers/fake_clock.dart';
import 'helpers/fake_sleep_audio_engine.dart';

void main() {
  const authorizedAuth = SessionAuthState(
    isLoggedIn: true,
    saveEnabled: true,
    accountId: 'acc-1',
  );

  test('C01 & C02: default 30m idle, starts session only after ack, pauses without losing sessionId', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 19, 22, 0);
    final store = InMemoryKeyValueStore();
    final engine = FakeSleepAudioEngine();
    final controller = SleepAudioController(
      clock: clock,
      store: store,
      engine: engine,
      authState: const SessionAuthState.guest(),
    );
    addTearDown(() async {
      controller.dispose();
      await engine.dispose();
    });

    expect(controller.state, SleepPlaybackState.idle);
    expect(controller.selectedMinutes, 30);
    expect(controller.sessionId, isNull);
    expect(controller.isBackgroundPromiseEnabled, isFalse);

    final started = await controller.playOrResume();
    expect(started, isTrue);
    expect(controller.state, SleepPlaybackState.playing);
    final firstId = controller.sessionId;
    expect(firstId, isNotNull);

    // Advance 95 seconds via engine progress.
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.progress,
      generation: controller.currentGeneration,
      playedMs: 95000,
      buffering: false,
    ));
    await Future<void>.delayed(Duration.zero);
    expect(controller.elapsedSeconds, 95);

    // Pause keeps sessionId and ignores wall-clock drift.
    await controller.pause();
    expect(controller.state, SleepPlaybackState.paused);
    clock.advance(const Duration(minutes: 10));
    expect(controller.elapsedSeconds, 95);

    // Resume keeps exact same sessionId and starts from 95s offset.
    final resumed = await controller.playOrResume();
    expect(resumed, isTrue);
    expect(controller.sessionId, firstId);
    expect(engine.lastStartIsResume, isTrue);
    expect(engine.lastStartOffsetMs, 95000);
  });

  test('C03: changing tier during active session requires confirm, settles old once, resets new tier to idle', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 19, 22, 10);
    final store = InMemoryKeyValueStore();
    final engine = FakeSleepAudioEngine();
    final controller = SleepAudioController(
      clock: clock,
      store: store,
      engine: engine,
      authState: authorizedAuth,
    );
    addTearDown(() async {
      controller.dispose();
      await engine.dispose();
    });

    // In idle, direct change to 60m works without confirmation; repeating is a no-op.
    expect(controller.selectTimerMinutesDirect(60), isTrue);
    expect(controller.selectedMinutes, 60);
    expect(controller.selectTimerMinutesDirect(60), isTrue);

    expect(controller.selectTimerMinutesDirect(30), isTrue);
    await controller.playOrResume();
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.progress,
      generation: controller.currentGeneration,
      playedMs: 310000,
      buffering: false,
    ));
    await Future<void>.delayed(Duration.zero);

    // Direct tier switch must be rejected while playing.
    expect(controller.requiresConfirmToChangeTimer, isTrue);
    expect(controller.selectTimerMinutesDirect(15), isFalse);
    expect(controller.selectedMinutes, 30);

    // Confirm settles old 310s session once and switches to 15m idle (no auto-play).
    final settled = await controller.confirmChangeTimerMinutes(15);
    expect(settled, isNotNull);
    expect(settled!.seconds, 310);
    expect(settled.endReason, SleepEndReason.manualStop);
    expect(settled.saveOutcome, SleepSaveOutcome.pendingLocalIntegration);
    expect(controller.state, SleepPlaybackState.idle);
    expect(controller.selectedMinutes, 15);
    expect(controller.sessionId, isNull);
    expect(controller.playedMs, 0);

    // Duplicate confirm/stop cannot re-settle.
    expect(await controller.stop(), isNull);
  });

  test('C04: first-load fail leaves no session, cancel drops late ack, recovery fail keeps confirmed seconds', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 19, 22, 20);
    final store = InMemoryKeyValueStore();
    final engine = FakeSleepAudioEngine(autoAcceptStart: false);
    final controller = SleepAudioController(
      clock: clock,
      store: store,
      engine: engine,
    );
    addTearDown(() async {
      controller.dispose();
      await engine.dispose();
    });

    // First-load failure creates no sessionId and zero elapsed time.
    final ok = await controller.playOrResume();
    expect(ok, isFalse);
    expect(controller.state, SleepPlaybackState.failed);
    expect(controller.sessionId, isNull);
    expect(controller.isRecoveryFailure, isFalse);
    expect(controller.elapsedSeconds, 0);

    // Late start ack arriving after cancelLoading must be ignored and stopped.
    final delayedAck = Completer<SleepEngineStartAck>();
    engine.pendingStartCompleter = delayedAck;
    final startFuture = controller.playOrResume();
    expect(controller.state, SleepPlaybackState.loading);
    final stopsBeforeCancel = engine.stopCallCount;

    await controller.cancelLoading();
    expect(controller.state, SleepPlaybackState.idle);
    expect(controller.sessionId, isNull);
    expect(engine.stopCallCount, stopsBeforeCancel + 1);

    delayedAck.complete(const SleepEngineStartAck(accepted: true, playedMs: 12000));
    expect(await startFuture, isFalse);
    expect(controller.state, SleepPlaybackState.idle);
    expect(controller.sessionId, isNull);
    expect(engine.stopCallCount, stopsBeforeCancel + 2);

    // Successful start, advance 120s, pause, then fail on resume -> retains sessionId and 120s.
    engine.pendingStartCompleter = null;
    engine.autoAcceptStart = true;
    expect(await controller.playOrResume(), isTrue);
    final activeId = controller.sessionId!;
    final staleGen = controller.currentGeneration;
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.progress,
      generation: staleGen,
      playedMs: 120000,
      buffering: false,
    ));
    await Future<void>.delayed(Duration.zero);
    await controller.pause();

    engine.nextStartAck = const SleepEngineStartAck(
      accepted: false,
      playedMs: 120000,
      failureKind: SleepFailureKind.network,
      message: '网络中断导致无法加载，点播放重试',
    );
    expect(await controller.playOrResume(), isFalse);
    expect(controller.state, SleepPlaybackState.failed);
    expect(controller.isRecoveryFailure, isTrue);
    expect(controller.sessionId, activeId);
    expect(controller.elapsedSeconds, 120);

    // Out-of-order stale progress callback from an older generation is ignored.
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.progress,
      generation: staleGen,
      playedMs: 600000,
      buffering: false,
    ));
    await Future<void>.delayed(Duration.zero);
    expect(controller.elapsedSeconds, 120);
  });

  test('C05 & fade-out: 299s unqualified, 300s qualified, buffering excluded, fade window ramps linearly, concurrent end settles once', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 19, 23, 0);
    final store = InMemoryKeyValueStore();
    final engine = FakeSleepAudioEngine();
    final controller = SleepAudioController(
      clock: clock,
      store: store,
      engine: engine,
      authState: authorizedAuth,
    );
    addTearDown(() async {
      controller.dispose();
      await engine.dispose();
    });

    expect(controller.selectTimerMinutesDirect(15), isTrue); // 900s
    await controller.playOrResume();
    final gen1 = controller.currentGeneration;

    // Buffering event must block progress advancement.
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.bufferingChanged,
      generation: gen1,
      buffering: true,
    ));
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.progress,
      generation: gen1,
      playedMs: 60000,
    ));
    await Future<void>.delayed(Duration.zero);
    expect(controller.elapsedSeconds, 0);

    // Resume from buffering and advance to 299.9s -> NOT qualified.
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.progress,
      generation: gen1,
      playedMs: 299900,
      buffering: false,
    ));
    await Future<void>.delayed(Duration.zero);
    final shortResult = await controller.stop();
    expect(shortResult, isNotNull);
    expect(shortResult!.seconds, 299);
    expect(shortResult.isQualified, isFalse);
    expect(shortResult.saveOutcome, SleepSaveOutcome.notQualified);

    // Second segment: reach 892.5s (halfway through last 15s fade window).
    await controller.playOrResume();
    final gen2 = controller.currentGeneration;
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.progress,
      generation: gen2,
      playedMs: 892500,
      buffering: false,
    ));
    await Future<void>.delayed(Duration.zero);
    expect(controller.isInFadeOutWindow, isTrue);
    expect(controller.currentFadeGain(), closeTo(0.5, 0.01));

    // Concurrent timer complete vs manual stop: whichever settles first wins and
    // the second path is a strict no-op (single settlement per sessionId).
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.completed,
      generation: gen2,
      playedMs: 900000,
    ));
    await Future<void>.delayed(Duration.zero);
    final manualRace = await controller.stop();
    expect(manualRace, isNull);
    expect(controller.state, SleepPlaybackState.ended);
    expect(controller.lastResult, isNotNull);
    expect(controller.lastResult!.seconds, 900);
    expect(controller.lastResult!.endReason, SleepEndReason.timerEnded);

    // Reverse race: manual stop settles first, late completed event is ignored.
    await controller.playOrResume();
    final gen3 = controller.currentGeneration;
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.progress,
      generation: gen3,
      playedMs: 310000,
      buffering: false,
    ));
    await Future<void>.delayed(Duration.zero);
    final manualFirst = await controller.stop();
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.completed,
      generation: gen3,
      playedMs: 900000,
    ));
    await Future<void>.delayed(Duration.zero);
    expect(manualFirst, isNotNull);
    expect(manualFirst!.seconds, 310);
    expect(manualFirst.endReason, SleepEndReason.manualStop);
    expect(controller.lastResult!.sessionId, manualFirst.sessionId);
    expect(controller.lastResult!.endReason, SleepEndReason.manualStop);
  });

  test('C06: auth consent changes never retroactively qualify current segment; account switch stops and clears', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 19, 23, 15);
    final store = InMemoryKeyValueStore();
    final engine = FakeSleepAudioEngine();
    final controller = SleepAudioController(
      clock: clock,
      store: store,
      engine: engine,
      authState: const SessionAuthState.guest(),
    );
    addTearDown(() async {
      controller.dispose();
      await engine.dispose();
    });

    // Start as guest, then login with saveEnabled mid-playback -> current segment stays ineligible.
    await controller.playOrResume();
    await controller.updateAuthState(authorizedAuth);
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.progress,
      generation: controller.currentGeneration,
      playedMs: 300000,
      buffering: false,
    ));
    await Future<void>.delayed(Duration.zero);
    final guestSegment = await controller.stop();
    expect(guestSegment!.saveOutcome, SleepSaveOutcome.ineligibleGuestOrRevoked);

    // Start authorized, revoke saveEnabled mid-playback, re-enable -> still ineligible; audio keeps playing.
    await controller.playOrResume();
    await controller.updateAuthState(const SessionAuthState(
      isLoggedIn: true,
      saveEnabled: false,
      accountId: 'acc-1',
    ));
    expect(controller.state, SleepPlaybackState.playing);
    expect(controller.saveEligible, isFalse);
    await controller.updateAuthState(authorizedAuth);
    expect(controller.saveEligible, isFalse);
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.progress,
      generation: controller.currentGeneration,
      playedMs: 300000,
      buffering: false,
    ));
    await Future<void>.delayed(Duration.zero);
    final revokedSegment = await controller.stop();
    expect(revokedSegment!.saveOutcome, SleepSaveOutcome.ineligibleGuestOrRevoked);

    // Next new segment starts eligible again.
    await controller.playOrResume();
    expect(controller.saveEligible, isTrue);

    // Switching account immediately stops audio and wipes session state.
    final stopsBefore = engine.stopCallCount;
    await controller.updateAuthState(const SessionAuthState(
      isLoggedIn: true,
      saveEnabled: true,
      accountId: 'acc-2',
    ));
    expect(engine.stopCallCount, stopsBefore + 1);
    expect(controller.state, SleepPlaybackState.idle);
    expect(controller.sessionId, isNull);
    expect(store.readString(kSleepRecoveryStorageKey), isNull);
  });

  test('C07 & C08: parallel workout & sleep use independent clocks; crash recovery ends silently without auto-play', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 19, 23, 30);
    final store = InMemoryKeyValueStore();
    final engine = FakeSleepAudioEngine();
    final sleep = SleepAudioController(
      clock: clock,
      store: store,
      engine: engine,
      authState: authorizedAuth,
    );
    final workout = WorkoutController(
      clock: clock,
      store: store,
      authState: authorizedAuth,
    );
    addTearDown(() async {
      sleep.dispose();
      workout.dispose();
      await engine.dispose();
    });

    await sleep.playOrResume();
    expect(workout.startWorkout(WorkoutType.stretch, origin: WorkoutOrigin.sleep), isTrue);

    // Run 600s workout while audio plays 420s -> completely independent counters.
    clock.advance(const Duration(seconds: 600));
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.progress,
      generation: sleep.currentGeneration,
      playedMs: 420000,
      buffering: false,
    ));
    await Future<void>.delayed(Duration.zero);

    final workoutRes = workout.finish();
    expect(workoutRes!.elapsedSeconds, 600);
    expect(sleep.state, SleepPlaybackState.playing);
    expect(sleep.elapsedSeconds, 420);

    // Simulate OS interruption (e.g. call / route change) -> pauses and does not auto-resume.
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.interrupted,
      generation: sleep.currentGeneration,
      playedMs: 420000,
      pauseReason: SleepPauseReason.routeChanged,
      message: '耳机已断开，已暂停播放',
    ));
    await Future<void>.delayed(Duration.zero);
    expect(sleep.state, SleepPlaybackState.paused);
    expect(sleep.pauseReason, SleepPauseReason.routeChanged);

    // Simulate process restart with persisted 360s authorized snapshot (C08).
    final restartStore = InMemoryKeyValueStore({
      kSleepRecoveryStorageKey: jsonEncode({
        'accountId': 'acc-1',
        'sessionId': 'sleep-crash-1',
        'trackId': kDefaultSleepTrackId,
        'totalSec': 1800,
        'startedAtUtcIso': DateTime.utc(2026, 12, 19, 15, 0).toIso8601String(),
        'confirmedPlayedMs': 360000,
        'canSaveAtStart': true,
      }),
    });
    final restartEngine = FakeSleepAudioEngine();
    final restarted = SleepAudioController(
      clock: clock,
      store: restartStore,
      engine: restartEngine,
      authState: authorizedAuth,
    );
    addTearDown(() async {
      restarted.dispose();
      await restartEngine.dispose();
    });

    final recovered = await restarted.restoreFromStorageIfAuthorized();
    expect(recovered, isTrue);
    expect(restarted.state, SleepPlaybackState.ended);
    expect(restarted.lastResult!.endReason, SleepEndReason.interrupted);
    expect(restarted.lastResult!.interrupted, isTrue);
    expect(restarted.lastResult!.seconds, 360);
    expect(restartEngine.startCallCount, 0); // Must NEVER auto-play after crash!

    // Corrupt snapshot is discarded without fabricating duration.
    final corruptStore = InMemoryKeyValueStore({
      kSleepRecoveryStorageKey: '{"accountId":"acc-1","totalSec":777}',
    });
    final corruptController = SleepAudioController(
      clock: clock,
      store: corruptStore,
      engine: restartEngine,
      authState: authorizedAuth,
    );
    addTearDown(corruptController.dispose);
    expect(await corruptController.restoreFromStorageIfAuthorized(), isFalse);
    expect(corruptStore.readString(kSleepRecoveryStorageKey), isNull);

    // Lifecycle resume reconciles hardware clock without adding wall time.
    final resumeStore = InMemoryKeyValueStore();
    final resumeEngine = FakeSleepAudioEngine();
    final resumeCtrl = SleepAudioController(
      clock: clock,
      store: resumeStore,
      engine: resumeEngine,
    );
    addTearDown(() async {
      resumeCtrl.dispose();
      await resumeEngine.dispose();
    });
    await resumeCtrl.playOrResume();
    resumeEngine.reportedPlayedMs = 50000;
    clock.advance(const Duration(minutes: 20));
    await resumeCtrl.handleAppLifecycleState(AppLifecycleState.resumed);
    expect(resumeCtrl.elapsedSeconds, 50);
  });
}
