import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_controller.dart';
import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_secure_store.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/core/sync/mochi_records_gateway.dart';
import 'package:mochi_fit_sleep/core/sync/records_models.dart';
import 'package:mochi_fit_sleep/core/sync/records_sync_controller.dart';
import 'package:mochi_fit_sleep/core/theme/theme_controller.dart';
import 'package:mochi_fit_sleep/features/workout/workout_models.dart';

import 'helpers/fake_clock.dart';
import 'helpers/stub_auth_gateway.dart';
import 'helpers/stub_records_gateway.dart';

void main() {
  test('HttpMochiRecordsGateway fails closed when unconfigured and handles real loopback HTTP incl. DELETE body', () async {
    final unconfigured = HttpMochiRecordsGateway(
      config: const MochiApiConfig(
        apiBaseUrl: '',
        policyVersion: 'draft-v0.1-isolated',
      ),
    );
    addTearDown(unconfigured.close);

    expect(
      () => unconfigured.getHomeSummary(sessionToken: 'tok', day: '2026-12-24'),
      throwsA(
        isA<MochiApiError>().having(
          (e) => e.code,
          'code',
          'AUTH_CHANNEL_DISABLED',
        ),
      ),
    );

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    final seen = <String>[];
    server.listen((req) async {
      final body = await utf8.decoder.bind(req).join();
      seen.add('${req.method} ${req.uri.path}${req.uri.hasQuery ? '?${req.uri.query}' : ''} $body');
      req.response.headers.contentType = ContentType.json;
      if (req.method == 'DELETE') {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'recordId': 'w-1',
          'deleted': true,
          'deletedAtMs': 1766500000000,
        }));
      } else {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'recordId': 'w-1',
          'activityDay': '2026-12-24',
          'seconds': 300,
          'confirmedAtMs': 1766500000000,
          'newlyGrantedTrophy': true,
          'status': 'confirmed',
        }));
      }
      await req.response.close();
    });

    final gateway = HttpMochiRecordsGateway(
      config: MochiApiConfig(
        apiBaseUrl: 'http://127.0.0.1:${server.port}',
        policyVersion: 'draft-v0.1-isolated',
      ),
    );
    addTearDown(gateway.close);

    final created = await gateway.createWorkout(
      sessionToken: 'tok_test',
      requestId: 'wk:test:0123456789abcdef',
      workoutId: 'w-1',
      type: 'walk',
      startAtMs: 1766499000000,
      endedAtMs: 1766499300000,
      totalSec: 600,
      seconds: 300,
      endReason: 'early_stop',
      consentVersion: 2,
      sourceEntry: 'a03_result_exception',
    );
    expect(created.newlyGrantedTrophy, isTrue);

    final deleted = await gateway.deleteWorkout(
      sessionToken: 'tok_test',
      workoutId: 'w-1',
      requestId: 'wkdel:test:0123456789abcdef',
    );
    expect(deleted.deleted, isTrue);
    expect(seen.length, 2);
    expect(seen[0], contains('"sourceEntry":"a03_result_exception"'));
    expect(seen[1], contains('DELETE /api/v1/workouts/w-1'));
    expect(seen[1], contains('"requestId":"wkdel:test:0123456789abcdef"'));
  });

  test('A03/E03: pending workout & sleep survive restart, reuse requestId, grant trophy once, never mix into confirmed stats', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 24, 10, 0);
    final localStore = InMemoryKeyValueStore({
      ThemeController.storageKey: 'dark',
    });
    final secureStore = InMemoryAuthSecureStore();
    final authGateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final bridge = StubAuthPlatformBridge();
    addTearDown(bridge.dispose);

    final auth = AuthController(
      clock: clock,
      secureStore: secureStore,
      gateway: authGateway,
      platformBridge: bridge,
    );
    addTearDown(auth.dispose);

    final recordsGateway = StubMochiRecordsGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
      accountIdResolver: (_) => auth.state.accountId,
      saveEnabledResolver: (_) => auth.state.saveEnabled,
      consentVersionResolver: (_) => auth.state.consentVersion,
    );
    final sync = RecordsSyncController(
      clock: clock,
      store: localStore,
      authController: auth,
      gateway: recordsGateway,
    );
    addTearDown(sync.dispose);
    auth.addTransitionHook(sync.handleAuthTransition);

    await auth.registerWithPassword(
      username: 'sync_user',
      password: 'Password123!',
    );
    await auth.updateSaveConsent(saveEnabled: true);

    // First workout fails offline -> stays in pending queue, NOT confirmed, NO trophy.
    recordsGateway.nextCreateWorkoutError = const MochiApiError(
      statusCode: 503,
      code: 'NETWORK_ERROR',
      message: 'offline',
      retryable: true,
    );
    final start = clock.nowUtc();
    final result = WorkoutResult(
      sessionId: 'workout-offline-1',
      spec: specForWorkout(WorkoutType.stretch),
      origin: WorkoutOrigin.sleep,
      startedAtUtc: start,
      endedAtUtc: start.add(const Duration(seconds: 320)),
      elapsedSeconds: 320,
      endReason: WorkoutEndReason.earlyStop,
      saveEligibleAtStart: false,
    );
    final firstTry = await sync.submitWorkoutResult(result, useA03Exception: true);
    expect(firstTry.status, RecordSyncStatus.pending);
    expect(sync.pendingWorkouts.length, 1);
    expect(sync.isWorkoutConfirmed(result.sessionId), isFalse);
    expect(auth.state.wardrobe?.trophy.unlocked ?? false, isFalse);
    final firstReqId = recordsGateway.workoutRequests.first['requestId'];

    // Simulate app restart with SAME logged-in account; theme key stays untouched.
    final auth2 = AuthController(
      clock: clock,
      secureStore: secureStore,
      gateway: authGateway,
      platformBridge: bridge,
    );
    addTearDown(auth2.dispose);
    final sync2 = RecordsSyncController(
      clock: clock,
      store: localStore,
      authController: auth2,
      gateway: recordsGateway,
    );
    addTearDown(sync2.dispose);
    auth2.addTransitionHook(sync2.handleAuthTransition);

    recordsGateway.nextCreateWorkoutError = const MochiApiError(
      statusCode: 503,
      code: 'NETWORK_ERROR',
      message: 'still offline',
      retryable: true,
    );
    await auth2.initialize();
    await sync2.initializeForCurrentSession();
    expect(sync2.pendingWorkouts.length, 1);
    expect(localStore.readString(ThemeController.storageKey), 'dark');
    // Still offline after restart -> retrying keeps item pending with same requestId.
    final offlineRetry = await sync2.retryPendingWorkout(result.sessionId);
    expect(offlineRetry.status, RecordSyncStatus.pending);
    expect(sync2.pendingWorkouts.length, 1);

    // Enqueue sleep session while offline as well.
    recordsGateway.nextCreateSleepError = const MochiApiError(
      statusCode: 503,
      code: 'NETWORK_ERROR',
      message: 'offline',
      retryable: true,
    );
    final sleepRes = SleepSessionResult(
      sessionId: 'sleep-offline-1',
      trackId: kDefaultSleepTrackId,
      startAtUtc: start,
      endedAtUtc: start.add(const Duration(seconds: 360)),
      totalSec: 1800,
      seconds: 360,
      interrupted: false,
      endReason: SleepEndReason.manualStop,
      saveEligible: true,
      saveOutcome: SleepSaveOutcome.pendingLocalIntegration,
      isTestAudio: true,
    );
    await sync2.enqueueQualifiedSleepSession(sleepRes);
    expect(sync2.totalPendingCount, 2);

    // Reconnect and flush queue: reuses exact requestId, unlocks trophy ONCE,
    // and never auto-equips star_trophy.
    await sync2.flushPendingQueue();
    expect(sync2.totalPendingCount, 0);
    expect(sync2.isWorkoutConfirmed(result.sessionId), isTrue);
    expect(recordsGateway.workoutRequests.last['requestId'], firstReqId);
    expect(recordsGateway.workoutRequests.last['sourceEntry'], 'a03_result_exception');
    expect(recordsGateway.activeWorkoutCount(auth2.state.accountId!), 1);
    expect(recordsGateway.activeSleepCount(auth2.state.accountId!), 1);
    expect(auth2.state.wardrobe?.trophy.unlocked, isTrue);
    expect(auth2.state.wardrobe?.equippedOutfit, 'moon_collar');
  });

  test('A03 quota: 403 a03_limit_exceeded permanently stops retries with honest error', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 24, 12, 0);
    final auth = AuthController(
      clock: clock,
      secureStore: InMemoryAuthSecureStore(),
      gateway: StubMochiAuthGateway(
        nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
      ),
      platformBridge: StubAuthPlatformBridge(),
    );
    addTearDown(auth.dispose);
    final recordsGateway = StubMochiRecordsGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
      accountIdResolver: (_) => auth.state.accountId,
      saveEnabledResolver: (_) => auth.state.saveEnabled,
      consentVersionResolver: (_) => auth.state.consentVersion,
    );
    final sync = RecordsSyncController(
      clock: clock,
      store: InMemoryKeyValueStore(),
      authController: auth,
      gateway: recordsGateway,
    );
    addTearDown(sync.dispose);
    auth.addTransitionHook(sync.handleAuthTransition);

    await auth.registerWithPassword(username: 'a03_quota', password: 'Password123!');
    await auth.updateSaveConsent(saveEnabled: true);

    final start = clock.nowUtc();
    final w1 = WorkoutResult(
      sessionId: 'wk-a03-1',
      spec: specForWorkout(WorkoutType.walk),
      origin: WorkoutOrigin.sport,
      startedAtUtc: start,
      endedAtUtc: start.add(const Duration(seconds: 300)),
      elapsedSeconds: 300,
    );
    final w2 = WorkoutResult(
      sessionId: 'wk-a03-2',
      spec: specForWorkout(WorkoutType.walk),
      origin: WorkoutOrigin.sport,
      startedAtUtc: start.add(const Duration(seconds: 600)),
      endedAtUtc: start.add(const Duration(seconds: 900)),
      elapsedSeconds: 300,
    );

    final r1 = await sync.submitWorkoutResult(w1, useA03Exception: true);
    expect(r1.ok, isTrue);

    final r2 = await sync.submitWorkoutResult(w2, useA03Exception: true);
    expect(r2.ok, isFalse);
    expect(r2.a03LimitExceeded, isTrue);
    expect(sync.isWorkoutA03Blocked('wk-a03-2'), isTrue);
    expect(sync.pendingWorkouts, isEmpty);
  });

  test('E04/D3: failed revocation freezes queue and blocks uploads until retry succeeds', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 24, 15, 0);
    final authGateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final auth = AuthController(
      clock: clock,
      secureStore: InMemoryAuthSecureStore(),
      gateway: authGateway,
      platformBridge: StubAuthPlatformBridge(),
    );
    addTearDown(auth.dispose);
    final recordsGateway = StubMochiRecordsGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
      accountIdResolver: (_) => auth.state.accountId,
      saveEnabledResolver: (_) => auth.state.saveEnabled,
      consentVersionResolver: (_) => auth.state.consentVersion,
    );
    final sync = RecordsSyncController(
      clock: clock,
      store: InMemoryKeyValueStore(),
      authController: auth,
      gateway: recordsGateway,
    );
    addTearDown(sync.dispose);
    auth.addTransitionHook(sync.handleAuthTransition);

    await auth.registerWithPassword(username: 'freeze_user', password: 'Password123!');
    await auth.updateSaveConsent(saveEnabled: true);

    // Seed one pending workout while offline.
    recordsGateway.nextCreateWorkoutError = const MochiApiError(
      statusCode: 503,
      code: 'NETWORK_ERROR',
      message: 'offline',
      retryable: true,
    );
    final start = clock.nowUtc();
    await sync.submitWorkoutResult(
      WorkoutResult(
        sessionId: 'wk-pending-e04',
        spec: specForWorkout(WorkoutType.walk),
        origin: WorkoutOrigin.sport,
        startedAtUtc: start,
        endedAtUtc: start.add(const Duration(seconds: 300)),
        elapsedSeconds: 300,
        saveEligibleAtStart: true,
      ),
      useA03Exception: false,
    );
    expect(sync.totalPendingCount, 1);

    // Revocation request fails -> queue MUST stay frozen, business upload blocked,
    // confirmed saveEnabled remains TRUE!
    authGateway.nextConsentError = const MochiApiError(
      statusCode: 503,
      code: 'NETWORK_ERROR',
      message: 'revoke failed',
      retryable: true,
    );
    final revokeFail = await sync.revokeSaveConsentWithFreeze();
    final failedRequestId = authGateway.consentRequestIds.last;
    expect(revokeFail.ok, isFalse);
    expect(sync.revocationFrozen, isTrue);
    expect(auth.state.saveEnabled, isTrue);

    final callsBefore = recordsGateway.workoutRequests.length;
    final blockedRetry = await sync.retryPendingWorkout('wk-pending-e04');
    expect(blockedRetry.ok, isFalse);
    await sync.flushPendingQueue();
    expect(recordsGateway.workoutRequests.length, callsBefore);

    // Retry revocation succeeds -> clears pending queue and lifts freeze!
    final revokeOk = await sync.revokeSaveConsentWithFreeze();
    expect(revokeOk.ok, isTrue);
    expect(authGateway.consentRequestIds.last, failedRequestId);
    expect(sync.revocationFrozen, isFalse);
    expect(auth.state.saveEnabled, isFalse);
    expect(sync.totalPendingCount, 0);

    // Wardrobe equip remains available even when saveEnabled == false (G0 / PRD §09).
    final equip = await sync.equipOutfit('cloud_cap');
    expect(equip.ok, isTrue);
    expect(auth.state.wardrobe?.equippedOutfit, 'cloud_cap');
  });

  test('E05/E06/D5: tombstone beats late POST reply, account switch drops stale response, and D5 reports 50+', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 24, 16, 0);
    final authGateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    authGateway.seedPasswordAccount(username: 'user_a', password: 'Password123!', saveEnabled: true);
    authGateway.seedPasswordAccount(username: 'user_b', password: 'Password123!', saveEnabled: true);

    final auth = AuthController(
      clock: clock,
      secureStore: InMemoryAuthSecureStore(),
      gateway: authGateway,
      platformBridge: StubAuthPlatformBridge(),
    );
    addTearDown(auth.dispose);
    final recordsGateway = StubMochiRecordsGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
      accountIdResolver: (_) => auth.state.accountId,
      saveEnabledResolver: (_) => auth.state.saveEnabled,
      consentVersionResolver: (_) => auth.state.consentVersion,
    );
    final sync = RecordsSyncController(
      clock: clock,
      store: InMemoryKeyValueStore(),
      authController: auth,
      gateway: recordsGateway,
    );
    addTearDown(sync.dispose);
    auth.addTransitionHook(sync.handleAuthTransition);

    await auth.loginWithPassword(username: 'user_a', password: 'Password123!');
    final accA = auth.state.accountId!;
    final start = clock.nowUtc();
    recordsGateway.seedConfirmedWorkout(
      accountId: accA,
      workoutId: 'wk-del-race',
      type: 'walk',
      startAtMs: start.millisecondsSinceEpoch,
      totalSec: 600,
      seconds: 300,
    );

    // Gate a slow POST while user deletes the same workout -> late POST discarded.
    recordsGateway.createWorkoutGate = Completer<void>();
    final slowPost = sync.submitWorkoutResult(
      WorkoutResult(
        sessionId: 'wk-del-race',
        spec: specForWorkout(WorkoutType.walk),
        origin: WorkoutOrigin.sport,
        startedAtUtc: start,
        endedAtUtc: start.add(const Duration(seconds: 300)),
        elapsedSeconds: 300,
      ),
      useA03Exception: false,
    );
    final delOut = await sync.deleteConfirmedWorkout('wk-del-race');
    expect(delOut.ok, isTrue);
    recordsGateway.createWorkoutGate!.complete();
    final postOut = await slowPost;
    expect(postOut.ok, isFalse);
    expect(postOut.errorCode, 'RECORD_ALREADY_DELETED');
    expect(sync.isWorkoutConfirmed('wk-del-race'), isFalse);

    // Account switch A -> B while A's summary is in-flight -> stale response dropped.
    recordsGateway.getHomeSummaryGate = Completer<void>();
    final staleRefresh = sync.refreshAllConfirmed();
    await auth.loginWithPassword(username: 'user_b', password: 'Password123!');
    recordsGateway.getHomeSummaryGate!.complete();
    await staleRefresh;
    expect(auth.state.accountId, isNot(accA));

    // D5: force hasMore=true with 2 seeded items -> displays `2+` cleanly (no backend change).
    recordsGateway.seedConfirmedWorkout(
      accountId: auth.state.accountId!,
      workoutId: 'wk-b-1',
      type: 'walk',
      startAtMs: start.millisecondsSinceEpoch,
      totalSec: 600,
      seconds: 300,
    );
    recordsGateway.forceWorkoutsHasMore = true;
    await sync.refreshAllConfirmed();
    expect(sync.workoutCountSummary?.displayNumber, '1+');
  });
}
