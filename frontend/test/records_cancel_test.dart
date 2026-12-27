import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_controller.dart';
import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_secure_store.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/core/sync/records_models.dart';
import 'package:mochi_fit_sleep/core/sync/records_sync_controller.dart';
import 'package:mochi_fit_sleep/core/theme/mochi_theme.dart';
import 'package:mochi_fit_sleep/core/theme/theme_controller.dart';
import 'package:mochi_fit_sleep/features/records/records_history_page.dart';
import 'package:mochi_fit_sleep/features/workout/workout_models.dart';

import 'helpers/fake_clock.dart';
import 'helpers/stub_auth_gateway.dart';
import 'helpers/stub_records_gateway.dart';

class _QueueStore extends InMemoryKeyValueStore {
  bool failQueue = false;
  bool failCache = false;

  @override
  Future<void> writeString(String key, String value) async {
    if ((failQueue && key.startsWith('mochi_sync_queue_v1:')) ||
        (failCache && key.startsWith('mochi_sync_cache_v1:'))) {
      throw StateError('disk full');
    }
    await super.writeString(key, value);
  }
}

class _LostReplyGateway extends StubMochiRecordsGateway {
  _LostReplyGateway({
    super.nowMsProvider,
    super.accountIdResolver,
    super.saveEnabledResolver,
    super.consentVersionResolver,
  });

  bool loseDeleteReply = false;
  bool failHome = false;
  Completer<void>? deleteGate;
  DeleteRecordResponseModel? deleteOverride;
  bool losePostReply = true;
  final postOrder = <String>[];
  final deleteIds = <String>[];
  final oldHomeReady = Completer<void>();
  Completer<void>? delayHome;

  @override
  Future<HomeSummaryModel> getHomeSummary({
    required String sessionToken,
    required String day,
  }) async {
    if (failHome) throw TimeoutException("offline");
    final snapshot = await super.getHomeSummary(
      sessionToken: sessionToken,
      day: day,
    );
    final pause = delayHome;
    if (pause != null) {
      delayHome = null;
      oldHomeReady.complete();
      await pause.future;
    }
    return snapshot;
  }

  @override
  Future<ActivityConfirmResponseModel> createWorkout({
    required String sessionToken,
    required String requestId,
    required String workoutId,
    required String type,
    required int startAtMs,
    required int endedAtMs,
    required int totalSec,
    required int seconds,
    required String endReason,
    required int consentVersion,
    required String sourceEntry,
  }) async {
    postOrder.add(workoutId);
    final response = await super.createWorkout(
      sessionToken: sessionToken,
      requestId: requestId,
      workoutId: workoutId,
      type: type,
      startAtMs: startAtMs,
      endedAtMs: endedAtMs,
      totalSec: totalSec,
      seconds: seconds,
      endReason: endReason,
      consentVersion: consentVersion,
      sourceEntry: sourceEntry,
    );
    if (losePostReply) throw TimeoutException('lost POST reply');
    return response;
  }

  @override
  Future<ActivityConfirmResponseModel> createSleepSession({
    required String sessionToken,
    required String requestId,
    required String sessionId,
    required String trackId,
    required int startAtMs,
    required int endedAtMs,
    required int totalSec,
    required int seconds,
    required bool interrupted,
    required String endReason,
    required int consentVersion,
  }) async {
    postOrder.add(sessionId);
    final response = await super.createSleepSession(
      sessionToken: sessionToken,
      requestId: requestId,
      sessionId: sessionId,
      trackId: trackId,
      startAtMs: startAtMs,
      endedAtMs: endedAtMs,
      totalSec: totalSec,
      seconds: seconds,
      interrupted: interrupted,
      endReason: endReason,
      consentVersion: consentVersion,
    );
    if (losePostReply) throw TimeoutException('lost POST reply');
    return response;
  }

  @override
  Future<DeleteRecordResponseModel> deleteWorkout({
    required String sessionToken,
    required String workoutId,
    required String requestId,
  }) async {
    deleteIds.add(requestId);
    if (deleteGate != null) await deleteGate!.future;
    if (deleteOverride != null) return deleteOverride!;
    final response = await super.deleteWorkout(
      sessionToken: sessionToken,
      workoutId: workoutId,
      requestId: requestId,
    );
    if (loseDeleteReply) throw TimeoutException('lost DELETE reply');
    return response;
  }

