import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_controller.dart';
import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_secure_store.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/core/sync/records_models.dart';
import 'package:mochi_fit_sleep/core/sync/records_sync_controller.dart';
import 'package:mochi_fit_sleep/features/workout/workout_models.dart';

import 'helpers/fake_clock.dart';
import 'helpers/stub_auth_gateway.dart';
import 'helpers/stub_records_gateway.dart';

class _SlowQueueStore extends InMemoryKeyValueStore {
  final started = Completer<void>();
  final resume = Completer<void>();

  @override
  Future<void> writeString(String key, String value) async {
    if (key.startsWith('mochi_sync_queue_v1:') && !started.isCompleted) {
      started.complete();
      await resume.future;
    }
    await super.writeString(key, value);
  }
}

void main() {
  const password = 'Password123!';
  late FakeAppClock clock;
  late DateTime start;
  late AuthController auth;
  late StubMochiRecordsGateway records;
  late _SlowQueueStore store;
  late RecordsSyncController sync;
  late Completer<void> clearing;

  setUp(() async {
    clock = FakeAppClock.fromBeijing(2026, 12, 24, 9, 0);
    start = clock.nowUtc();
    final gateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    for (final user in ['first_user', 'second_user']) {
      gateway.seedPasswordAccount(
        username: user,
        password: password,
        saveEnabled: true,
      );
    }
    final bridge = StubAuthPlatformBridge();
    addTearDown(bridge.dispose);
    auth = AuthController(
      clock: clock,
      secureStore: InMemoryAuthSecureStore(),
      gateway: gateway,
      platformBridge: bridge,
    );
    addTearDown(auth.dispose);
    records = StubMochiRecordsGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
      accountIdResolver: (_) => auth.state.accountId,
      saveEnabledResolver: (_) => auth.state.saveEnabled,
      consentVersionResolver: (_) => auth.state.consentVersion,
    );
    store = _SlowQueueStore();
    sync = RecordsSyncController(
      clock: clock,
      store: store,
      authController: auth,
      gateway: records,
    );
    addTearDown(sync.dispose);
    clearing = Completer<void>();
    auth.addTransitionHook((event) {
      final pending = sync.handleAuthTransition(event);
      if (event.reason == AuthTransitionReason.switchedAccount &&
          !clearing.isCompleted) {
        clearing.complete();
      }
      return pending;
    });
    await auth.loginWithPassword(
      username: 'first_user',
      password: password,
    );
  });

  for (final (relogin, invalid) in [(true, true), (false, true), (true, false)]) {
    test(
      'E06: pending POST response after re-login=$relogin, 401=$invalid',
      () async {
        store.resume.complete();
        records.createWorkoutGate = Completer<void>();
        final oldToken = auth.sessionToken!;
        final pending = sync.enqueueAuthorizedWorkout(
          WorkoutResult(
            sessionId: 'wk-1',
            spec: specForWorkout(WorkoutType.walk),
            origin: WorkoutOrigin.sport,
            startedAtUtc: start.subtract(const Duration(seconds: 300)),
            endedAtUtc: start,
            elapsedSeconds: 300,
            saveEligibleAtStart: true,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(records.workoutRequests.single['sessionToken'], oldToken);
        if (relogin) {
          await auth.loginWithPassword(username: 'first_user', password: password);
          expect(auth.sessionToken, isNot(oldToken));
        }
        final currentToken = auth.sessionToken!;
        if (invalid) {
          records.nextCreateWorkoutError = const MochiApiError(
            statusCode: 401,
            code: 'SESSION_INVALID',
            message: 'Session expired.',
          );
        }
        records.createWorkoutGate!.complete();
        expect((await pending).ok, !invalid);
        if (!relogin) {
          expect(auth.state.isLoggedIn, isFalse);
          expect(sync.totalPendingCount, 0);
          return;
        }
        expect(auth.sessionToken, currentToken);
        expect(sync.totalPendingCount, invalid ? 1 : 0);
        await sync.flushPendingQueue();
        expect(sync.isWorkoutConfirmed('wk-1'), isTrue);
        expect(records.workoutRequests, hasLength(invalid ? 2 : 1));
        expect(
          records.workoutRequests.first['requestId'],
          records.workoutRequests.last['requestId'],
        );
      },
    );
  }

  for (final (sleep, expire) in [(true, false), (false, false), (true, true), (false, true)]) {
    test(
      'E06: ${expire ? "expiry" : "switching accounts"} during a ${sleep ? "sleep" : "workout"} queue write does not upload it',
      () async {
        final oldId = auth.state.accountId!;
        final end = start.add(const Duration(seconds: 300));
        Future<SyncActionOutcome> enqueue(String id) => sleep
            ? sync.enqueueQualifiedSleepSession(
                SleepSessionResult(
                  sessionId: id,
                  trackId: kDefaultSleepTrackId,
                  startAtUtc: start,
                  endedAtUtc: end,
                  totalSec: 900,
                  seconds: 300,
                  interrupted: false,
                  endReason: SleepEndReason.manualStop,
                  saveEligible: true,
                  saveOutcome: SleepSaveOutcome.pendingLocalIntegration,
                  isTestAudio: true,
                ),
              )
            : sync.enqueueAuthorizedWorkout(
                WorkoutResult(
                  sessionId: id,
                  spec: specForWorkout(WorkoutType.walk),
                  origin: WorkoutOrigin.sport,
                  startedAtUtc: start,
                  endedAtUtc: end,
                  elapsedSeconds: 300,
                  endReason: WorkoutEndReason.earlyStop,
                  saveEligibleAtStart: true,
                ),
              );
        final pending = enqueue(sleep ? 'first-audio' : 'first-walk');
        await store.started.future;
        if (expire) {
          final expiryMs = auth.state.sessionExpiresAtMs!;
          clock.advance(Duration(milliseconds: expiryMs - start.millisecondsSinceEpoch));
          store.resume.complete();
          expect((await pending).status, RecordSyncStatus.pending);
          expect((await enqueue('expired')).status, RecordSyncStatus.notSaved);
          await sync.flushPendingQueue();
          expect(records.sleepRequests, isEmpty);
          expect(records.workoutRequests, isEmpty);
          expect(sync.totalPendingCount, 1);
          final requestId = sleep
              ? sync.pendingSessions.single.requestId
              : sync.pendingWorkouts.single.requestId;
          await auth.loginWithPassword(username: 'first_user', password: password);
          await sync.flushPendingQueue();
          expect(sync.totalPendingCount, 0);
          final sent = sleep ? records.sleepRequests : records.workoutRequests;
          expect(sent.single['requestId'], requestId);
          return;
        }
        final change = auth.loginWithPassword(
          username: 'second_user',
          password: password,
        );
        await clearing.future;
        store.resume.complete();
        expect((await change).ok, isTrue);
        expect((await pending).ok, isFalse);
        expect(auth.state.accountId, isNot(oldId));
        expect(sync.totalPendingCount, 0);
        expect(
          store.readString(RecordsSyncController.queueKeyForAccount(oldId)),
          isNull,
        );
        expect(
          store.readString(RecordsSyncController.cacheKeyForAccount(oldId)),
          isNull,
        );
        expect(records.sleepRequests, isEmpty);
        expect(records.workoutRequests, isEmpty);
        expect((await sync.revokeSaveConsentWithFreeze()).ok, isTrue);
        expect(auth.state.saveEnabled, isFalse);
      },
    );
  }
}
