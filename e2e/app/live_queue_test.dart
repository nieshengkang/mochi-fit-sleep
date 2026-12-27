// Copied to frontend/test only in the isolated APP-16 Flutter test workspace.
// The server and file queue are real. Only secure storage and time are fixtures.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_fit_sleep/core/auth/auth_controller.dart';
import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_platform_bridge.dart';
import 'package:mochi_fit_sleep/core/auth/auth_secure_store.dart';
import 'package:mochi_fit_sleep/core/auth/mochi_auth_gateway.dart';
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
      final changed = Completer<int>();
      final releaseReply = Completer<void>();
      var delayPassword = false;
      final client = HttpClient()
        ..findProxy = (uri) =>
            (uri.path == '/api/v1/workouts' ||
                uri.path == '/api/v1/me/consent' ||
                (delayPassword && uri.path == passwordPath))
            ? 'PROXY 127.0.0.1:${proxy.port}'
            : 'DIRECT';
      addTearDown(() => client.close(force: true));
      final ids = <String>[];
      final workoutReplies = <int>[];
      final withdrawals = <Map<String, dynamic>>[];
      final consentReplies = <int>[];
      var offline = false;
      proxy.listen((request) async {
        final password = request.uri.path == passwordPath;
        final workout = request.uri.path == '/api/v1/workouts';
        final consent = request.uri.path == '/api/v1/me/consent';
        expect(request.method, consent ? 'PUT' : 'POST');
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

        if (offline && workout) return disconnect();
        final forward = await direct.openUrl(
          request.method,
          base.resolve(request.uri.path),
        );
        forward.headers.contentType = ContentType.json;
        forward.headers.set(
          HttpHeaders.authorizationHeader,
          request.headers.value(HttpHeaders.authorizationHeader)!,
        );
        forward.add(utf8.encode(body));
        final upstream = await forward.close();
        final reply = await utf8.decoder.bind(upstream).join();
        // Simulate a connection lost *after* the server committed the write.
        if (password) {
          changed.complete(upstream.statusCode);
          await releaseReply.future;
        } else if (revoke) {
          consentReplies.add(upstream.statusCode);
          if (consentReplies.length == 1) return disconnect();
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
      late AuthController auth;
      late RecordsSyncController queue;
      Future<void> boot() async {
        auth = AuthController(
          clock: clock,
          secureStore: secure,
          gateway: accounts,
          platformBridge: bridge,
        );
        queue = RecordsSyncController(
          clock: clock,
          store: FileKeyValueStore(directory: disk),
          authController: auth,
          gateway: records,
        );
        auth.addTransitionHook(queue.handleAuthTransition);
        await auth.initialize();
      }

      void shutdown() {
        queue.dispose();
        auth.dispose();
      }

      // Auth transitions and successful uploads schedule a background refresh.
      Future<void> settled() async {
        while (queue.loadingDashboard) {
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

      // A second write never reaches the backend. Withdrawal must discard it.
      offline = true;
      final unsent = await queue.enqueueAuthorizedWorkout(walk('queue-unsent'));
      expect(unsent.status, RecordSyncStatus.pending);
      expect(queue.totalPendingCount, 1);
      final beforeWithdrawal = auth.state.consentVersion;
      expect((await queue.revokeSaveConsentWithFreeze()).ok, isFalse);
      expect(consentReplies, [200]);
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
    },
  );
}
