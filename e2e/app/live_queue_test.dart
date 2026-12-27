// Copied to frontend/test only in the isolated APP-16 Flutter test workspace.
// The server and file queue are real. Only secure storage and time are fixtures.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_controller.dart';
import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_platform_bridge.dart';
import 'package:mochi_fit_sleep/core/auth/auth_secure_store.dart';
import 'package:mochi_fit_sleep/core/auth/mochi_auth_gateway.dart';
import 'package:mochi_fit_sleep/core/journal/journal_controller.dart';
import 'package:mochi_fit_sleep/core/journal/journal_models.dart';
import 'package:mochi_fit_sleep/core/journal/mochi_journal_gateway.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/core/sync/mochi_records_gateway.dart';
import 'package:mochi_fit_sleep/core/sync/records_models.dart';
import 'package:mochi_fit_sleep/core/sync/records_sync_controller.dart';
import 'package:mochi_fit_sleep/core/time/beijing_clock.dart';
import 'package:mochi_fit_sleep/features/workout/workout_models.dart';

class _Clock implements AppClock {
  @override
  DateTime nowUtc() => DateTime.utc(2026, 12, 24, 2);

  @override
  Duration monotonicElapsed() => Duration.zero;
}

void main() {
  test(
    'APP-16: lost replies, disk restart, revocation and account switch',
    () async {
      final config = MochiApiConfig.fromEnvironment();
      final base = Uri.parse(config.apiBaseUrl);
      expect(base.scheme, 'http');
      expect(base.host, isIn(['127.0.0.1', 'host.docker.internal']));
      expect(base.hasPort && base.userInfo.isEmpty, isTrue);

      final disk = await Directory.systemTemp.createTemp('mochi_queue_');
      addTearDown(() => disk.delete(recursive: true));
      final proxy = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => proxy.close(force: true));
      final direct = HttpClient()..findProxy = (_) => 'DIRECT';
      addTearDown(() => direct.close(force: true));
      const passwordPath = '/api/v1/auth/password/change';
      const day = '2026-12-24';
      const journalPath = '/api/v1/journals/$day';
      const deletePaths = {
        '/api/v1/workouts/queue-cancel-walk',
        '/api/v1/sessions/queue-cancel-sleep',
      };
      const latePath = '/api/v1/workouts/queue-late-walk';
      final releaseLate = Completer<void>();
      final lateCommit = Completer<int>();
      final lateDeletes = <String>[];
      final deleteIds = <String, List<String>>{};
      final committedPosts = <String>[];
      var loseActivityReplies = false;
      final journalRequests = <Map<String, dynamic>>[];
      final journalReplies = <int>[];
      final changed = Completer<int>();
      final releaseReply = Completer<void>();
      var delayPassword = false;
      final client = HttpClient()
        ..findProxy = (uri) =>
            (uri.path == '/api/v1/workouts' ||
                uri.path == '/api/v1/me/consent' ||
                uri.path == journalPath ||
                deletePaths.contains(uri.path) ||
                uri.path == latePath ||
                uri.path == '/api/v1/sessions' ||
                (delayPassword && uri.path == passwordPath))
            ? 'PROXY 127.0.0.1:${proxy.port}'
            : 'DIRECT';
      addTearDown(() => client.close(force: true));
      final ids = <String>[];
      final workoutReplies = <int>[];
      final withdrawals = <Map<String, dynamic>>[];
      final consentReplies = <int>[];
      var offline = false;
      var dropJournalReply = true;
      proxy.listen((request) async {
        final password = request.uri.path == passwordPath;
        final workout = request.uri.path == '/api/v1/workouts';
        final consent = request.uri.path == '/api/v1/me/consent';
        final journal = request.uri.path == journalPath;
        final deleting =
            deletePaths.contains(request.uri.path) ||
            request.uri.path == latePath;
        expect(
          request.method,
          deleting
              ? 'DELETE'
              : consent || journal
              ? 'PUT'
              : 'POST',
        );
        final body = await utf8.decoder.bind(request).join();
        final payload = jsonDecode(body) as Map<String, dynamic>;
        final revoke = consent && payload['saveEnabled'] == false;
        if (revoke) withdrawals.add(payload);
        if (workout) ids.add(payload['requestId'] as String);
        Future<void> disconnect() async {
          final socket = await request.response.detachSocket(
            writeHeaders: false,
          );
          socket.destroy();
        }

        if (journal) journalRequests.add(payload);
        if (offline &&
            (workout || journal || request.uri.path == '/api/v1/sessions')) {
          return disconnect();
        }
        final forward = await direct.openUrl(
          request.method,
          base.resolve(request.uri.path),
        );
        forward.headers.contentType = ContentType.json;
        forward.headers.set(
          HttpHeaders.authorizationHeader,
          request.headers.value(HttpHeaders.authorizationHeader)!,
        );
        final latePost = workout && payload['workoutId'] == 'queue-late-walk';
        if (latePost) {
          await disconnect();
          await releaseLate.future;
        }
        forward.add(utf8.encode(body));
        final upstream = await forward.close();
        final reply = await utf8.decoder.bind(upstream).join();
        // Simulate a connection lost *after* the server committed the write.
        if (latePost) {
          lateCommit.complete(upstream.statusCode);
          return;
        }
        if (request.uri.path == latePath) {
          lateDeletes.add(payload['requestId'] as String);
          expect(upstream.statusCode, lateDeletes.length == 1 ? 404 : 200);
        } else if (deleting) {
          expect(upstream.statusCode, 200);
          final attempts = deleteIds.putIfAbsent(request.uri.path, () => []);
          attempts.add(payload['requestId'] as String);
          if (attempts.length == 1) return disconnect();
        } else if (loseActivityReplies &&
            (workout || request.uri.path == '/api/v1/sessions')) {
          expect(upstream.statusCode, 200);
          committedPosts.add(request.uri.path);
          return disconnect();
        } else if (password) {
          changed.complete(upstream.statusCode);
          await releaseReply.future;
        } else if (revoke) {
          consentReplies.add(upstream.statusCode);
          if (consentReplies.length == 1) return disconnect();
        } else if (journal) {
          journalReplies.add(upstream.statusCode);
          if (dropJournalReply) {
            dropJournalReply = false;
            return disconnect();
          }
        } else if (workout) {
          workoutReplies.add(upstream.statusCode);
          if (workoutReplies.length == 1) return disconnect();
        }
        request.response
          ..statusCode = upstream.statusCode
          ..headers.contentType = ContentType.json
          ..add(utf8.encode(reply));
        await request.response.close();
      });

      final clock = _Clock();
      final secure = InMemoryAuthSecureStore();
      final bridge = MethodChannelAuthPlatformBridge(isMobileHost: false);
      addTearDown(bridge.dispose);
      final accounts = HttpMochiAuthGateway(config: config, httpClient: client);
      final records = HttpMochiRecordsGateway(
        config: config,
        httpClient: client,
      );
      final gateway = HttpMochiJournalGateway(
        config: config,
        httpClient: client,
      );
      late JournalController journals;
      late AuthController auth;
      late RecordsSyncController queue;
      Future<void> boot() async {
        auth = AuthController(
          clock: clock,
          secureStore: secure,
          gateway: accounts,
          platformBridge: bridge,
        );
        final store = FileKeyValueStore(directory: disk);
        queue = RecordsSyncController(
          clock: clock,
          store: store,
          authController: auth,
          gateway: records,
        );
        journals = JournalController(
          clock: clock,
          store: store,
          authController: auth,
          recordsGateway: records,
          journalGateway: gateway,
          recordsSyncController: queue,
        );
        auth.addTransitionHook(queue.handleAuthTransition);
        auth.addTransitionHook(journals.handleAuthTransition);
        await auth.initialize();
      }

      void shutdown() {
        journals.dispose();
        queue.dispose();
        auth.dispose();
      }

      // Auth transitions and successful uploads schedule a background refresh.
      Future<void> settled() async {
        while (queue.loadingDashboard ||
            journals.loading ||
            queue.loadingHistory) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(queue.lastDashboardError, isNull);
      }

      WorkoutResult walk(String id) => WorkoutResult(
        sessionId: id,
        spec: specForWorkout(WorkoutType.walk),
        origin: WorkoutOrigin.sport,
        startedAtUtc: clock.nowUtc().subtract(const Duration(minutes: 5)),
        endedAtUtc: clock.nowUtc(),
        elapsedSeconds: 300,
        saveEligibleAtStart: true,
      );
      Future<void> register(String name) async {
        final result = await auth.registerWithPassword(
          username: name,
          password: 'QueueLocal#2026',
        );
        expect(result.ok, isTrue, reason: result.errorCode);
        await settled();
        expect(auth.state.saveEnabled, isFalse);
      }

      await boot();
      addTearDown(shutdown);
      await register('queue_first');
      final owner = auth.state.accountId!;
      expect((await auth.updateSaveConsent(saveEnabled: true)).ok, isTrue);
      final workout = walk('queue-threshold');
      final lost = await queue.enqueueAuthorizedWorkout(workout);
      expect(workoutReplies, [200]);
      expect(lost.status, RecordSyncStatus.pending);
      expect(queue.pendingWorkouts.single.requestId == ids.single, isTrue);
      expect(queue.homeSummary?.todayWorkoutCount, 0);
      expect(auth.state.wardrobe?.trophy.unlocked, isFalse);

      shutdown();
      await boot();
      await settled();
      expect(auth.state.accountId == owner, isTrue);
      expect(queue.pendingWorkouts.single.requestId == ids.single, isTrue);
      await queue.flushPendingQueue();
      await settled();
      expect(workoutReplies, [200, 200]);
      expect(ids.toSet(), hasLength(1));
      expect(queue.totalPendingCount, 0);
      expect(queue.isWorkoutConfirmed(workout.sessionId), isTrue);
      expect(queue.homeSummary?.todayWorkoutSeconds, 300);
      expect(queue.workoutCountSummary?.count, 1);
      expect((await auth.refreshMe()).ok, isTrue);
      expect(auth.state.wardrobe?.trophy.unlocked, isTrue);

      // E03: the first PUT committed, but the response was lost. Rebuild
      // both controllers from a new FileKeyValueStore over the same disk.
      final result = await journals.saveMoodForDay(day, JournalMood.fine);
      expect(result.errorCode, 'PENDING_SYNC');
      expect(journals.pendingCount, 1);
      expect(journals.confirmedForDay(day), isNull);
      expect(journalReplies, [200]);
      shutdown();
      await boot();
      await settled();
      expect(journals.pendingCount, 1);
      await journals.initializeForCurrentSession();
      await journals.flushPendingQueue();
      expect(journalReplies, [200, 200]);
      expect(journalRequests[1], equals(journalRequests.first));
      expect(journals.confirmedForDay(day)?.version, 1);
      expect(journals.pendingCount, 0);

      // E04: an offline edit is local only. Revoke while offline, then
      // lose the server's revocation response. Neither reboot may retry it.
      offline = true;
      await journals.saveMoodForDay(day, JournalMood.good);
      expect(journals.displayForDay(day)?.mood, 'good');
      expect(journals.confirmedForDay(day)?.mood, 'fine');
      expect(journalRequests, hasLength(3));
      expect(journals.pendingCount, 1);

      // A second write never reaches the backend. Withdrawal must discard it.
      offline = true;
      final unsent = await queue.enqueueAuthorizedWorkout(walk('queue-unsent'));
      expect(unsent.status, RecordSyncStatus.pending);
      expect(queue.totalPendingCount, 1);
      final beforeWithdrawal = auth.state.consentVersion;
      expect((await queue.revokeSaveConsentWithFreeze()).ok, isFalse);
      expect(consentReplies, [200]);
      expect(journals.pendingCount, 0);
      expect(journals.displayForDay(day)?.mood, 'fine');
      expect(journals.draftForDay(day), isNull);
      expect(queue.revocationFrozen, isTrue);
      expect(auth.state.saveEnabled, isTrue);
      expect(withdrawals.single['expectedConsentVersion'], beforeWithdrawal);
      expect(withdrawals.single['requestId'], isNotEmpty);
      final attempts = ids.length;
      shutdown();
      await boot();
      await settled();
      offline = false;
      expect(queue.revocationFrozen, isTrue);
      await queue.flushPendingQueue();
      await journals.flushPendingQueue();
      expect(journals.pendingCount, 0);
      expect(journals.displayForDay(day)?.mood, 'fine');
      expect(journalRequests, hasLength(3));
      expect(ids, hasLength(attempts));
      expect(withdrawals, hasLength(1));
      expect((await queue.revokeSaveConsentWithFreeze()).ok, isTrue);
      expect(consentReplies, [200, 200]);
      expect(withdrawals.last, equals(withdrawals.first));
      expect(queue.revocationFrozen, isFalse);
      expect(queue.totalPendingCount, 0);
      expect(auth.state.saveEnabled, isFalse);
      expect(auth.state.consentVersion, beforeWithdrawal + 1);
      expect((await auth.refreshMe()).ok, isTrue);
      expect(auth.state.consentVersion, beforeWithdrawal + 1);
      expect(auth.state.saveEnabled, isFalse);
      expect(ids, hasLength(attempts));
      expect(
        (await queue.deleteConfirmedWorkout(workout.sessionId)).ok,
        isTrue,
      );
      expect(queue.homeSummary?.todayWorkoutCount, 0);
      expect((await auth.refreshMe()).ok, isTrue);
      expect(auth.state.wardrobe?.trophy.unlocked, isTrue);

      await register('queue_second');
      expect(journals.displayForDay(day), isNull);
      expect(journalRequests, hasLength(3));
      expect(auth.state.accountId != owner, isTrue);
      expect(auth.state.wardrobe?.trophy.unlocked, isFalse);
      expect((await auth.updateSaveConsent(saveEnabled: true)).ok, isTrue);
      await queue.flushPendingQueue();
      expect(queue.totalPendingCount, 0);
      expect(queue.workoutCountSummary?.count, 0);
      expect(workoutReplies, [200, 200]);

      // A password change in a different session revokes this client while
      // two offline writes are queued. Only the first retry may reach HTTP.
      await settled();
      final secondOwner = auth.state.accountId!;
      final pendingKey = RecordsSyncController.queueKeyForAccount(secondOwner);
      offline = true;
      for (final id in ['offline-first', 'offline-second']) {
        final result = await queue.enqueueAuthorizedWorkout(walk(id));
        expect(result.status, RecordSyncStatus.pending);
      }
      expect(queue.totalPendingCount, 2);
      expect(
        FileKeyValueStore(directory: disk).readString(pendingKey),
        isNotNull,
      );
      expect(await secure.read(AuthController.kSessionTokenKey), isNotNull);
      expect(await secure.read(AuthController.kSessionSnapshotKey), isNotNull);
      final remote = await accounts.loginPassword(
        username: 'queue_second',
        password: 'QueueLocal#2026',
      );
      expect(remote.accountId == secondOwner, isTrue);
      expect(remote.sessionToken != auth.sessionToken, isTrue);
      expect(
        await accounts.changePassword(
          sessionToken: remote.sessionToken,
          requestId: 'queue-change-password-01',
          currentPassword: 'QueueLocal#2026',
          newPassword: 'QueueReplacement#2026',
        ),
        isTrue,
      );
      final beforeRetry = ids.length;
      offline = false;
      await queue.flushPendingQueue();
      expect(workoutReplies, [200, 200, 401]);
      expect(ids, hasLength(beforeRetry + 1));
      expect(auth.state.isLoggedIn, isFalse);
      expect(auth.sessionToken, isNull);
      expect(await secure.read(AuthController.kSessionTokenKey), isNull);
      expect(await secure.read(AuthController.kSessionSnapshotKey), isNull);
      expect(queue.totalPendingCount, 0);
      final cold = FileKeyValueStore(directory: disk);
      expect(cold.readString(pendingKey), isNull);
      expect(
        cold.readString(RecordsSyncController.cacheKeyForAccount(secondOwner)),
        isNull,
      );
      expect(
        cold.readString(RecordsSyncController.queueKeyForAccount(owner)),
        isNull,
      );
      expect(
        cold.readString(RecordsSyncController.cacheKeyForAccount(owner)),
        isNull,
      );

      shutdown();
      await boot();
      expect(auth.state.isLoggedIn, isFalse);
      final login = await auth.loginWithPassword(
        username: 'queue_second',
        password: 'QueueReplacement#2026',
      );
      expect(login.ok, isTrue, reason: login.errorCode);
      await settled();
      expect(auth.state.accountId == secondOwner, isTrue);
      expect(auth.state.saveEnabled, isTrue);
      await queue.flushPendingQueue();
      expect(ids, hasLength(beforeRetry + 1));
      expect(queue.workoutCountSummary?.count, 0);
      expect(auth.state.wardrobe?.trophy.unlocked, isFalse);

      // Hold a real 200 response until the other account is installed (E06).
      // The change is committed, but the old response must not clear the new login.
      delayPassword = true;
      final changing = auth.changePassword(
        currentPassword: 'QueueReplacement#2026',
        newPassword: 'QueueFinal#2026',
      );
      try {
        expect(await changed.future.timeout(const Duration(seconds: 10)), 200);
        final switched = await auth.loginWithPassword(
          username: 'queue_first',
          password: 'QueueLocal#2026',
        );
        expect(switched.ok, isTrue, reason: switched.errorCode);
        expect(auth.state.accountId == owner, isTrue);
      } finally {
        releaseReply.complete();
      }
      await changing;
      await settled();
      expect(auth.state.accountId == owner, isTrue);
      expect((await auth.refreshMe()).ok, isTrue);
      shutdown();
      await boot();
      await settled();
      expect(auth.state.accountId == owner, isTrue);
      expect(auth.state.saveEnabled, isFalse);
      expect(auth.state.wardrobe?.trophy.unlocked, isTrue);

      // E03: all three writes are disconnected BEFORE the server sees them.
      await register('queue_three');
      expect((await auth.updateSaveConsent(saveEnabled: true)).ok, isTrue);
      final start = DateTime.utc(2026, 12, 23, 15);
      final end = start.add(const Duration(minutes: 5));
      offline = true;
      final stretch = await queue.enqueueAuthorizedWorkout(
        WorkoutResult(
          sessionId: 'queue-night-stretch',
          spec: specForWorkout(WorkoutType.stretch),
          origin: WorkoutOrigin.sport,
          startedAtUtc: start,
          endedAtUtc: end,
          elapsedSeconds: 300,
          saveEligibleAtStart: true,
        ),
      );
      SleepSessionResult nightSleep(String id) => SleepSessionResult(
        sessionId: id,
        trackId: 'rain_purr_v1',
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
      final sleep = await queue.enqueueQualifiedSleepSession(
        nightSleep('queue-night-sleep'),
      );
      expect(stretch.status, RecordSyncStatus.pending);
      expect(sleep.status, RecordSyncStatus.pending);
      await journals.saveMoodForDay(day, JournalMood.good);
      expect(journals.pendingCount + queue.totalPendingCount, 3);
      expect(auth.state.wardrobe?.trophy.unlocked, isFalse);
      expect(queue.homeSummary?.nightStretchSeconds, 0);
      expect(queue.homeSummary?.nightSleepSeconds, 0);
      shutdown();
      await boot();
      await settled();
      expect(journals.pendingCount + queue.totalPendingCount, 3);
      offline = false;
      for (var retry = 0; retry < 2; retry++) {
        await queue.flushPendingQueue();
        await journals.flushPendingQueue();
        await settled();
      }
      expect(journals.pendingCount + queue.totalPendingCount, 0);
      expect(
        journalRequests.last,
        equals(journalRequests[journalRequests.length - 2]),
      );
      expect(journals.confirmedForDay(day)?.version, 1);
      expect(queue.homeSummary?.nightStretchSeconds, 300);
      expect(queue.homeSummary?.nightSleepSeconds, 300);
      expect(queue.workoutCountSummary?.count, 1);
      await queue.loadHistory(RecordHistoryCategory.sessions, reset: true);
      expect(queue.historySessions, hasLength(1));
      expect((await auth.refreshMe()).ok, isTrue);
      expect(auth.state.wardrobe?.trophy.unlocked, isTrue);

      // Another writer advances the same journal before this device moves it.
      final source = journals.confirmedForDay(day)!;
      await gateway.upsertJournal(
        sessionToken: auth.sessionToken!,
        requestId: 'queue-external-edit-0001',
        wakeDay: day,
        mood: 'poor',
        expectedVersion: 1,
        consentVersion: auth.state.consentVersion,
      );
      journals.stageMood(day, JournalMood.fine);
      const target = '2026-12-23';
      final move = await journals.moveJournal(
        source: source,
        toWakeDay: target,
      );
      expect(move.errorCode, 'VERSION_CONFLICT');
      final beforeMoveRetry = journalRequests.length;
      expect(
        (await journals.retryDraftWithLatestServerVersion(day)).ok,
        isTrue,
      );
      expect(journalRequests, hasLength(beforeMoveRetry));
      await settled();
      await journals.loadRecentSevenDays();
      expect(journals.confirmedForDay(day), isNull);
      expect(journals.confirmedForDay(target)?.journalId, source.journalId);
      expect(journals.confirmedForDay(target)?.version, 3);
      expect(journals.confirmedForDay(target)?.mood, 'fine');

      // E05: lost success followed by cancellation. Reconcile using the
      // original request, then compensate only its own confirmed ID/version.
      await register('queue_cancel');
      expect((await auth.updateSaveConsent(saveEnabled: true)).ok, isTrue);
      dropJournalReply = true;
      await journals.saveMoodForDay(day, JournalMood.poor);
      expect(journals.pendingCount, 1);
      final original = journalRequests.last;
      await journals.loadRecentSevenDays();
      expect(journals.confirmedForDay(day)?.mood, 'poor');
      expect((await journals.cancelPendingCreation(day)).ok, isTrue);
      expect(journalRequests.last, equals(original));
      expect(journals.pendingCount, 0);
      await journals.loadRecentSevenDays();
      expect(journals.confirmedForDay(day), isNull);
      expect(queue.homeSummary?.todayJournal, isNull);

      // An unsent creation must not turn into a real PUT on cancellation.
      offline = true;
      await journals.saveMoodForDay(day, JournalMood.good);
      final beforeCancel = journalRequests.length;
      offline = false;
      await journals.cancelPendingCreation(day);
      expect(journals.pendingCount, 0);
      expect(journalRequests, hasLength(beforeCancel));
      expect(journals.confirmedForDay(day), isNull);

      // Lose both POST and DELETE replies after MySQL commit. Restart with
      // persisted cancellation intent and require only the same two DELETEs.
      loseActivityReplies = true;
      const workoutId = 'queue-cancel-walk';
      const sessionId = 'queue-cancel-sleep';
      await queue.enqueueAuthorizedWorkout(walk(workoutId));
      await queue.enqueueQualifiedSleepSession(nightSleep(sessionId));
      expect(queue.totalPendingCount, 2);
      await queue.loadHistory(RecordHistoryCategory.workouts, reset: true);
      expect(queue.historyWorkouts, hasLength(1));
      await queue.loadHistory(RecordHistoryCategory.sessions, reset: true);
      expect(queue.historySessions, hasLength(1));
      expect((await queue.discardPendingWorkout(workoutId)).ok, isFalse);
      expect((await queue.discardPendingSleepSession(sessionId)).ok, isFalse);
      expect(queue.pendingWorkouts.single.cancelRequested, isTrue);
      expect(queue.pendingSessions.single.cancelRequested, isTrue);
      expect(deleteIds.keys.toSet(), deletePaths);
      await settled();
      shutdown();
      await boot();
      await settled();
      await queue.flushPendingQueue();
      await settled();
      expect(queue.totalPendingCount, 0);
      expect(committedPosts, ['/api/v1/workouts', '/api/v1/sessions']);
      for (final attempts in deleteIds.values) {
        expect(attempts, hasLength(2));
        expect(attempts.first, attempts.last);
      }
      await queue.loadHistory(RecordHistoryCategory.workouts, reset: true);
      expect(queue.historyWorkouts, isEmpty);
      await queue.loadHistory(RecordHistoryCategory.sessions, reset: true);
      expect(queue.historySessions, isEmpty);
      expect(queue.workoutCountSummary?.count, 0);
      expect(queue.homeSummary?.nightSleepSeconds, 0);

      // A timed-out POST can reach MySQL *after* the first DELETE got a 404.
      // Hold its original body in the proxy until cancellation is durable.
      const lateId = 'queue-late-walk';
      await queue.enqueueAuthorizedWorkout(walk(lateId));
      expect(queue.totalPendingCount, 1);
      final beforeLate = ids.length;
      final unconfirmed = await queue.discardPendingWorkout(lateId);
      expect(unconfirmed.ok, isFalse);
      expect(unconfirmed.errorCode, 'RECORD_NOT_FOUND');
      expect(queue.pendingWorkouts.single.cancelRequested, isTrue);
      await settled();
      shutdown();
      releaseLate.complete();
      expect(await lateCommit.future.timeout(const Duration(seconds: 5)), 200);
      await boot();
      await settled();
      await queue.flushPendingQueue();
      await settled();
      expect(lateDeletes, hasLength(2));
      expect(lateDeletes.first, lateDeletes.last);
      expect(ids, hasLength(beforeLate));
      expect(queue.totalPendingCount, 0);
      await queue.loadHistory(RecordHistoryCategory.workouts, reset: true);
      expect(queue.historyWorkouts, isEmpty);
      expect(queue.workoutCountSummary?.count, 0);
    },
  );
}
