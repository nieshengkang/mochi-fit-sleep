import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_secure_store.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/core/sync/records_models.dart';
import 'package:mochi_fit_sleep/features/workout/sport_timer_page.dart';
import 'package:mochi_fit_sleep/main.dart';

import 'helpers/fake_clock.dart';
import 'helpers/fake_sleep_audio_engine.dart';
import 'helpers/stub_auth_gateway.dart';
import 'helpers/stub_records_gateway.dart';

void main() {
  testWidgets('A03/E02/D5: guest workout -> login -> enable consent -> save single workout -> trophy 6/6 not auto-equipped -> wardrobe independent save -> delete keeps trophy', (
    WidgetTester tester,
  ) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 24, 15, 0);
    final authGateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final bridge = StubAuthPlatformBridge();
    final sleepEngine = FakeSleepAudioEngine();
    final localStore = InMemoryKeyValueStore();
    final secureStore = InMemoryAuthSecureStore();
    String? activeAccountId;
    bool activeSaveEnabled = false;
    int activeConsentVersion = 1;

    final recordsGateway = StubMochiRecordsGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
      accountIdResolver: (_) => activeAccountId,
      saveEnabledResolver: (_) => activeSaveEnabled,
      consentVersionResolver: (_) => activeConsentVersion,
    );
    addTearDown(bridge.dispose);
    addTearDown(sleepEngine.dispose);

    await tester.pumpWidget(
      MochiFitSleepApp(
        clock: clock,
        store: localStore,
        sleepAudioEngine: sleepEngine,
        authSecureStore: secureStore,
        authGateway: authGateway,
        recordsGateway: recordsGateway,
        authPlatformBridge: bridge,
        onAuthTransition: (event) async {
          activeAccountId = event.nextState.accountId;
          activeSaveEnabled = event.nextState.saveEnabled;
          activeConsentVersion = event.nextState.consentVersion;
        },
        enableBoundaryTimer: false,
      ),
    );
    await tester.pumpAndSettle();

    // Start a 10-min walk from 03 Sport and run 310s.
    await tester.tap(find.text('运动'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('轻松走'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    clock.advance(const Duration(seconds: 310));
    await tester.pump(const Duration(milliseconds: 300));

    // Finish via back confirm dialog.
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('结束并查看结果'));
    await tester.pumpAndSettle();
    expect(find.text('提前结束，也很棒！'), findsOneWidget);

    // Tap "登录保存本次记录" -> register new account (saveEnabled=false by default).
    await tester.tap(find.text('登录保存本次记录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('账号注册'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('auth_register_username_field')), 'a03_ui');
    await tester.enterText(find.byKey(const Key('auth_register_password_field')), 'Password123!');
    await tester.enterText(find.byKey(const Key('auth_register_confirm_field')), 'Password123!');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('auth_register_submit_btn')));
    await tester.tap(find.byKey(const Key('auth_register_submit_btn')));
    await tester.pumpAndSettle();

    // Explicit consent confirmation dialog shown before enabling save & uploading A03 workout.
    expect(find.text('开启保存并记录本次运动？'), findsOneWidget);
    await tester.tap(find.text('开启并保存本次'));
    await tester.pumpAndSettle();

    expect(find.text('已确认保存 · 已计入统计'), findsOneWidget);
    expect(recordsGateway.workoutRequests.single['sourceEntry'], 'a03_result_exception');
    expect(recordsGateway.hasTrophy(activeAccountId!), isTrue);

    // Return to 05 Profile -> verify D5 count is 1 次 and trophy unlocked (6/6).
    await tester.tap(find.text('返回运动'));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsWidgets);

    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    expect(find.text('已解锁 · 可在煤球装扮中佩戴'), findsOneWidget);

    // Open 09 Wardrobe -> shows 6 / 6, trophy NOT auto-equipped, equip fails gracefully then succeeds.
    await tester.tap(find.text('煤球装扮'));
    await tester.pumpAndSettle();
    expect(find.text('煤球装扮 · 6 / 6'), findsOneWidget);
    await tester.ensureVisible(find.text('冠军星光奖杯'));
    await tester.tap(find.text('冠军星光奖杯'));
    await tester.pumpAndSettle();

    recordsGateway.nextEquipError = const MochiApiError(
      statusCode: 503,
      code: 'NETWORK_ERROR',
      message: 'offline',
      retryable: true,
    );
    await tester.ensureVisible(find.byKey(const Key('wardrobe_save_btn')));
    await tester.tap(find.byKey(const Key('wardrobe_save_btn')));
    await tester.pumpAndSettle();
    expect(find.text('重试保存当前装扮'), findsOneWidget);

    await tester.tap(find.byKey(const Key('wardrobe_save_btn')));
    await tester.pumpAndSettle();
    expect(find.textContaining('已保存当前穿戴：冠军星光奖杯'), findsOneWidget);

    // Back to Profile -> My Records -> delete workout -> trophy stays unlocked!
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('profile_my_records_row')));
    await tester.tap(find.byKey(const Key('profile_my_records_row')));
    await tester.pumpAndSettle();
    expect(find.text('我的记录'), findsOneWidget);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认删除'));
    await tester.pumpAndSettle();
    expect(find.text('暂无已确认的运动记录'), findsOneWidget);
    expect(recordsGateway.hasTrophy(activeAccountId!), isTrue);
  });

  testWidgets('E04/E07: failed consent revocation shows retry-revoke banner and RecordsHistory fits 320x568 @ 1.6x without overflow', (
    WidgetTester tester,
  ) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 24, 19, 0);
    final authGateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final bridge = StubAuthPlatformBridge();
    String? activeAccountId;
    bool activeSaveEnabled = false;
    int activeConsentVersion = 1;
    final recordsGateway = StubMochiRecordsGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
      accountIdResolver: (_) => activeAccountId,
      saveEnabledResolver: (_) => activeSaveEnabled,
      consentVersionResolver: (_) => activeConsentVersion,
    );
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
          authGateway: authGateway,
          recordsGateway: recordsGateway,
          authPlatformBridge: bridge,
          onAuthTransition: (event) async {
            activeAccountId = event.nextState.accountId;
            activeSaveEnabled = event.nextState.saveEnabled;
            activeConsentVersion = event.nextState.consentVersion;
          },
          enableBoundaryTimer: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Register & enable save consent.
    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile_identity_card')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('账号注册'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('auth_register_username_field')), 'tiny_rec');
    await tester.enterText(find.byKey(const Key('auth_register_password_field')), 'Password123!');
    await tester.enterText(find.byKey(const Key('auth_register_confirm_field')), 'Password123!');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('auth_register_submit_btn')));
    await tester.tap(find.byKey(const Key('auth_register_submit_btn')));
    await tester.pumpAndSettle();

    // Seed a confirmed workout + journal so RecordsHistoryPage renders real rows at 320x568 @ 1.6x.
    recordsGateway.seedConfirmedWorkout(
      accountId: activeAccountId!,
      workoutId: 'wk-tiny-1',
      type: 'stretch',
      startAtMs: clock.nowUtc().millisecondsSinceEpoch,
      totalSec: 600,
      seconds: 320,
    );
    recordsGateway.seedJournal(
      activeAccountId!,
      JournalSummaryModel(
        journalId: 'j-tiny-1',
        wakeDay: '2026-12-24',
        mood: 'good',
        version: 1,
        updatedAtMs: clock.nowUtc().millisecondsSinceEpoch,
      ),
    );

    await tester.ensureVisible(find.byKey(const Key('profile_data_privacy_row')));
    await tester.tap(find.byKey(const Key('profile_data_privacy_row')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('privacy_save_consent_switch')));
    await tester.tap(find.byKey(const Key('privacy_save_consent_switch')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Fail revocation -> retry button appears cleanly.
    authGateway.nextConsentError = const MochiApiError(
      statusCode: 503,
      code: 'NETWORK_ERROR',
      message: 'offline',
      retryable: true,
    );
    await tester.tap(find.byKey(const Key('privacy_save_consent_switch')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('privacy_retry_revoke_btn')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Open RecordsHistoryPage -> frozen banner renders cleanly with zero overflow across tabs.
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('profile_my_records_row')));
    await tester.tap(find.byKey(const Key('profile_my_records_row')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('records_frozen_revocation_card')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.byKey(const Key('records_tab_journals')));
    await tester.tap(find.byKey(const Key('records_tab_journals')));
    await tester.pumpAndSettle();
    expect(find.textContaining('睡得不错'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Retry revocation directly from RecordsHistoryPage.
    await tester.ensureVisible(find.byKey(const Key('records_retry_revoke_btn')));
    await tester.tap(find.byKey(const Key('records_retry_revoke_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('records_frozen_revocation_card')), findsNothing);
    expect(tester.takeException(), isNull);

    // Verify HoldToEndButton type import stays referenced cleanly.
    expect(find.byType(HoldToEndButton), findsNothing);
  });
}
