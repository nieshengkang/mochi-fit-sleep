import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mochi_fit_sleep/core/auth/auth_controller.dart';
import 'package:mochi_fit_sleep/core/auth/auth_secure_store.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/core/theme/theme_controller.dart';
import 'package:mochi_fit_sleep/main.dart';

import 'helpers/fake_clock.dart';
import 'helpers/fake_sleep_audio_engine.dart';
import 'helpers/stub_auth_gateway.dart';

void main() {
  testWidgets('A01/A02: guest reaches 02 Home directly; cancelling 01 Login from Wardrobe preserves selected outfit', (
    WidgetTester tester,
  ) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 21, 10, 0);
    final gateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final bridge = StubAuthPlatformBridge(supportsApple: true);
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      MochiFitSleepApp(
        clock: clock,
        store: InMemoryKeyValueStore(),
        authSecureStore: InMemoryAuthSecureStore(),
        authGateway: gateway,
        authPlatformBridge: bridge,
        enableBoundaryTimer: false,
      ),
    );
    await tester.pumpAndSettle();

    // Direct entry on 02 Home without login gate.
    expect(find.text('早安'), findsOneWidget);

    // Go to 05 Profile -> 09 Wardrobe -> select 猫耳耳机 -> tap 保存当前装扮 -> opens 01 Login.
    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('煤球装扮'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('猫耳耳机'));
    await tester.tap(find.text('猫耳耳机'));
    await tester.pumpAndSettle();
    expect(find.text('戴上猫耳耳机，和煤球一起听雨。'), findsOneWidget);

    await tester.ensureVisible(find.text('保存当前装扮'));
    await tester.tap(find.text('保存当前装扮'));
    await tester.pumpAndSettle();
    expect(find.text('登录与注册'), findsOneWidget);
    // iOS platform shows parallel Sign in with Apple entry.
    await tester.ensureVisible(find.text('通过 Apple 登录'));
    expect(find.text('通过 Apple 登录'), findsOneWidget);

    // Cancel returns directly to Wardrobe with 猫耳耳机 still selected!
    await tester.tap(find.text('暂不登录'));
    await tester.pumpAndSettle();
    expect(find.text('煤球装扮 · 5 / 6'), findsOneWidget);
    expect(find.text('戴上猫耳耳机，和煤球一起听雨。'), findsOneWidget);
  });

  testWidgets('End-to-end UI flow: register -> default saveEnabled=false -> toggle consent -> logout stops audio & keeps theme -> delete & poll status', (
    WidgetTester tester,
  ) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 21, 21, 0);
    final localStore = InMemoryKeyValueStore();
    final secureStore = InMemoryAuthSecureStore();
    final gateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final bridge = StubAuthPlatformBridge(supportsApple: false);
    final sleepEngine = FakeSleepAudioEngine();
    addTearDown(bridge.dispose);
    addTearDown(sleepEngine.dispose);

    await tester.pumpWidget(
      MochiFitSleepApp(
        clock: clock,
        store: localStore,
        sleepAudioEngine: sleepEngine,
        authSecureStore: secureStore,
        authGateway: gateway,
        authPlatformBridge: bridge,
        enableBoundaryTimer: false,
      ),
    );
    await tester.pumpAndSettle();

    // Start sleep rain playback first.
    await tester.tap(find.text('助眠'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.bySemanticsLabel('播放雨声'));
    await tester.tap(find.bySemanticsLabel('播放雨声'));
    await tester.pumpAndSettle();
    expect(sleepEngine.startCallCount, 1);

    await tester.ensureVisible(find.text('返回助眠'));
    await tester.tap(find.text('返回助眠'));
    await tester.pumpAndSettle();

    // Set explicit light theme in Profile to verify persistence across logout/deletion.
    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('主题模式'));
    await tester.tap(find.text('主题模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('白天'));
    await tester.pumpAndSettle();
    expect(localStore.readString(ThemeController.storageKey), 'light');

    // Open 01 Login from guest card -> switch to Register -> register new account.
    await tester.tap(find.byKey(const Key('profile_identity_card')));
    await tester.pumpAndSettle();
    expect(find.text('通过 Apple 登录'), findsNothing); // Android hides Apple entry.

    await tester.tap(find.text('账号注册'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('auth_register_username_field')), 'mochi_ui');
    await tester.enterText(find.byKey(const Key('auth_register_password_field')), 'Password123!');
    await tester.enterText(find.byKey(const Key('auth_register_confirm_field')), 'Password123!');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('auth_register_submit_btn')));
    await tester.tap(find.byKey(const Key('auth_register_submit_btn')));
    await tester.pumpAndSettle();

    // Back on Profile showing logged-in account with saveEnabled=false by default.
    expect(find.text('mochi_ui'), findsOneWidget);
    expect(find.text('记录保存：未开启'), findsOneWidget);

    // Open Data & Privacy -> enable save consent -> verify switch becomes true.
    await tester.ensureVisible(find.byKey(const Key('profile_data_privacy_row')));
    await tester.tap(find.byKey(const Key('profile_data_privacy_row')));
    await tester.pumpAndSettle();
    final switchFinder = find.byKey(const Key('privacy_save_consent_switch'));
    expect(tester.widget<Switch>(switchFinder).value, isFalse);
    await tester.tap(switchFinder);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(switchFinder).value, isTrue);

    // Back to Profile -> Account & Security -> submit DELETE -> Deletion Status Page.
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile_account_security_btn')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('security_delete_account_btn')));
    await tester.tap(find.byKey(const Key('security_delete_account_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('deletion_confirm_input')), 'DELETE');
    await tester.tap(find.byKey(const Key('deletion_submit_confirm_btn')));
    await tester.pumpAndSettle();

    // Audio stopped, theme preserved, deletion status displayed and pollable.
    expect(sleepEngine.stopCallCount, greaterThanOrEqualTo(1));
    expect(localStore.readString(ThemeController.storageKey), 'light');
    expect(find.text('账号注销进度'), findsOneWidget);
    expect(find.text('已受理 · 待处理'), findsOneWidget);

    // Refresh deletion status after server transitions to processing.
    final rawTicket = await secureStore.read(AuthController.kDeletionRecordKey);
    expect(rawTicket, isNotNull);
    final delIdMatch = RegExp(r'"deletionRequestId":"([^"]+)"').firstMatch(rawTicket!);
    gateway.setDeletionStatus(delIdMatch!.group(1)!, 'processing');
    await tester.ensureVisible(find.byKey(const Key('deletion_refresh_btn')));
    await tester.tap(find.byKey(const Key('deletion_refresh_btn')));
    await tester.pumpAndSettle();
    expect(find.text('正在清理数据'), findsOneWidget);

    // Clear local deletion ticket -> clean guest mode on 05 Profile.
    await tester.ensureVisible(find.byKey(const Key('deletion_clear_local_btn')));
    await tester.tap(find.byKey(const Key('deletion_clear_local_btn')));
    await tester.pumpAndSettle();
    expect(find.text('游客模式'), findsOneWidget);
  });

  testWidgets('E07: Auth, AccountSecurity, DataPrivacy, and DeletionStatus render at 320x568 with 1.6x textScale without overflow', (
    WidgetTester tester,
  ) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 21, 20, 0);
    final gateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final bridge = StubAuthPlatformBridge(supportsApple: true);
    addTearDown(bridge.dispose);

    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 568),
          textScaler: TextScaler.linear(1.6),
        ),
        child: MochiFitSleepApp(
          clock: clock,
          store: InMemoryKeyValueStore(),
          authSecureStore: InMemoryAuthSecureStore(),
          authGateway: gateway,
          authPlatformBridge: bridge,
          enableBoundaryTimer: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 05 Profile -> 01 Login/Register (login, register, reset tabs + WeChat/Apple buttons).
    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('profile_identity_card')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('账号注册'));
    await tester.tap(find.text('账号注册'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('找回密码'));
    await tester.tap(find.text('找回密码'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Register at 320x568 @ 1.6x so we can inspect logged-in Security, Privacy, and Deletion screens.
    await tester.ensureVisible(find.text('账号注册'));
    await tester.tap(find.text('账号注册'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('auth_register_username_field')), 'tiny_screen');
    await tester.enterText(find.byKey(const Key('auth_register_password_field')), 'Password123!');
    await tester.enterText(find.byKey(const Key('auth_register_confirm_field')), 'Password123!');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('auth_register_submit_btn')));
    await tester.tap(find.byKey(const Key('auth_register_submit_btn')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Data & Privacy at 320x568 @ 1.6x.
    await tester.ensureVisible(find.byKey(const Key('profile_data_privacy_row')));
    await tester.tap(find.byKey(const Key('profile_data_privacy_row')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    // Account & Security at 320x568 @ 1.6x.
    await tester.tap(find.byKey(const Key('profile_account_security_btn')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Submit deletion -> Deletion Status at 320x568 @ 1.6x.
    await tester.ensureVisible(find.byKey(const Key('security_delete_account_btn')));
    await tester.tap(find.byKey(const Key('security_delete_account_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('deletion_confirm_input')), 'DELETE');
    await tester.tap(find.byKey(const Key('deletion_submit_confirm_btn')));
    await tester.pumpAndSettle();
    expect(find.text('账号注销进度'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('WeChat deep-link callback automatically closes AuthEntryPage and returns to Profile logged in with saveEnabled=false', (
    WidgetTester tester,
  ) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 21, 18, 0);
    final secureStore = InMemoryAuthSecureStore();
    final gateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final bridge = StubAuthPlatformBridge(supportsApple: false);
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      MochiFitSleepApp(
        clock: clock,
        store: InMemoryKeyValueStore(),
        authSecureStore: secureStore,
        authGateway: gateway,
        authPlatformBridge: bridge,
        enableBoundaryTimer: false,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile_identity_card')));
    await tester.pumpAndSettle();
    expect(find.text('登录与注册'), findsOneWidget);

    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('微信快捷登录'));
    await tester.tap(find.text('微信快捷登录'));
    await tester.pumpAndSettle();

    final rawChallenge = await secureStore.read(AuthController.kPendingWechatChallengeKey);
    expect(rawChallenge, isNotNull);
    final challengeId = RegExp(r'"challengeId":"([^"]+)"').firstMatch(rawChallenge!)!.group(1)!;
    gateway.confirmWechatChallengeServerSide(challengeId, 'openid_autoclose');

    bridge.emitIncomingLink(
      Uri.parse('mochifitsleep://auth/wechat-callback?challengeId=$challengeId&action=confirm'),
    );
    await tester.pumpAndSettle();

    expect(find.text('登录与注册'), findsNothing);
    expect(find.text('已登录账号'), findsOneWidget);
    expect(find.text('记录保存：未开启'), findsOneWidget);
  });
}
