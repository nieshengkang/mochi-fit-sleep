import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mochi_fit_sleep/core/auth/auth_controller.dart';
import 'package:mochi_fit_sleep/core/auth/auth_secure_store.dart';
import 'package:mochi_fit_sleep/core/session/session_auth_state.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/features/workout/workout_controller.dart';
import 'package:mochi_fit_sleep/features/workout/workout_models.dart';
import 'package:mochi_fit_sleep/main.dart';

import 'helpers/fake_clock.dart';
import 'helpers/stub_auth_gateway.dart';
import 'helpers/stub_records_gateway.dart';

class _DelayedStore extends InMemoryKeyValueStore {
  Completer<void>? nextWrite;

  @override
  Future<void> writeString(String key, String value) async {
    final pending = nextWrite;
    nextWrite = null;
    if (pending != null) await pending.future;
    await super.writeString(key, value);
  }
}

void main() {
  const authorized = SessionAuthState(
    isLoggedIn: true,
    accountId: 'account-a',
    saveEnabled: true,
    consentVersion: 2,
  );
  const key = WorkoutController.recoveryStorageKey;
  late FakeAppClock clock;
  late InMemoryKeyValueStore store;
  late List<WorkoutResult> submitted;
  late SessionAuthState live;

  setUp(() {
    clock = FakeAppClock.fromBeijing(2026, 12, 26, 15);
    store = InMemoryKeyValueStore();
    submitted = [];
    live = authorized;
  });

  WorkoutController controller() {
    final workout = WorkoutController(
      clock: clock,
      store: store,
      authState: live,
      readAuthState: () => live,
      onQualifiedWorkout: submitted.add,
    );
    addTearDown(workout.dispose);
    return workout;
  }

  test(
    'B08: pause, resume from background and manual stop each settle once',
    () {
      final workout = controller();
      for (final finish in [
        workout.pause,
        () => workout.handleAppLifecycleState(AppLifecycleState.resumed),
        () {
          workout.finish();
        },
      ]) {
        workout.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.sport);
        clock.advance(const Duration(minutes: 10));
        finish();
        workout.syncTick();
        expect(workout.finish(), isNull);
        expect(submitted.last, same(workout.lastResult));
      }
      expect(submitted, hasLength(3));
      workout.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.sport);
      clock.advance(const Duration(seconds: 299));
      expect(workout.finish()!.isQualified, isFalse);
      expect(submitted, hasLength(3));
    },
  );

  test(
    'A03: guest keeps a single actionable result after login, no backfill',
    () async {
      live = const SessionAuthState.guest();
      final workout = controller();
      workout.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.home);
      clock.advance(const Duration(seconds: 300));
      final result = workout.finish()!;
      await workout.updateAuthState(live = authorized);
      expect(workout.canSaveResult(result), isTrue);
      expect(submitted, isEmpty);
      workout.clearLastResult();
      expect(workout.canSaveResult(result), isFalse);
    },
  );

  test(
    'E04: revoke and re-enable does not rebind an ongoing workout',
    () async {
      final workout = controller();
      workout.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.home);
      clock.advance(const Duration(seconds: 300));
      live = authorized.copyWith(saveEnabled: false, consentVersion: 3);
      await workout.updateAuthState(live);
      await workout.updateAuthState(
        live = authorized.copyWith(consentVersion: 4),
      );
      await workout.checkpoint();
      expect(store.readString(key), isNull);
      final result = workout.finish()!;
      expect(result.elapsedSeconds, 300);
      expect(workout.canSaveResult(result), isFalse);
      expect(submitted, isEmpty);
    },
  );

  test('E04: a delayed workout checkpoint cannot undo revocation', () async {
    final delayed = _DelayedStore();
    store = delayed;
    final workout = controller();
    workout.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.home);
    await workout.checkpoint();
    clock.advance(const Duration(seconds: 300));
    final gate = Completer<void>();
    delayed.nextWrite = gate;
    final writing = workout.checkpoint();
    await Future<void>.delayed(Duration.zero);
    expect(delayed.nextWrite, isNull);

    live = authorized.copyWith(saveEnabled: false, consentVersion: 3);
    final revoking = workout.updateAuthState(live);
    expect(workout.activeSession!.running, isTrue);
    expect(workout.activeSession!.saveEligibleAtStart, isFalse);
    gate.complete();
    await Future.wait([writing, revoking]);
    expect(store.readString(key), isNull);
    await workout.updateAuthState(
      live = authorized.copyWith(consentVersion: 4),
    );
    clock.advance(const Duration(seconds: 5));
    await workout.checkpoint();
    expect(store.readString(key), isNull);
    final result = workout.finish()!;
    expect(result.elapsedSeconds, 305);
    expect(workout.canSaveResult(result), isFalse);
    expect(submitted, isEmpty);
  });

  test('B07: a late checkpoint cannot overwrite the next workout', () async {
    final delayed = _DelayedStore();
    store = delayed;
    final workout = controller();
    workout.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.home);
    await workout.checkpoint();
    final gate = Completer<void>();
    delayed.nextWrite = gate;
    final writing = workout.checkpoint();
    await Future<void>.delayed(Duration.zero);
    expect(delayed.nextWrite, isNull);
    workout.finish();
    workout.startWorkout(WorkoutType.stretch, origin: WorkoutOrigin.sleep);
    final replacement = workout.checkpoint();
    await Future<void>.delayed(Duration.zero);
    gate.complete();
    await Future.wait([writing, replacement]);
    expect(
      jsonDecode(store.readString(key)!)['sessionId'],
      workout.activeSession!.sessionId,
    );
  });

  test(
    'B08: a settled workout cannot be replayed after leaving results',
    () async {
      final workout = controller();
      workout.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.home);
      clock.advance(const Duration(seconds: 300));
      await workout.checkpoint();
      final raw = store.readString(key)!;
      workout.finish();
      workout.clearLastResult();
      await Future<void>.delayed(Duration.zero);
      await store.writeString(key, raw);
      expect(await workout.restoreFromStorageIfAuthorized(), isFalse);
      expect(workout.hasActiveWorkout, isFalse);
      expect(store.readString(key), isNull);
      expect(submitted, hasLength(1));
    },
  );

  test('B08: a new workout cannot reuse a recovered session id', () async {
    final original = controller();
    original.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.home);
    await original.checkpoint();
    final restarted = controller();
    expect(await restarted.restoreFromStorageIfAuthorized(), isTrue);
    final recovered = restarted.finish()!;
    restarted.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.home);
    expect(restarted.activeSession!.sessionId, isNot(recovered.sessionId));
  });

  for (final (sessionId, start) in [
    ('workout-invalid', '2027-01-01T00:00:00.000Z'),
    ('workout-invalid', '2026-02-31T00:00:00.000Z'),
    ('workout-invalid', '2026-12-26T06:59:59.000Z'),
    ('workout-invalid', '1969-12-31T23:00:00.000Z'),
    ('x' * 65, '2026-12-26T06:00:00.000Z'),
    ('   ', '2026-12-26T06:00:00.000Z'),
  ]) {
    test('B07: reject invalid recovery ($sessionId, $start)', () async {
      final snapshot = WorkoutRecoverySnapshot(
        accountId: authorized.accountId!,
        sessionId: sessionId,
        typeId: 'walk',
        plannedSeconds: 600,
        startedAtUtcIso: start,
        accumulatedMs: 300000,
        consentVersion: authorized.consentVersion,
      );
      await store.writeString(key, jsonEncode(snapshot.toJson()));
      final workout = controller();
      expect(await workout.restoreFromStorageIfAuthorized(), isFalse);
      expect(store.readString(key), isNull);
      expect(workout.pendingRecoveryPrompt, isFalse);
      expect(submitted, isEmpty);
    });
  }

  for (final delayedHook in [false, true]) {
    test(
      'E06: re-login after expiry cannot claim a running workout (delayed hook=$delayedHook)',
      () async {
        live = authorized.copyWith(
          sessionExpiresAtMs: clock.nowUtc().millisecondsSinceEpoch + 300000,
        );
        final workout = controller();
        workout.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.home);
        clock.advance(const Duration(seconds: 300));
        live = authorized.copyWith(
          sessionExpiresAtMs: clock.nowUtc().millisecondsSinceEpoch + 600000,
        );
        if (!delayedHook) await workout.updateAuthState(live);
        final result = workout.finish()!;
        expect(result.elapsedSeconds, 300);
        expect(submitted, isEmpty);
        if (delayedHook) await workout.updateAuthState(live);
        expect(workout.canSaveResult(result), isFalse);
        expect(store.readString(key), isNull);

        workout.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.home);
        clock.advance(const Duration(seconds: 300));
        expect(workout.finish()!.saveEligibleAtStart, isTrue);
        expect(submitted, hasLength(1));
      },
    );
  }

  test(
    'E06: old account cannot submit while the transition hook is delayed',
    () async {
      final workout = controller();
      workout.startWorkout(WorkoutType.stretch, origin: WorkoutOrigin.sleep);
      clock.advance(const Duration(seconds: 300));
      live = authorized.copyWith(accountId: 'account-b');
      final result = workout.finish()!;
      expect(submitted, isEmpty);
      expect(workout.canSaveResult(result), isFalse);
      await workout.updateAuthState(live);
      expect(workout.lastResult, isNull);
      workout.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.home);
      await workout.updateAuthState(live = const SessionAuthState.guest());
      await workout.updateAuthState(live = authorized);
      await workout.checkpoint();
      expect(store.readString(key), isNull);
      expect(workout.hasActiveWorkout, isFalse);
    },
  );

  test(
    'B07: expired or superseded consent rejects recovery, legacy is local only',
    () async {
      final original = controller();
      original.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.home);
      clock.advance(const Duration(seconds: 300));
      await original.checkpoint();
      final raw = store.readString(key)!;
      for (final state in [
        authorized.copyWith(consentVersion: 4),
        authorized.copyWith(
          sessionExpiresAtMs: clock.nowUtc().millisecondsSinceEpoch,
        ),
        authorized.copyWith(saveEnabled: false),
      ]) {
        live = state;
        await store.writeString(key, raw);
        expect(await controller().restoreFromStorageIfAuthorized(), isFalse);
        expect(store.readString(key), isNull);
      }
      live = authorized;
      final legacy = jsonDecode(raw) as Map<String, dynamic>;
      legacy.remove('consentVersion');
      await store.writeString(key, jsonEncode(legacy));
      final restarted = controller();
      expect(await restarted.restoreFromStorageIfAuthorized(), isTrue);
      final result = restarted.finish()!;
      expect(result.elapsedSeconds, 300);
      expect(restarted.canSaveResult(result), isFalse);
      expect(submitted, isEmpty);
    },
  );

  testWidgets(
    'B08: the actual timer ticker saves once without tapping the result',
    (tester) async {
      final gateway = StubMochiAuthGateway(
        nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
      );
      gateway.seedPasswordAccount(
        username: 'timer_user',
        password: 'Password123!',
        saveEnabled: true,
      );
      final bridge = StubAuthPlatformBridge();
      addTearDown(bridge.dispose);
      final auth = AuthController(
        clock: clock,
        secureStore: InMemoryAuthSecureStore(),
        gateway: gateway,
        platformBridge: bridge,
      );
      addTearDown(auth.dispose);
      await auth.loginWithPassword(
        username: 'timer_user',
        password: 'Password123!',
      );
      final records = StubMochiRecordsGateway(
        nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
        accountIdResolver: (_) => auth.state.accountId,
        saveEnabledResolver: (_) => auth.state.saveEnabled,
        consentVersionResolver: (_) => auth.state.consentVersion,
      );
      await tester.pumpWidget(
        MochiFitSleepApp(
          clock: clock,
          store: store,
          authController: auth,
          recordsGateway: records,
          enableBoundaryTimer: false,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('运动'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('轻松走'));
      await tester.pump();
      clock.advance(const Duration(minutes: 10));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(records.workoutRequests.single['seconds'], 600);
      expect(records.workoutRequests.single['sourceEntry'], 'normal');
      expect(find.text('已确认保存 · 已计入统计'), findsOneWidget);
    },
  );
}
