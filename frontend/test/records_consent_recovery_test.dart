import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_controller.dart';
import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_secure_store.dart';
import 'package:mochi_fit_sleep/core/session/session_auth_state.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/core/sync/records_models.dart';
import 'package:mochi_fit_sleep/core/sync/records_sync_controller.dart';
import 'package:mochi_fit_sleep/features/workout/workout_models.dart';

import 'helpers/fake_clock.dart';
import 'helpers/stub_auth_gateway.dart';
import 'helpers/stub_records_gateway.dart';

const offline = MochiApiError(
  statusCode: 503,
  code: 'NETWORK_ERROR',
  message: 'offline',
  retryable: true,
);
const disabled = MochiApiError(
  statusCode: 403,
  code: 'CONSENT_DISABLED',
  message: 'Save consent disabled.',
);

class _QueueStore extends InMemoryKeyValueStore {
  bool failWrites = false;

  @override
  Future<void> writeString(String key, String value) async {
    if (failWrites && key.startsWith('mochi_sync_queue_v1:')) {
      throw const DeviceStoreException('disk full');
    }
    await super.writeString(key, value);
  }
}

class _SecureStore extends InMemoryAuthSecureStore {
  bool failWrites = false;

  @override
  Future<void> write(String key, String value) async {
    if (failWrites) throw const DeviceStoreException('secure storage full');
    await super.write(key, value);
  }
}

class _AccountGateway extends StubMochiAuthGateway {
  _AccountGateway({required super.nowMsProvider});

  final started = Completer<void>();
  Completer<void>? holdResponse;
  final profileRead = Completer<void>();
  Completer<void>? holdProfile;

  @override
  Future<MeResponseModel> getMe({required String sessionToken}) async {
    final response = await super.getMe(sessionToken: sessionToken);
    final held = holdProfile;
    if (held != null) {
      profileRead.complete();
      await held.future;
    }
    return response;
  }

  @override
  Future<ConsentSnapshotModel> updateConsent({
    required String sessionToken,
    required String requestId,
    required bool saveEnabled,
    required String policyVersion,
    int? expectedConsentVersion,
  }) async {
    final response = await super.updateConsent(
      sessionToken: sessionToken,
      requestId: requestId,
      saveEnabled: saveEnabled,
      policyVersion: policyVersion,
      expectedConsentVersion: expectedConsentVersion,
    );
    if (holdResponse != null) {
      started.complete();
      await holdResponse!.future;
    }
    return response;
  }
}