  @override
  Future<DeleteRecordResponseModel> deleteSleepSession({
    required String sessionToken,
    required String sessionId,
    required String requestId,
  }) async {
    deleteIds.add(requestId);
    final response = await super.deleteSleepSession(
      sessionToken: sessionToken,
      sessionId: sessionId,
      requestId: requestId,
    );
    if (loseDeleteReply) throw TimeoutException('lost DELETE reply');
    return response;
  }
}

void main() {
  const password = 'Password123!';
  late FakeAppClock clock;
  late DateTime start;
  late AuthController auth;
  late _LostReplyGateway records;
  late _QueueStore store;
  late RecordsSyncController sync;

  void startSync() {
    sync = RecordsSyncController(
      clock: clock,
      store: store,
      authController: auth,
      gateway: records,
    );
  }

  setUp(() async {
    addTearDown(() => sync.dispose());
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
    records = _LostReplyGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
      accountIdResolver: (_) => auth.state.accountId,
      saveEnabledResolver: (_) => auth.state.saveEnabled,
      consentVersionResolver: (_) => auth.state.consentVersion,
    );
    store = _QueueStore();
    startSync();
    auth.addTransitionHook((event) => sync.handleAuthTransition(event));
    await auth.loginWithPassword(username: 'first_user', password: password);
  });

  Future<SyncActionOutcome> enqueue({
    bool sleep = false,
    String workoutId = 'wk-1',
  }) {
    final end = start.add(const Duration(seconds: 300));
    return sleep
        ? sync.enqueueQualifiedSleepSession(
            SleepSessionResult(
              sessionId: 'sl-1',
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
              sessionId: workoutId,
              spec: specForWorkout(WorkoutType.walk),
              origin: WorkoutOrigin.sport,
              startedAtUtc: start,
              endedAtUtc: end,
              elapsedSeconds: 300,
              saveEligibleAtStart: true,
            ),
          );
  }

  for (final sleep in [false, true]) {
    test(
      'E05: lost POST and DELETE replies survive restart, sleep=$sleep',
      () async {
        final account = auth.state.accountId!;
        int active() => sleep
            ? records.activeSleepCount(account)
            : records.activeWorkoutCount(account);
        final posts = sleep ? records.sleepRequests : records.workoutRequests;
        await enqueue(sleep: sleep);
        expect(active(), 1);
        records.loseDeleteReply = true;
        if (sleep) {
          await sync.discardPendingSleepSession('sl-1');
        } else {
          await sync.discardPendingWorkout('wk-1');
        }
        expect(active(), 0);
        expect(sync.totalPendingCount, 1);
        expect(records.hasTrophy(account), isTrue);
        final deleteId = records.deleteIds.single;
        expect(deleteId, isNot(posts.single['requestId']));
        sync.dispose();
        startSync();
        await sync.initializeForCurrentSession();
        records.loseDeleteReply = false;
        await sync.flushPendingQueue();
        expect(records.deleteIds, [deleteId, deleteId]);
        expect(sync.totalPendingCount, 0);
        expect(posts, hasLength(1));
        expect(active(), 0);
      },
    );
  }

  test('E05: cancel while POST is in progress waits for its result', () async {
    records.losePostReply = false;
    records.createWorkoutGate = Completer<void>();
    final upload = enqueue();
    await Future<void>.delayed(Duration.zero);
    expect(records.workoutRequests, hasLength(1));
    final cancel = sync.discardPendingWorkout('wk-1');
    await Future<void>.delayed(Duration.zero);
    expect(records.deleteIds, isEmpty);
    records.createWorkoutGate!.complete();
    expect((await upload).ok, isFalse);
    expect((await cancel).ok, isTrue);
    expect(records.activeWorkoutCount(auth.state.accountId!), 0);
    expect(sync.totalPendingCount, 0);
    expect(sync.isWorkoutConfirmed('wk-1'), isFalse);
  });

  test(
    'E05: an older dashboard reply cannot undo a confirmed delete',
    () async {
      await enqueue();
      final pause = records.delayHome = Completer<void>();
      final old = sync.refreshAllConfirmed();
      await records.oldHomeReady.future;
      await sync.deleteConfirmedWorkout('wk-1');
      expect(sync.homeSummary?.todayWorkoutCount, 0);
      pause.complete();
      await old;
      expect(sync.homeSummary?.todayWorkoutCount, 0);
    },
  );

  test(
    'E05: no POST or DELETE when cancelled during the first write',
    () async {
      final upload = enqueue();
      final flush = sync.flushPendingQueue();
      final cancel = sync.discardPendingWorkout('wk-1');
      await flush;
      expect((await cancel).ok, isTrue);
      expect((await upload).ok, isFalse);
      expect(records.postOrder, isEmpty);
      expect(records.deleteIds, isEmpty);
      expect(sync.totalPendingCount, 0);
    },
  );

  test(
    'E05: a POST that did not arrive is never replayed to verify DELETE',
    () async {
      records.nextCreateSleepError = const MochiApiError(
        statusCode: 0,
        code: 'NETWORK_ERROR',
        message: 'Offline',
      );
      await enqueue(sleep: true);
      expect(records.activeSleepCount(auth.state.accountId!), 0);
      final outcome = await sync.discardPendingSleepSession('sl-1');
      expect(outcome.status, RecordSyncStatus.pending);
      final request = records.deleteIds.single;
      await sync.flushPendingQueue();
      expect(records.deleteIds, [request, request]);
      expect(records.postOrder, ['sl-1']);
      expect(sync.pendingSessions.single.cancelRequested, isTrue);
      expect(records.hasTrophy(auth.state.accountId!), isFalse);
    },
  );

  test('E05: DELETE 404 before a late POST survives restart', () async {
    records.nextCreateWorkoutError = const MochiApiError(
      statusCode: 0,
      code: 'NETWORK_ERROR',
      message: 'Timeout',
    );
    await enqueue();
    final account = auth.state.accountId!;
    final cancel = await sync.discardPendingWorkout('wk-1');
    expect(cancel.ok, isFalse);
    expect(cancel.status, RecordSyncStatus.pending);
    final request = records.deleteIds.single;
    expect(sync.pendingWorkouts.single.cancelRequestId, request);
    expect(sync.pendingWorkoutsCountForDay('2026-12-24'), 0);
    sync.dispose();
    records.seedConfirmedWorkout(
      accountId: account,
      workoutId: 'wk-1',
      type: 'walk',
      startAtMs: start.millisecondsSinceEpoch,
      totalSec: 600,
      seconds: 300,
    );
    startSync();
    await sync.initializeForCurrentSession();
    expect(records.activeWorkoutCount(account), 1);
    await sync.flushPendingQueue();
    expect(records.activeWorkoutCount(account), 0);
    expect(records.deleteIds, [request, request]);
    expect(records.postOrder, ['wk-1']);
    expect(sync.totalPendingCount, 0);
  });

  test('E05: 404 for confirmed history still clears the local item', () async {
    records.losePostReply = false;
    await enqueue();
    expect(sync.isWorkoutConfirmed('wk-1'), isTrue);
    records.nextDeleteWorkoutError = const MochiApiError(
      statusCode: 404,
      code: 'RECORD_NOT_FOUND',
      message: 'Gone',
    );
    expect((await sync.deleteConfirmedWorkout('wk-1')).ok, isTrue);
    expect(sync.isWorkoutConfirmed('wk-1'), isFalse);
  });

  test('E05: a known ID conflict is discarded locally only', () async {
    records.nextCreateWorkoutError = const MochiApiError(
      statusCode: 409,
      code: 'IDEMPOTENCY_CONFLICT',
      message: 'Conflict',
    );
    await enqueue();
    expect(sync.pendingWorkouts.single.blockedPermanent, isTrue);
    expect((await sync.discardPendingWorkout('wk-1')).ok, isTrue);
    expect(records.deleteIds, isEmpty);
    expect(sync.totalPendingCount, 0);
  });

  for (final code in ['IDEMPOTENCY_CONFLICT', 'CONSENT_DISABLED']) {
    test('E04/E05: late $code stops the pending DELETE', () async {
      if (code == 'CONSENT_DISABLED') await enqueue(sleep: true);
      records.createWorkoutGate = Completer<void>();
      records.nextCreateWorkoutError = MochiApiError(
        statusCode: code == 'CONSENT_DISABLED' ? 403 : 409,
        code: code,
        message: 'Conflict',
      );
      final upload = enqueue();
      await Future<void>.delayed(Duration.zero);
      final cancel = sync.discardPendingWorkout('wk-1');
      await Future<void>.delayed(Duration.zero);
      records.createWorkoutGate!.complete();
      await upload;
      await cancel;
      expect(records.deleteIds, isEmpty);
      expect(sync.totalPendingCount, 0);
    });
  }

  test('E05: cancellation of an offline-only write is local', () async {
    records.nextCreateWorkoutError = const MochiApiError(
      statusCode: 503,
      code: 'AUTH_CHANNEL_DISABLED',
      message: 'No endpoint',
    );
    await enqueue();
    expect((await sync.discardPendingWorkout('wk-1')).ok, isTrue);
    expect(records.deleteIds, isEmpty);
    expect(sync.totalPendingCount, 0);
  });

  test('E05: failed local discard can be retried without a POST', () async {
    records.nextCreateWorkoutError = const MochiApiError(
      statusCode: 503,
      code: 'AUTH_CHANNEL_DISABLED',
      message: 'No endpoint',
    );
    await enqueue();
    store.failQueue = true;
    final result = await sync.discardPendingWorkout('wk-1');
    expect(result.errorCode, 'LOCAL_STORAGE_ERROR');
    expect(sync.totalPendingCount, 1);
    store.failQueue = false;
    await sync.flushPendingQueue();
    expect(records.postOrder, ['wk-1']);
    expect((await sync.discardPendingWorkout('wk-1')).ok, isTrue);
    expect(sync.totalPendingCount, 0);
    expect(records.deleteIds, isEmpty);
  });

  test(
    'E05: cancel intent failing to persist never sends or claims success',
    () async {
      await enqueue();
      store.failQueue = true;
      final result = await sync.discardPendingWorkout('wk-1');
      expect(result.ok, isFalse);
      expect(result.errorCode, 'LOCAL_STORAGE_ERROR');
      expect(sync.pendingWorkouts.single.cancelRequested, isTrue);
      await sync.flushPendingQueue();
      expect(records.deleteIds, isEmpty);
      expect(records.postOrder, ['wk-1']);
      store.failQueue = false;
      expect((await sync.retryPendingWorkout('wk-1')).ok, isTrue);
      expect(records.deleteIds, hasLength(1));
      expect(records.postOrder, ['wk-1']);
    },
  );

  for (final revoke in [true, false]) {
    test(
      'E04/E06: abandon queued DELETE before sending, revoke=$revoke',
      () async {
        records.createWorkoutGate = Completer<void>();
        final upload = enqueue();
        await Future<void>.delayed(Duration.zero);
        expect(records.postOrder, ['wk-1']);
        final cancel = sync.discardPendingWorkout('wk-1');
        await Future<void>.delayed(Duration.zero);
        if (revoke) {
          expect((await sync.revokeSaveConsentWithFreeze()).ok, isTrue);
        } else {
          await auth.loginWithPassword(
            username: 'second_user',
            password: password,
          );
        }
        records.createWorkoutGate!.complete();
        await upload;
        expect((await cancel).ok, isFalse);
        await sync.flushPendingQueue();
        expect(records.deleteIds, isEmpty);
        expect(sync.totalPendingCount, 0);
      },
    );
  }

  test('E03: retry in enqueue order across activities', () async {
    await enqueue();
    clock.advance(const Duration(seconds: 1));
    await enqueue(sleep: true);
    clock.advance(const Duration(seconds: 1));
    await enqueue(workoutId: 'wk-2');
    final order = [...records.postOrder];
    records.postOrder.clear();
    records.losePostReply = false;
    await sync.flushPendingQueue();
    expect(records.postOrder, order);
    expect(sync.totalPendingCount, 0);
  });

  for (final sameId in [false, true]) {
    test('E05: ignore an unconfirmed DELETE reply, sameId=$sameId', () async {
      await enqueue();
      records.deleteOverride = DeleteRecordResponseModel(
        recordId: sameId ? 'wk-1' : 'other',
        deleted: !sameId,
        deletedAtMs: start.millisecondsSinceEpoch,
      );
      expect((await sync.discardPendingWorkout('wk-1')).ok, isFalse);
      expect(sync.pendingWorkouts.single.cancelRequested, isTrue);
      expect(records.activeWorkoutCount(auth.state.accountId!), 1);
      records.deleteOverride = null;
      await sync.flushPendingQueue();
      expect(records.activeWorkoutCount(auth.state.accountId!), 0);
      expect(records.postOrder, ['wk-1']);
    });
  }

  test('E05: an old dialog cannot cancel a replacement queue item', () async {
    await enqueue();
    final old = sync.pendingWorkouts.single.requestId;
    await auth.loginWithPassword(username: 'second_user', password: password);
    await enqueue();
    expect(sync.pendingWorkouts.single.requestId, isNot(old));
    expect(
      (await sync.discardPendingWorkout('wk-1', requestId: old)).ok,
      isFalse,
    );
    expect(sync.pendingWorkouts.single.cancelRequested, isFalse);
    expect(records.deleteIds, isEmpty);
  });

  test(
    'E05: a failed cache write cannot restore pre-delete stats offline',
    () async {
      await enqueue();
      await sync.refreshAllConfirmed();
      expect(sync.homeSummary?.todayWorkoutCount, 1);
      store.failCache = true;
      records.failHome = true;
      await sync.discardPendingWorkout('wk-1');
      sync.dispose();
      startSync();
      await sync.initializeForCurrentSession();
      expect(sync.homeSummary, isNull);
      expect(sync.workoutCountSummary, isNull);
      expect(sync.weeklyWorkouts, isNull);
    },
  );

  test(
    'E05: unconfirmed history deletion cannot erase a successful POST',
    () async {
      records.losePostReply = false;
      records.createWorkoutGate = Completer<void>();
      records.deleteGate = Completer<void>();
      records.nextDeleteWorkoutError = const MochiApiError(
        statusCode: 503,
        code: 'SERVICE_UNAVAILABLE',
        message: 'Try later',
      );
      final upload = enqueue();
      await Future<void>.delayed(Duration.zero);
      final delete = sync.deleteConfirmedWorkout('wk-1');
      records.createWorkoutGate!.complete();
      await Future<void>.delayed(Duration.zero);
      records.deleteGate!.complete();
      final reply = await upload;
      expect(reply.errorCode, isNot('RECORD_ALREADY_DELETED'));
      expect((await delete).ok, isFalse);
      await sync.flushPendingQueue();
      expect(sync.isWorkoutConfirmed('wk-1'), isTrue);
      expect(records.activeWorkoutCount(auth.state.accountId!), 1);
    },
  );

  testWidgets(
    'E05: a lost DELETE reply stays visible until the retry succeeds',
    (tester) async {
      // Bind the async storage chain to the widget test's fake clock.
      sync.dispose();
      startSync();
      await sync.initializeForCurrentSession();
      await enqueue();
      final theme = ThemeController(store: store, clock: clock);
      addTearDown(theme.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: MochiTheme.light(),
          home: RecordsHistoryPage(
            authController: auth,
            syncController: sync,
            themeController: theme,
            onBack: () {},
            onOpenLogin: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      records.loseDeleteReply = true;
      await tester.tap(find.text('放弃'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('放弃记录'));
      await tester.pumpAndSettle();
      expect(find.text('待核实删除 · 运动'), findsOneWidget);
      expect(find.text('放弃'), findsNothing);
      expect(find.text('已停止新增，待联网核实删除。'), findsOneWidget);
      records.loseDeleteReply = false;
      await tester.tap(find.text('全部重试'));
      await tester.pumpAndSettle();
      expect(find.text('待核实删除 · 运动'), findsNothing);
      expect(find.text('同步已结束，请核对最新记录。'), findsOneWidget);
      expect(records.postOrder, ['wk-1']);
    },
  );
}
