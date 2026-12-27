import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_controller.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_controller.dart';
import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_platform_bridge.dart';
import 'package:mochi_fit_sleep/core/auth/auth_secure_store.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/core/theme/theme_controller.dart';
import 'package:mochi_fit_sleep/features/home/home_controller.dart';
import 'package:mochi_fit_sleep/features/workout/workout_controller.dart';
import 'package:mochi_fit_sleep/features/workout/workout_models.dart';

import 'helpers/fake_clock.dart';
import 'helpers/fake_sleep_audio_engine.dart';
import 'helpers/stub_auth_gateway.dart';

void main() {
  for (final action in [
    'email', 'expiredEmail', 'password', 'logout', 'deletion',
    'verify', 'reset', 'guestVerify', 'guestReset',
  ]) {
    test('E06: late $action cannot change the replacement account', () async {
      const password = 'Password123!';
      final clock = FakeAppClock.fromBeijing(2026, 12, 24, 9);
      final gateway = StubMochiAuthGateway(
        nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
      );
      for (final user in ['first_user', 'second_user']) {
        gateway.seedPasswordAccount(username: user, password: password);
      }
      final bridge = StubAuthPlatformBridge();
      addTearDown(bridge.dispose);
      final store = InMemoryAuthSecureStore();
      final auth = AuthController(
        clock: clock,
        secureStore: store,
        gateway: gateway,
        platformBridge: bridge,
      );
      addTearDown(auth.dispose);
      await auth.loginWithPassword(username: 'first_user', password: password);
      const email = 'first@example.test';
      final reset = action == 'reset' || action == 'guestReset';
      if (reset || action == 'verify' || action == 'guestVerify') {
        await auth.requestEmailBind(email: email);
        if (reset) {
          await auth.verifyBoundEmail(verifyToken: gateway.lastIssuedEmailVerifyToken!);
          await auth.requestPasswordReset(email: email);
        }
        if (action.startsWith('guest')) await auth.logout();
      }
      gateway.accountWriteGate = Completer<void>();
      final pending = switch (action) {
        'password' => auth.changePassword(
          currentPassword: password,
          newPassword: 'Changed123!',
        ),
        'deletion' => auth.submitAccountDeletion(confirmText: 'DELETE'),
        'logout' => auth.logout(),
        'verify' || 'guestVerify' => auth.verifyBoundEmail(
          verifyToken: gateway.lastIssuedEmailVerifyToken!,
        ),
        'reset' || 'guestReset' => auth.confirmPasswordReset(
          resetToken: gateway.lastIssuedPasswordResetToken!,
          newPassword: 'Changed123!',
        ),
        _ => auth.requestEmailBind(email: email),
      };
      if (action == 'expiredEmail') gateway.revokeAllSessionsForTest();
      final login = await auth.loginWithPassword(
        username: 'second_user',
        password: password,
      );
      expect(login.ok, isTrue);
      final current = auth.sessionToken!;
      final snapshot = await store.read(AuthController.kSessionSnapshotKey);
      gateway.accountWriteGate!.complete();
      final result = await pending;
      expect(auth.sessionToken, current);
      expect(auth.state.boundEmailHint, isNull);
      expect(auth.state.emailVerified, isFalse);
      expect(auth.deletionRecord, isNull);
      expect(await store.read(AuthController.kDeletionRecordKey), isNull);
      expect(await store.read(AuthController.kSessionSnapshotKey), snapshot);
      expect(result.ok, isFalse);
    });
  }

  test('password register defaults saveEnabled=false, handles lockout/503/policy mismatch without fake login', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 21, 9, 0);
    final secureStore = InMemoryAuthSecureStore();
    final gateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final bridge = StubAuthPlatformBridge();
    addTearDown(bridge.dispose);

    final events = <AuthTransitionEvent>[];
    final auth = AuthController(
      clock: clock,
      secureStore: secureStore,
      gateway: gateway,
      platformBridge: bridge,
    )..addTransitionHook((e) async => events.add(e));
    addTearDown(auth.dispose);

    // 503 channel disabled -> honest failure, remains guest.
    gateway.passwordEnabled = false;
    final disabledRes = await auth.registerWithPassword(
      username: 'mochi_one',
      password: 'Password123!',
    );
    expect(disabledRes.ok, isFalse);
    expect(disabledRes.errorCode, 'AUTH_CHANNEL_DISABLED');
    expect(auth.state.isLoggedIn, isFalse);

    // Policy version mismatch -> updates suggested policy without logging in.
    gateway.passwordEnabled = true;
    gateway.currentPolicyVersion = 'v2.0-legal';
    final mismatchRes = await auth.registerWithPassword(
      username: 'mochi_one',
      password: 'Password123!',
    );
    expect(mismatchRes.ok, isFalse);
    expect(mismatchRes.errorCode, 'POLICY_VERSION_MISMATCH');
    expect(auth.activePolicyVersion, 'v2.0-legal');
    expect(auth.state.isLoggedIn, isFalse);

    // Register with updated policy -> succeeds with saveEnabled=false & no guest backfill.
    final regRes = await auth.registerWithPassword(
      username: 'mochi_one',
      password: 'Password123!',
    );
    expect(regRes.ok, isTrue);
    expect(auth.state.isLoggedIn, isTrue);
    expect(auth.state.saveEnabled, isFalse);
    expect(auth.state.consentVersion, 1);
    expect(events.last.shouldBackfillGuestHistory, isFalse);

    // Logout, then trigger 5 bad passwords -> 429 AUTH_ACCOUNT_LOCKED.
    await auth.logout();
    expect(auth.state.isLoggedIn, isFalse);
    for (var i = 0; i < 4; i++) {
      final bad = await auth.loginWithPassword(
        username: 'mochi_one',
        password: 'WrongPassword!',
      );
      expect(bad.ok, isFalse);
      expect(bad.errorCode, 'AUTH_INVALID_CREDENTIALS');
    }
    final locked = await auth.loginWithPassword(
      username: 'mochi_one',
      password: 'WrongPassword!',
    );
    expect(locked.ok, isFalse);
    expect(locked.errorCode, 'AUTH_ACCOUNT_LOCKED');
    expect(locked.message, contains('锁定'));
    expect(auth.state.isLoggedIn, isFalse);
  });

  test('email bind, verify, password reset request/confirm, and channel-disabled feedback', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 21, 10, 0);
    final gateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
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

    await auth.registerWithPassword(
      username: 'email_user',
      password: 'Password123!',
    );

    // Email delivery disabled -> 503 honest feedback.
    gateway.emailEnabled = false;
    final bindDisabled = await auth.requestEmailBind(email: 'user@example.com');
    expect(bindDisabled.ok, isFalse);
    expect(bindDisabled.errorCode, 'AUTH_CHANNEL_DISABLED');

    // Enable email delivery -> bind & verify.
    gateway.emailEnabled = true;
    final bindOk = await auth.requestEmailBind(email: 'User@Example.com');
    expect(bindOk.ok, isTrue);
    expect(auth.state.boundEmailHint, 'user@example.com');
    expect(auth.state.emailVerified, isFalse);

    final badVerify = await auth.verifyBoundEmail(
      verifyToken: 'invalid_token_1234567890',
    );
    expect(badVerify.ok, isFalse);
    expect(badVerify.errorCode, 'TOKEN_INVALID_OR_EXPIRED');

    final verifyOk = await auth.verifyBoundEmail(
      verifyToken: gateway.lastIssuedEmailVerifyToken!,
    );
    expect(verifyOk.ok, isTrue);
    expect(auth.state.emailVerified, isTrue);

    // Reset password revokes current session cleanly.
    final reqReset = await auth.requestPasswordReset(email: 'user@example.com');
    expect(reqReset.ok, isTrue);
    final confirmReset = await auth.confirmPasswordReset(
      resetToken: gateway.lastIssuedPasswordResetToken!,
      newPassword: 'NewPassword456!',
    );
    expect(confirmReset.ok, isTrue);
    expect(auth.state.isLoggedIn, isFalse);

    final loginNew = await auth.loginWithPassword(
      username: 'email_user',
      password: 'NewPassword456!',
    );
    expect(loginNew.ok, isTrue);
  });

  test('WeChat challenge: stable deviceBindingHash, expiry, cancel, duplicate callback guard, and account switch isolation', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 21, 11, 0);
    final secureStore = InMemoryAuthSecureStore();
    final localStore = InMemoryKeyValueStore();
    final gateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final bridge = StubAuthPlatformBridge();
    final audioEngine = FakeSleepAudioEngine();
    addTearDown(bridge.dispose);
    addTearDown(audioEngine.dispose);

    final auth = AuthController(
      clock: clock,
      secureStore: secureStore,
      gateway: gateway,
      platformBridge: bridge,
    );
    final sleepAudio = SleepAudioController(
      clock: clock,
      store: localStore,
      engine: audioEngine,
    );
    final workout = WorkoutController(clock: clock, store: localStore);
    final home = HomeController(clock: clock);
    final theme = ThemeController(store: localStore, clock: clock);
    await theme.setPreference(ThemePreference.dark);

    auth.addTransitionHook((event) async {
      await workout.updateAuthState(event.nextState);
      await sleepAudio.updateAuthState(event.nextState);
      if (event.requiresAudioAndCacheCleanup) {
        home.resetAccountScopedState();
      }
    });
    addTearDown(() {
      auth.dispose();
      sleepAudio.dispose();
      workout.dispose();
      home.dispose();
      theme.dispose();
    });

    // Stable SHA-256 hex64 deviceBindingHash.
    final hash1 = await auth.getOrCreateDeviceBindingHash();
    final hash2 = await auth.getOrCreateDeviceBindingHash();
    expect(hash1, hash2);
    expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(hash1), isTrue);

    // Case 1: Challenge expires before callback.
    final start1 = await auth.startWechatChallenge();
    expect(start1.ok, isTrue);
    final ch1Id = auth.pendingWechatChallenge!.challengeId;
    clock.advance(const Duration(seconds: 185));
    final expiredRes = await auth.handleIncomingAuthUri(
      Uri.parse('mochifitsleep://auth/wechat-callback?challengeId=$ch1Id&action=confirm'),
    );
    expect(expiredRes.ok, isFalse);
    expect(expiredRes.errorCode, 'CHALLENGE_INVALID');
    expect(auth.pendingWechatChallenge, isNull);
    expect(auth.state.isLoggedIn, isFalse);

    // Case 2: Cancel callback clears challenge and calls backend cancel.
    await auth.startWechatChallenge();
    final ch2Id = auth.pendingWechatChallenge!.challengeId;
    final cancelRes = await auth.handleIncomingAuthUri(
      Uri.parse('mochifitsleep://auth/wechat-callback?challengeId=$ch2Id&action=cancel'),
    );
    expect(cancelRes.ok, isFalse);
    expect(gateway.wechatCancelCallCount, 1);
    expect(auth.state.isLoggedIn, isFalse);

    // Case 3: Confirmed callback logs into Account A; duplicate callback is ignored!
    await auth.startWechatChallenge();
    final ch3Id = auth.pendingWechatChallenge!.challengeId;
    gateway.confirmWechatChallengeServerSide(ch3Id, 'openid_A');
    final okA = await auth.handleIncomingAuthUri(
      Uri.parse('mochifitsleep://auth/wechat-callback?challengeId=$ch3Id&action=confirm'),
    );
    expect(okA.ok, isTrue);
    expect(auth.state.accountId, 'acc_wx_openid_A');
    expect(auth.state.saveEnabled, isFalse);
    expect(gateway.wechatExchangeCallCount, 1);

    final dup = await auth.handleIncomingAuthUri(
      Uri.parse('mochifitsleep://auth/wechat-callback?challengeId=$ch3Id&action=confirm'),
    );
    expect(dup.ok, isFalse);
    expect(gateway.wechatExchangeCallCount, 1);

    // Enable save for Account A, start audio + workout recovery + skip morning prompt.
    await auth.updateSaveConsent(saveEnabled: true);
    home.skipMorningPromptForToday();
    expect(home.skippedDayKey, isNotNull);
    workout.startWorkout(WorkoutType.walk, origin: WorkoutOrigin.sport);
    await workout.checkpoint();
    expect(localStore.readString(WorkoutController.recoveryStorageKey), isNotNull);
    await sleepAudio.playOrResume();
    expect(sleepAudio.isPlaying, isTrue);

    // Case 4: Switch to Account B via new WeChat challenge -> stops audio, clears A caches, keeps dark theme!
    await auth.startWechatChallenge();
    final ch4Id = auth.pendingWechatChallenge!.challengeId;
    gateway.confirmWechatChallengeServerSide(ch4Id, 'openid_B');
    final okB = await auth.handleIncomingAuthUri(
      Uri.parse('mochifitsleep://auth/wechat-callback?challengeId=$ch4Id&action=confirm'),
    );
    expect(okB.ok, isTrue);
    expect(auth.state.accountId, 'acc_wx_openid_B');
    expect(auth.state.saveEnabled, isFalse);
    expect(sleepAudio.state, SleepPlaybackState.idle);
    expect(audioEngine.stopCallCount, greaterThanOrEqualTo(1));
    expect(localStore.readString(WorkoutController.recoveryStorageKey), isNull);
    expect(localStore.readString(kSleepRecoveryStorageKey), isNull);
    expect(home.skippedDayKey, isNull);
    expect(theme.preference, ThemePreference.dark);
    expect(localStore.readString(ThemeController.storageKey), 'dark');
  });

  test('consent toggle failure preserves confirmed snapshot; successful revoke clears recovery snapshots', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 21, 14, 0);
    final localStore = InMemoryKeyValueStore();
    final gateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final bridge = StubAuthPlatformBridge();
    final audioEngine = FakeSleepAudioEngine();
    addTearDown(bridge.dispose);
    addTearDown(audioEngine.dispose);

    final auth = AuthController(
      clock: clock,
      secureStore: InMemoryAuthSecureStore(),
      gateway: gateway,
      platformBridge: bridge,
    );
    final workout = WorkoutController(clock: clock, store: localStore);
    final sleepAudio = SleepAudioController(
      clock: clock,
      store: localStore,
      engine: audioEngine,
    );
    auth.addTransitionHook((event) async {
      await workout.updateAuthState(event.nextState);
      await sleepAudio.updateAuthState(event.nextState);
    });
    addTearDown(() {
      auth.dispose();
      workout.dispose();
      sleepAudio.dispose();
    });

    await auth.registerWithPassword(username: 'consent_u', password: 'Password123!');
    expect(auth.state.saveEnabled, isFalse);

    // Enable save -> succeeds (consentVersion 2).
    final onRes = await auth.updateSaveConsent(saveEnabled: true);
    expect(onRes.ok, isTrue);
    expect(auth.state.saveEnabled, isTrue);
    expect(auth.state.consentVersion, 2);

    workout.startWorkout(WorkoutType.stretch, origin: WorkoutOrigin.sleep);
    await workout.checkpoint();
    await sleepAudio.playOrResume();
    expect(localStore.readString(WorkoutController.recoveryStorageKey), isNotNull);
    expect(localStore.readString(kSleepRecoveryStorageKey), isNotNull);

    // Revoke fails with 503 -> MUST NOT mutate local saveEnabled=true!
    gateway.nextConsentError = const MochiApiError(
      statusCode: 503,
      code: 'SERVICE_UNAVAILABLE',
      message: 'DB busy',
      retryable: true,
    );
    final failOff = await auth.updateSaveConsent(saveEnabled: false);
    expect(failOff.ok, isFalse);
    expect(auth.state.saveEnabled, isTrue);
    expect(auth.state.consentVersion, 2);
    expect(localStore.readString(WorkoutController.recoveryStorageKey), isNotNull);

    // Revoke succeeds -> stops recovery snapshots & disqualifies in-progress sleep save.
    final okOff = await auth.updateSaveConsent(saveEnabled: false);
    expect(okOff.ok, isTrue);
    expect(auth.state.saveEnabled, isFalse);
    expect(auth.state.consentVersion, 3);
    expect(localStore.readString(WorkoutController.recoveryStorageKey), isNull);
    expect(localStore.readString(kSleepRecoveryStorageKey), isNull);
    expect(sleepAudio.saveEligible, isFalse);
  });

  test('Apple Sign In on iOS handles cancel/503/success; 401 SESSION_INVALID and password change stop audio & keep theme', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 21, 16, 0);
    final localStore = InMemoryKeyValueStore();
    final secureStore = InMemoryAuthSecureStore();
    final gateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final bridge = StubAuthPlatformBridge(
      supportsApple: true,
      nextAppleResult: const AppleSignInBridgeResult(
        status: AppleSignInBridgeStatus.authorized,
        identityToken: 'apple_jwt_token_1234567890',
      ),
    );
    final audioEngine = FakeSleepAudioEngine();
    addTearDown(bridge.dispose);
    addTearDown(audioEngine.dispose);

    final auth = AuthController(
      clock: clock,
      secureStore: secureStore,
      gateway: gateway,
      platformBridge: bridge,
    );
    final sleepAudio = SleepAudioController(
      clock: clock,
      store: localStore,
      engine: audioEngine,
    );
    final theme = ThemeController(store: localStore, clock: clock);
    await theme.setPreference(ThemePreference.light);
    auth.addTransitionHook((e) => sleepAudio.updateAuthState(e.nextState));
    addTearDown(() {
      auth.dispose();
      sleepAudio.dispose();
      theme.dispose();
    });

    // Backend Apple channel disabled (503) -> honest failure.
    gateway.appleEnabled = false;
    final disabled = await auth.loginWithApple();
    expect(disabled.ok, isFalse);
    expect(disabled.errorCode, 'AUTH_CHANNEL_DISABLED');
    expect(auth.state.isLoggedIn, isFalse);

    // Backend Apple channel enabled -> logs in with saveEnabled=false.
    gateway.appleEnabled = true;
    final ok = await auth.loginWithApple();
    expect(ok.ok, isTrue);
    expect(auth.state.isLoggedIn, isTrue);
    expect(auth.state.saveEnabled, isFalse);
    expect(bridge.appleRequestedNonces.length, 2);

    // Global 401 SESSION_INVALID convergence stops playing audio and preserves theme.
    await sleepAudio.playOrResume();
    expect(sleepAudio.isPlaying, isTrue);
    gateway.revokeAllSessionsForTest();
    final meFail = await auth.refreshMe();
    expect(meFail.ok, isFalse);
    expect(meFail.errorCode, 'SESSION_INVALID');
    expect(auth.state.isLoggedIn, isFalse);
    expect(sleepAudio.state, SleepPlaybackState.idle);
    expect(await secureStore.read(AuthController.kSessionTokenKey), isNull);
    expect(theme.preference, ThemePreference.light);
    expect(localStore.readString(ThemeController.storageKey), 'light');
  });

  test('account deletion requires DELETE, clears sessionToken & stops audio, polls via scoped statusToken, and clears back to guest', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 21, 20, 0);
    final localStore = InMemoryKeyValueStore();
    final secureStore = InMemoryAuthSecureStore();
    final gateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final bridge = StubAuthPlatformBridge();
    final audioEngine = FakeSleepAudioEngine();
    addTearDown(bridge.dispose);
    addTearDown(audioEngine.dispose);

    final auth = AuthController(
      clock: clock,
      secureStore: secureStore,
      gateway: gateway,
      platformBridge: bridge,
    );
    final sleepAudio = SleepAudioController(
      clock: clock,
      store: localStore,
      engine: audioEngine,
    );
    final theme = ThemeController(store: localStore, clock: clock);
    await theme.setPreference(ThemePreference.dark);
    auth.addTransitionHook((e) => sleepAudio.updateAuthState(e.nextState));
    addTearDown(() {
      auth.dispose();
      sleepAudio.dispose();
      theme.dispose();
    });

    await auth.registerWithPassword(username: 'del_user', password: 'Password123!');
    final oldSessionToken = auth.sessionToken!;
    await sleepAudio.playOrResume();
    expect(sleepAudio.isPlaying, isTrue);

    // Wrong confirm text rejected without mutating session.
    final badConfirm = await auth.submitAccountDeletion(confirmText: 'delete');
    expect(badConfirm.ok, isFalse);
    expect(auth.state.isLoggedIn, isTrue);

    // Exact DELETE -> purges sessionToken, stops audio, stores scoped statusToken only.
    final delOk = await auth.submitAccountDeletion(confirmText: 'DELETE');
    expect(delOk.ok, isTrue);
    expect(auth.state.isLoggedIn, isFalse);
    expect(auth.sessionToken, isNull);
    expect(await secureStore.read(AuthController.kSessionTokenKey), isNull);
    expect(sleepAudio.state, SleepPlaybackState.idle);
    expect(theme.preference, ThemePreference.dark);
    expect(localStore.readString(ThemeController.storageKey), 'dark');

    final record = auth.deletionRecord!;
    expect(record.status, 'pending');
    expect(record.statusToken, isNot(oldSessionToken));

    // Poll progress -> uses ONLY scoped statusToken.
    gateway.setDeletionStatus(record.deletionRequestId, 'processing');
    final pollOk = await auth.refreshDeletionStatus();
    expect(pollOk.ok, isTrue);
    expect(auth.deletionRecord!.status, 'processing');
    expect(gateway.queriedDeletionBearerTokens.last, record.statusToken);

    // Clear local ticket -> clean guest state.
    await auth.clearLocalDeletionRecord();
    expect(auth.deletionRecord, isNull);
    expect(await secureStore.read(AuthController.kDeletionRecordKey), isNull);
  });

  test('cold-start incomingAuthUri before initialize hydrates persisted WeChat challenge first', () async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 21, 12, 0);
    final secureStore = InMemoryAuthSecureStore();
    final gateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final bridge = StubAuthPlatformBridge();
    addTearDown(bridge.dispose);

    // Seed pending WeChat challenge via an earlier controller instance.
    final prevAuth = AuthController(
      clock: clock,
      secureStore: secureStore,
      gateway: gateway,
      platformBridge: bridge,
    );
    final startRes = await prevAuth.startWechatChallenge();
    expect(startRes.ok, isTrue);
    final rawChallenge = await secureStore.read(AuthController.kPendingWechatChallengeKey);
    expect(rawChallenge, isNotNull);
    final decoded = jsonDecode(rawChallenge!) as Map<String, dynamic>;
    final challengeId = decoded['challengeId'] as String;
    gateway.confirmWechatChallengeServerSide(challengeId, 'openid_coldstart');
    prevAuth.dispose();

    // New controller simulating cold start where deep-link arrives before initialize().
    final coldAuth = AuthController(
      clock: clock,
      secureStore: secureStore,
      gateway: gateway,
      platformBridge: bridge,
    );
    addTearDown(coldAuth.dispose);

    final outcome = await coldAuth.handleIncomingAuthUri(
      Uri.parse('mochifitsleep://auth/wechat-callback?challengeId=$challengeId&action=confirm'),
    );
    expect(outcome.ok, isTrue);
    expect(coldAuth.state.isLoggedIn, isTrue);
    expect(coldAuth.state.accountId, 'acc_wx_openid_coldstart');
    expect(coldAuth.state.saveEnabled, isFalse);
  });
}
