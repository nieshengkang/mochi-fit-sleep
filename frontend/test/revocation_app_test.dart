import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_secure_store.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/features/home/home_page.dart';
import 'package:mochi_fit_sleep/features/workout/sport_timer_page.dart';
import 'package:mochi_fit_sleep/features/workout/workout_controller.dart';
import 'package:mochi_fit_sleep/main.dart';

import 'helpers/fake_clock.dart';
import 'helpers/fake_sleep_audio_engine.dart';
import 'helpers/stub_auth_gateway.dart';
import 'helpers/stub_records_gateway.dart';

void main() {
  for (final restart in [false, true]) {
    testWidgets('E04: unconfirmed withdrawal freezes both recovery stores (restart=$restart)', (tester) async {
      final clock = FakeAppClock.fromBeijing(2026, 12, 27, 9, 0);
      int now() => clock.nowUtc().millisecondsSinceEpoch;
      final gateway = StubMochiAuthGateway(nowMsProvider: now);
      final disk = InMemoryKeyValueStore();
      final secure = InMemoryAuthSecureStore();
      String? owner;
      var enabled = false;
      var version = 1;
      final records = StubMochiRecordsGateway(
        nowMsProvider: now,
        accountIdResolver: (_) => owner,
        saveEnabledResolver: (_) => enabled,
        consentVersionResolver: (_) => version,
      );
      Future<HomePage> boot() async {
        final engine = FakeSleepAudioEngine();
        final bridge = StubAuthPlatformBridge();
        addTearDown(engine.dispose);
        addTearDown(bridge.dispose);
        await tester.pumpWidget(MochiFitSleepApp(
          clock: clock, store: disk, authSecureStore: secure,
          sleepAudioEngine: engine, authGateway: gateway,
          recordsGateway: records, authPlatformBridge: bridge,
          enableBoundaryTimer: false,
          onAuthTransition: (event) async {
            owner = event.nextState.accountId;
            enabled = event.nextState.saveEnabled;
            version = event.nextState.consentVersion;
          },
        ));
        await tester.pumpAndSettle();
        return tester.widget<HomePage>(find.byType(HomePage));
      }

      Future<SportTimerPage> startBoth() async {
        await tester.tap(find.text('运动'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('轻松走'));
        await tester.pump();
        final page = tester.widget<SportTimerPage>(find.byType(SportTimerPage));
        expect(await page.sleepAudioController!.playOrResume(), isTrue);
        await tester.pump(const Duration(milliseconds: 100));
        return page;
      }

      final home = await boot();
      final auth = home.authController!;
      expect((await auth.registerWithPassword(
        username: 'withdraw_user', password: 'Password123!',
      )).ok, isTrue);
      expect((await auth.updateSaveConsent(saveEnabled: true)).ok, isTrue);
      await tester.pumpAndSettle();
      var page = await startBoth();
      const workoutKey = WorkoutController.recoveryStorageKey;
      final workout = disk.readString(workoutKey);
      final sleep = disk.readString(kSleepRecoveryStorageKey);
      expect(workout, isNotNull);
      expect(sleep, isNotNull);
      gateway.nextConsentError = const MochiApiError(
        statusCode: 503, code: 'NETWORK_ERROR', message: 'offline', retryable: true,
      );
      final revoke = home.syncController!.revokeSaveConsentWithFreeze();
      expect(home.syncController!.revocationFrozen, isTrue);
      expect((await revoke).ok, isFalse);
      await tester.pump();
      expect(auth.state.saveEnabled, isTrue);
      if (restart) {
        await tester.pumpWidget(const SizedBox.shrink());
        // Simulate a process exit after persisting the freeze but before cleanup.
        await disk.writeString(workoutKey, workout!);
        await disk.writeString(kSleepRecoveryStorageKey, sleep!);
        final restored = await boot();
        expect(restored.syncController!.revocationFrozen, isTrue);
        expect(disk.readString(workoutKey), isNull);
        expect(disk.readString(kSleepRecoveryStorageKey), isNull);
        page = await startBoth();
      }
      final audio = page.sleepAudioController!;
      final timer = page.workoutController;
      expect(audio.isPlaying, isTrue);
      expect(timer.hasActiveWorkout, isTrue);
      expect(audio.saveEligible, isFalse);
      expect(timer.activeSession!.saveEligibleAtStart, isFalse);
      expect(disk.readString(workoutKey), isNull);
      expect(disk.readString(kSleepRecoveryStorageKey), isNull);
      expect((await page.authController!.refreshMe()).ok, isTrue);
      expect(page.syncController!.revocationFrozen, isTrue);
      clock.advance(const Duration(seconds: 35));
      await tester.pump(const Duration(milliseconds: 400));
      expect(disk.readString(workoutKey), isNull);
      expect(disk.readString(kSleepRecoveryStorageKey), isNull);
      expect((await page.syncController!.revokeSaveConsentWithFreeze()).ok, isTrue);
      expect((await page.authController!.updateSaveConsent(saveEnabled: true)).ok, isTrue);
      expect(timer.activeSession!.saveEligibleAtStart, isFalse);
      expect(audio.saveEligible, isFalse);
      expect(records.workoutRequests, isEmpty);
      expect(records.sleepRequests, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