void main() {
  final clock = FakeAppClock.fromBeijing(2026, 12, 26, 9, 0);
  final start = clock.nowUtc();
  final end = start.add(const Duration(seconds: 300));
  final workout = WorkoutResult(
    sessionId: 'walk-1',
    spec: specForWorkout(WorkoutType.walk),
    origin: WorkoutOrigin.sport,
    startedAtUtc: start,
    endedAtUtc: end,
    elapsedSeconds: 300,
    endReason: WorkoutEndReason.earlyStop,
    saveEligibleAtStart: true,
  );
  final audio = SleepSessionResult(
    sessionId: 'audio-1',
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
  );
  late _AccountGateway account;
  late AuthController auth;
  late StubMochiRecordsGateway records;
  late RecordsSyncController sync;
  late _QueueStore store;
  late _SecureStore secure;

  Future<void> boot() async {
    final bridge = StubAuthPlatformBridge();
    addTearDown(bridge.dispose);
    auth = AuthController(
      clock: clock,
      secureStore: secure,
      gateway: account,
      platformBridge: bridge,
    );
    addTearDown(auth.dispose);
    sync = RecordsSyncController(
      clock: clock,
      store: store,
      authController: auth,
      gateway: records,
    );
    addTearDown(sync.dispose);
    auth.addTransitionHook(sync.handleAuthTransition);
    await auth.initialize();
    await sync.initializeForCurrentSession();
  }

  setUp(() async {
    store = _QueueStore();
    secure = _SecureStore();
    account = _AccountGateway(
      nowMsProvider: () => start.millisecondsSinceEpoch,
    );
    records = StubMochiRecordsGateway(
      nowMsProvider: () => start.millisecondsSinceEpoch,
      accountIdResolver: (_) => auth.state.accountId,
      saveEnabledResolver: (_) => auth.state.saveEnabled,
      consentVersionResolver: (_) => auth.state.consentVersion,
    );
    await boot();
    account.seedPasswordAccount(
      username: 'user_a',
      password: 'Password123!',
      saveEnabled: true,
    );
    expect(
      (await auth.loginWithPassword(
        username: 'user_a',
        password: 'Password123!',
      )).ok,
      isTrue,
    );
  });

  Future<void> enqueueBoth() async {
    records.nextCreateWorkoutError = offline;
    records.nextCreateSleepError = offline;
    await sync.enqueueAuthorizedWorkout(workout);
    await sync.enqueueQualifiedSleepSession(audio);
    expect(sync.totalPendingCount, 2);
  }

  void expectCleared() {
    expect(sync.totalPendingCount, 0);
    expect(sync.revocationFrozen, isFalse);
    expect(sync.revocationErrorMessage, isNull);
    final key = RecordsSyncController.queueKeyForAccount(auth.state.accountId!);
    final disk = jsonDecode(store.readString(key)!);
    expect(disk['revocationFrozen'], isFalse);
    expect(disk['pendingWorkouts'], isEmpty);
    expect(disk['pendingSessions'], isEmpty);
  }

  test('E04: unresolved revocation remains frozen and reuses its operation across restart', () async {
    await enqueueBoth();
    account.nextConsentError = offline;
    expect((await sync.revokeSaveConsentWithFreeze()).ok, isFalse);
    final id = account.consentRequestIds.single;
    await boot();
    expect(sync.revocationFrozen, isTrue);
    await sync.flushPendingQueue();
    expect(records.workoutRequests, hasLength(1));
    expect(records.sleepRequests, hasLength(1));
    expect((await sync.revokeSaveConsentWithFreeze()).ok, isTrue);
    expect(account.consentRequestIds, [id, id]);
    expectCleared();
    await auth.updateSaveConsent(saveEnabled: true);
    await sync.revokeSaveConsentWithFreeze();
    expect(account.consentRequestIds.last, isNot(id));
  });

  test('E04: refresh after confirmed remote revocation drops pending data and lifts freeze', () async {
    await enqueueBoth();
    account.nextConsentError = offline;
    await sync.revokeSaveConsentWithFreeze();
    await boot();
    await account.updateConsent(
      sessionToken: auth.sessionToken!,
      requestId: 'other_device_consent',
      saveEnabled: false,
      policyVersion: auth.activePolicyVersion,
    );
    expect((await auth.refreshMe()).ok, isTrue);
    expect(auth.state.saveEnabled, isFalse);
    expectCleared();
    expect(account.consentRequestIds, hasLength(2));
  });

  for (final sleep in [true, false]) {
    test(
      'E04: ${sleep ? "sleep" : "workout"} consent rejection clears both stale queues',
      () async {
        await enqueueBoth();
        if (sleep) {
          records.nextCreateSleepError = disabled;
          await sync.retryPendingSleepSession(audio.sessionId);
        } else {
          records.nextCreateWorkoutError = disabled;
          await sync.flushPendingQueue();
          expect(records.sleepRequests, hasLength(1));
        }
        expectCleared();
      },
    );
  }

  test('E03: failed queue persistence never reports a pending save', () async {
    store.failWrites = true;
    records.nextCreateWorkoutError = offline;
    records.nextCreateSleepError = offline;
    final walk = await sync.enqueueAuthorizedWorkout(workout);
    final sleep = await sync.enqueueQualifiedSleepSession(audio);
    expect(walk.status, RecordSyncStatus.notSaved);
    expect(sleep.status, RecordSyncStatus.notSaved);
    expect(sync.totalPendingCount, 0);
    store.failWrites = false;
    await sync.flushPendingQueue();
    expect(records.workoutRequests, isEmpty);
    expect(records.sleepRequests, isEmpty);
  });

  test('E04: queue disk failure plus offline revoke cannot replay either record on restart', () async {
    await enqueueBoth();
    store.failWrites = true;
    account.nextConsentError = offline;
    expect((await sync.revokeSaveConsentWithFreeze()).ok, isFalse);
    final id = account.consentRequestIds.single;
    expect(auth.pendingRevocation?.requestId, id);
    store.failWrites = false;
    await boot();
    expect(sync.revocationFrozen, isTrue);
    await sync.flushPendingQueue();
    expect(records.workoutRequests, hasLength(1));
    expect(records.sleepRequests, hasLength(1));
    expect((await sync.revokeSaveConsentWithFreeze()).ok, isTrue);
    expect(account.consentRequestIds, [id, id]);
    expect(auth.pendingRevocation, isNull);
    await boot();
    expectCleared();
  });

  test('E04: both stores unavailable gives a visible error and purges the unprotected queue', () async {
    await enqueueBoth();
    store.failWrites = true;
    secure.failWrites = true;
    final outcome = await sync.revokeSaveConsentWithFreeze();
    expect(outcome.errorCode, 'LOCAL_STORAGE_ERROR');
    expect(outcome.message, contains('请勿重启'));
    expect(sync.revocationFrozen, isTrue);
    expect(sync.totalPendingCount, 0);
    expect(
      store.readString(
        RecordsSyncController.queueKeyForAccount(auth.state.accountId!),
      ),
      isNull,
    );
    expect(account.consentRequestIds, isEmpty);
    store.failWrites = false;
    secure.failWrites = false;
    expect((await sync.revokeSaveConsentWithFreeze()).ok, isTrue);
    expectCleared();
  });

  test(
    'E06: secure freeze fallback is account scoped and removed on logout',
    () async {
      await enqueueBoth();
      store.failWrites = true;
      account.nextConsentError = offline;
      await sync.revokeSaveConsentWithFreeze();
      expect(auth.pendingRevocation, isNotNull);
      store.failWrites = false;
      await auth.logout();
      expect(auth.pendingRevocation, isNull);
      expect(sync.revocationFrozen, isFalse);
      await auth.loginWithPassword(
        username: 'user_a',
        password: 'Password123!',
      );
      expect(sync.revocationFrozen, isFalse);
      expect(sync.totalPendingCount, 0);
    },
  );

  test('E04: retry repairs the secure snapshot before lifting freeze', () async {
    await enqueueBoth();
    secure.failWrites = true;
    expect((await sync.revokeSaveConsentWithFreeze()).ok, isFalse);
    expect(sync.revocationFrozen, isTrue);
    expect((await sync.revokeSaveConsentWithFreeze()).ok, isFalse);
    expect(sync.revocationFrozen, isTrue);
    secure.failWrites = false;
    expect((await sync.revokeSaveConsentWithFreeze()).ok, isTrue);
    expect(account.consentRequestIds, hasLength(1));
    await boot();
    expect(auth.state.saveEnabled, isFalse);
    expectCleared();
  });

  for (final expired in [false, true]) {
    test(
      'E04: late profile ${expired ? "401" : "200"} cannot purge a newer queue',
      () async {
        expect((await sync.revokeSaveConsentWithFreeze()).ok, isTrue);
        final held = account.holdProfile = Completer<void>();
        final pending = auth.refreshMe();
        await account.profileRead.future;
        expect((await auth.updateSaveConsent(saveEnabled: true)).ok, isTrue);
        final latest = auth.state.consentVersion;
        await enqueueBoth();
        if (expired) {
          held.completeError(
            const MochiApiError(
              statusCode: 401,
              code: 'SESSION_INVALID',
              message: 'Old profile request expired.',
            ),
          );
        } else {
          held.complete();
        }
        expect((await pending).ok, isFalse);
        expect(auth.state.saveEnabled, isTrue);
        expect(auth.state.consentVersion, latest);
        expect(sync.totalPendingCount, 2);
        account.holdProfile = null;
        await boot();
        expect(sync.totalPendingCount, 2);
      },
    );

    test(
      'E06: late revoke ${expired ? "401" : "200"} cannot change the new account',
      () async {
        account.seedPasswordAccount(
          username: 'user_b',
          password: 'Password123!',
          saveEnabled: true,
        );
        final held = account.holdResponse = Completer<void>();
        final pending = sync.revokeSaveConsentWithFreeze();
        await account.started.future;
        final previousId = auth.state.accountId;
        await auth.loginWithPassword(
          username: 'user_b',
          password: 'Password123!',
        );
        final nextId = auth.state.accountId;
        expect(nextId, isNot(previousId));
        if (expired) {
          held.completeError(
            const MochiApiError(
              statusCode: 401,
              code: 'SESSION_INVALID',
              message: 'Old session expired.',
            ),
          );
        } else {
          held.complete();
        }
        expect((await pending).ok, isFalse);
        expect(auth.state.accountId, nextId);
        expect(auth.state.saveEnabled, isTrue);
        expect(sync.revocationFrozen, isFalse);
        expect(auth.pendingRevocation, isNull);
      },
    );
  }
}
