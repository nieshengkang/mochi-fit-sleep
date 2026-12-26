import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_controller.dart';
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
  for (final sleep in [true, false]) {
    test(
      'E06: switching accounts during a ${sleep ? "sleep" : "workout"} queue write does not send or restore it',
      () async {
        final clock = FakeAppClock.fromBeijing(2026, 12, 24, 9, 0);
        final start = clock.nowUtc();
        const password = 'Password123!';
        final gateway = StubMochiAuthGateway(
          nowMsProvider: () => start.millisecondsSinceEpoch,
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
        final auth = AuthController(
          clock: clock,
          secureStore: InMemoryAuthSecureStore(),
          gateway: gateway,
          platformBridge: bridge,
        );
        addTearDown(auth.dispose);
        final records = StubMochiRecordsGateway(
          nowMsProvider: () => start.millisecondsSinceEpoch,
          accountIdResolver: (_) => auth.state.accountId,
          saveEnabledResolver: (_) => auth.state.saveEnabled,
          consentVersionResolver: (_) => auth.state.consentVersion,
        );
        final store = _SlowQueueStore();
        final sync = RecordsSyncController(
          clock: clock,
          store: store,
          authController: auth,
          gateway: records,
        );
        addTearDown(sync.dispose);
        final clearing = Completer<void>();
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
        final oldId = auth.state.accountId!;
        final end = start.add(const Duration(seconds: 300));
        final pending = sleep
            ? sync.enqueueQualifiedSleepSession(
                SleepSessionResult(
                  sessionId: 'first-audio',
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
                  sessionId: 'first-walk',
                  spec: specForWorkout(WorkoutType.walk),
                  origin: WorkoutOrigin.sport,
                  startedAtUtc: start,
                  endedAtUtc: end,
                  elapsedSeconds: 300,
                  endReason: WorkoutEndReason.earlyStop,
                  saveEligibleAtStart: true,
                ),
              );
        await store.started.future;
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
