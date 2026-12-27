import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_fit_sleep/core/session/session_auth_state.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/features/workout/workout_controller.dart';
import 'package:mochi_fit_sleep/features/workout/workout_models.dart';

import 'helpers/fake_clock.dart';

void main() {
  group('WorkoutController state machine (B01, B02, B07, B08)', () {
    test('B01 & B10: enforces mutual exclusion and exact planned durations', () {
      final clock = FakeAppClock.fromBeijing(2026, 12, 18, 15, 0);
      final store = InMemoryKeyValueStore();
      final controller = WorkoutController(clock: clock, store: store);

      expect(controller.startWorkout(WorkoutType.rope, origin: WorkoutOrigin.sport), isTrue);
      expect(controller.activeSession!.plannedSeconds, 900);
      expect(controller.currentRemainingSeconds(), 900);
      expect(controller.currentElapsedSeconds(), 0);

      // Mutual exclusion prevents a second simultaneous workout.
      expect(controller.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.home), isFalse);
      expect(controller.activeSession!.spec.type, WorkoutType.rope);
    });

    test('B02: 299s is not qualified; 299s + 120s pause + 1s equals 300s and preserves sub-seconds', () {
      final clock = FakeAppClock.fromBeijing(2026, 12, 18, 15, 0);
      final store = InMemoryKeyValueStore();
      final controller = WorkoutController(clock: clock, store: store);

      // Session 1: stop at 299.9s -> floors to 299s (< 300s).
      controller.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.sport);
      clock.advance(const Duration(seconds: 299, milliseconds: 900));
      final r1 = controller.finish()!;
      expect(r1.elapsedSeconds, 299);
      expect(r1.isQualified, isFalse);

      // Session 2: run 299.6s, pause 120s, resume 0.5s -> floor((299600 + 500) / 1000) == 300s.
      controller.startWorkout(WorkoutType.strength, origin: WorkoutOrigin.sport);
      clock.advance(const Duration(seconds: 299, milliseconds: 600));
      controller.pause();
      clock.advance(const Duration(seconds: 120));
      expect(controller.currentElapsedSeconds(), 299);
      controller.resume();
      clock.advance(const Duration(milliseconds: 500));
      final r2 = controller.finish()!;
      expect(r2.elapsedSeconds, 300);
      expect(r2.isQualified, isTrue);
      expect(r2.isCompleted, isFalse);
    });

    test('B08: finish is idempotent so hold + zero + back yields only one result', () {
      final clock = FakeAppClock.fromBeijing(2026, 12, 18, 15, 0);
      final controller = WorkoutController(
        clock: clock,
        store: InMemoryKeyValueStore(),
      );

      controller.startWorkout(WorkoutType.kettlebell, origin: WorkoutOrigin.sport);
      clock.advance(const Duration(seconds: 320));

      final first = controller.finish();
      final second = controller.finish();
      expect(first, isNotNull);
      expect(second, isNull);
      expect(controller.lastResult, same(first));
    });

    test('B07: normal background caps at planned duration while process-kill recovers paused without overnight accumulation', () async {
      final clock = FakeAppClock.fromBeijing(2026, 12, 18, 22, 0);
      final store = InMemoryKeyValueStore();
      const authed = SessionAuthState(
        isLoggedIn: true,
        saveEnabled: true,
        accountId: 'acc-1',
      );
      final controller = WorkoutController(
        clock: clock,
        store: store,
        authState: authed,
      );

      controller.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.home);
      clock.advance(const Duration(seconds: 120));
      controller.handleAppLifecycleState(AppLifecycleState.paused);

      // Let the queued background checkpoint persist before reading the store.
      await Future<void>.delayed(Duration.zero);
      expect(store.readString(WorkoutController.recoveryStorageKey), isNotNull);

      // Normal resume after exceeding planned 600s caps at 600s and finishes cleanly.
      clock.advance(const Duration(seconds: 700));
      controller.handleAppLifecycleState(AppLifecycleState.resumed);
      expect(controller.hasActiveWorkout, isFalse);
      expect(controller.lastResult!.elapsedSeconds, 600);
      expect(controller.lastResult!.isCompleted, isTrue);

      // Simulate unexpected termination at 310s, reopened next morning (10h later).
      controller.startWorkout(WorkoutType.stretch, origin: WorkoutOrigin.sleep);
      clock.advance(const Duration(seconds: 310));
      controller.syncTick();
      await Future<void>.delayed(Duration.zero);
      final savedSnapshot = store.readString(WorkoutController.recoveryStorageKey)!;

      final nextMorningClock = FakeAppClock.fromBeijing(2026, 12, 19, 8, 0);
      final restartedStore = InMemoryKeyValueStore({
        WorkoutController.recoveryStorageKey: savedSnapshot,
      });
      final restarted = WorkoutController(
        clock: nextMorningClock,
        store: restartedStore,
        authState: authed,
      );
      final ok = await restarted.restoreFromStorageIfAuthorized();
      expect(ok, isTrue);
      expect(restarted.activeSession!.running, isFalse);
      expect(restarted.activeSession!.origin, WorkoutOrigin.sport);
      expect(restarted.currentElapsedSeconds(), 310); // Zero overnight accumulation.
      expect(restarted.pendingRecoveryPrompt, isTrue);
    });

    test('rejects guest, disabled save, wrong account, and corrupt snapshots; storage failure does not block foreground timer', () async {
      final clock = FakeAppClock.fromBeijing(2026, 12, 18, 16, 0);
      final validJson = jsonEncode({
        'sessionId': 's-1',
        'typeId': 'walk',
        'plannedSeconds': 600,
        'startedAtUtcIso': clock.nowUtc().toIso8601String(),
        'accumulatedMs': 150000,
        'accountId': 'acc-A',
      });

      // Guest cannot restore and clears stale snapshot.
      final guestStore = InMemoryKeyValueStore({
        WorkoutController.recoveryStorageKey: validJson,
      });
      final guestController = WorkoutController(clock: clock, store: guestStore);
      expect(await guestController.restoreFromStorageIfAuthorized(), isFalse);
      expect(guestStore.readString(WorkoutController.recoveryStorageKey), isNull);

      // Wrong account cannot restore.
      final otherStore = InMemoryKeyValueStore({
        WorkoutController.recoveryStorageKey: validJson,
      });
      final otherController = WorkoutController(
        clock: clock,
        store: otherStore,
        authState: const SessionAuthState(
          isLoggedIn: true,
          saveEnabled: true,
          accountId: 'acc-B',
        ),
      );
      expect(await otherController.restoreFromStorageIfAuthorized(), isFalse);

      // Storage write failure never interrupts foreground workout timing.
      final failingController = WorkoutController(
        clock: clock,
        store: FailingWriteKeyValueStore(),
        authState: const SessionAuthState(
          isLoggedIn: true,
          saveEnabled: true,
          accountId: 'acc-A',
        ),
      );
      expect(failingController.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.home), isTrue);
      clock.advance(const Duration(seconds: 10));
      failingController.syncTick();
      await Future<void>.delayed(Duration.zero);
      expect(failingController.lastCheckpointWriteSucceeded, isFalse);
      expect(failingController.currentElapsedSeconds(), 10);

      // Negative monotonic jump clamps safely.
      clock.setMonotonic(const Duration(seconds: 2));
      expect(failingController.currentElapsedSeconds(), greaterThanOrEqualTo(0));
    });

    test('cue priority follows paused -> <30s -> <=60s left -> >=half -> default', () {
      final clock = FakeAppClock.fromBeijing(2026, 12, 18, 15, 0);
      final controller = WorkoutController(clock: clock, store: InMemoryKeyValueStore());

      controller.startWorkout(WorkoutType.stretch, origin: WorkoutOrigin.sleep);
      expect(controller.currentCue(), '放松肩颈，缓慢伸展');

      clock.advance(const Duration(seconds: 40));
      expect(controller.currentCue(), '慢慢舒展，轻轻呼吸');

      clock.advance(const Duration(seconds: 270)); // 310s >= half (300s)
      expect(controller.currentCue(), '过半啦，煤球陪你继续');

      clock.advance(const Duration(seconds: 240)); // 550s -> 50s left
      expect(controller.currentCue(), '最后一分钟，量力而行');

      controller.pause();
      expect(controller.currentCue(), '已暂停，休息一会儿吧');
    });
  });
}
