import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mochi_fit_sleep/core/auth/auth_secure_store.dart';
import 'package:mochi_fit_sleep/core/journal/journal_models.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/core/sync/records_models.dart';
import 'package:mochi_fit_sleep/core/time/beijing_clock.dart';
import 'package:mochi_fit_sleep/main.dart';

import 'helpers/fake_clock.dart';
import 'helpers/fake_sleep_audio_engine.dart';
import 'helpers/stub_auth_gateway.dart';
import 'helpers/stub_journal_gateway.dart';
import 'helpers/stub_records_gateway.dart';

void main() {
  testWidgets('guest mood tap redirects to 01 login, cancelling preserves draft, login + consent saves and syncs 02/04/05/08', (
    WidgetTester tester,
  ) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 24, 8, 30);
    final authGateway = StubMochiAuthGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    );
    final bridge = StubAuthPlatformBridge();
    final sleepEngine = FakeSleepAudioEngine();
    String? activeAccountId;
    bool activeSaveEnabled = false;
    int activeConsentVersion = 1;

    final recordsGateway = StubMochiRecordsGateway(
      nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
      accountIdResolver: (_) => activeAccountId,
      saveEnabledResolver: (_) => activeSaveEnabled,
      consentVersionResolver: (_) => activeConsentVersion,
    );
    final journalGateway = StubMochiJournalGateway(
      recordsGateway: recordsGateway,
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
        store: InMemoryKeyValueStore(),
        sleepAudioEngine: sleepEngine,
        authSecureStore: InMemoryAuthSecureStore(),
        authGateway: authGateway,
        recordsGateway: recordsGateway,
        journalGateway: journalGateway,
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

    // 02 morning prompt -> guest taps mood -> opens 01 Login/Register -> cancel returns to 02.
    expect(find.text('昨晚休息得怎么样？'), findsOneWidget);
    await tester.tap(find.text('睡得不错'));
    await tester.pumpAndSettle();
    expect(find.text('登录与注册'), findsOneWidget);
    await tester.tap(find.text('暂不登录'));
    await tester.pumpAndSettle();
    expect(find.text('昨晚休息得怎么样？'), findsOneWidget);

    // Open 08 Sleep Report -> guest draft from 02 is preserved (NOT saved).
    await tester.ensureVisible(find.text('昨晚记录'));
    await tester.tap(find.text('昨晚记录'));
    await tester.pumpAndSettle();
    expect(find.text('登录并保存晨记'), findsOneWidget);
    expect(journalGateway.upsertRequests, isEmpty);

    // Register & enable save consent, then return to 08 and save explicitly.
    await tester.ensureVisible(find.byKey(const Key('journal_save_btn')));
    await tester.tap(find.byKey(const Key('journal_save_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('账号注册'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('auth_register_username_field')), 'jui_user');
    await tester.enterText(find.byKey(const Key('auth_register_password_field')), 'Password123!');
    await tester.enterText(find.byKey(const Key('auth_register_confirm_field')), 'Password123!');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('auth_register_submit_btn')));
    await tester.tap(find.byKey(const Key('auth_register_submit_btn')));
    await tester.pumpAndSettle();

    // Draft still preserved after login (never auto-uploaded); saveEnabled is still false.
    expect(journalGateway.upsertRequests, isEmpty);
    expect(find.byKey(const Key('journal_consent_banner')), findsOneWidget);

    // Jump to Data & Privacy via "去开启", enable save consent, return to 08.
    await tester.ensureVisible(find.text('去开启'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('去开启'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('privacy_save_consent_switch')));
    await tester.tap(find.byKey(const Key('privacy_save_consent_switch')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    // Navigate back to 08 via 02 "昨晚记录" card -> save preserved draft.
    await tester.ensureVisible(find.text('昨晚记录'));
    await tester.tap(find.text('昨晚记录'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('journal_save_btn')));
    await tester.tap(find.byKey(const Key('journal_save_btn')));
    await tester.pumpAndSettle();
    expect(journalGateway.upsertRequests.length, 1);
    expect(recordsGateway.hasTrophy(activeAccountId!), isFalse);

    // Return to 02 -> morning prompt hidden, duo card shows saved mood.
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('昨晚休息得怎么样？'), findsNothing);
    expect(find.textContaining('睡得不错'), findsOneWidget);

    // Check 04 Sleep Overview shows real journal headline.
    await tester.tap(find.text('助眠'));
    await tester.pumpAndSettle();
    expect(find.textContaining('今天：睡得不错'), findsOneWidget);

    // Delete from 08 -> refreshes back cleanly.
    await tester.ensureVisible(find.text('昨晚记录'));
    await tester.tap(find.text('昨晚记录'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('journal_delete_btn')));
    await tester.tap(find.byKey(const Key('journal_delete_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认删除'));
    await tester.pumpAndSettle();
    expect(recordsGateway.findJournalByDay(activeAccountId!, '2026-12-24'), isNull);
  });

  testWidgets('320x568 @ 1.6x: 08 journal trend renders missing gaps, excludes null from mean, and fits with zero overflow', (
    WidgetTester tester,
  ) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 24, 15, 0);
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
    final journalGateway = StubMochiJournalGateway(
      recordsGateway: recordsGateway,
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
          journalGateway: journalGateway,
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

    // Register & seed sparse journals (today with 8h, D-2 without times, D-4 with 17h >16h).
    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile_identity_card')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('账号注册'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('auth_register_username_field')), 'tiny_jrn');
    await tester.enterText(find.byKey(const Key('auth_register_password_field')), 'Password123!');
    await tester.enterText(find.byKey(const Key('auth_register_confirm_field')), 'Password123!');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('auth_register_submit_btn')));
    await tester.tap(find.byKey(const Key('auth_register_submit_btn')));
    await tester.pumpAndSettle();

    final bed24 = BeijingDateTime.fromDate(2026, 12, 23, 23, 0).toUtc().millisecondsSinceEpoch;
    final wake24 = BeijingDateTime.fromDate(2026, 12, 24, 7, 0).toUtc().millisecondsSinceEpoch;
    recordsGateway.seedJournal(
      activeAccountId!,
      JournalSummaryModel(
        journalId: 'j1',
        wakeDay: '2026-12-24',
        mood: 'good',
        bedAtMs: bed24,
        wakeAtMs: wake24,
        bedDurationMin: 480,
        version: 1,
        updatedAtMs: wake24,
      ),
    );
    recordsGateway.seedJournal(
      activeAccountId!,
      JournalSummaryModel(
        journalId: 'j2',
        wakeDay: '2026-12-22',
        mood: 'fine',
        version: 1,
        updatedAtMs: wake24,
      ),
    );
    final bed20 = BeijingDateTime.fromDate(2026, 12, 19, 14, 0).toUtc().millisecondsSinceEpoch;
    final wake20 = BeijingDateTime.fromDate(2026, 12, 20, 7, 0).toUtc().millisecondsSinceEpoch;
    recordsGateway.seedJournal(
      activeAccountId!,
      JournalSummaryModel(
        journalId: 'j3',
        wakeDay: '2026-12-20',
        mood: 'poor',
        bedAtMs: bed20,
        wakeAtMs: wake20,
        bedDurationMin: 1020,
        version: 1,
        updatedAtMs: wake20,
      ),
    );

    await tester.tap(find.text('助眠'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('昨晚记录'));
    await tester.tap(find.text('昨晚记录'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('journal_duration_bar_2026-12-24')), findsOneWidget);
    expect(find.byKey(const Key('journal_duration_empty_2026-12-22')), findsOneWidget);
    expect(find.byKey(const Key('journal_duration_bar_2026-12-20')), findsOneWidget);
    // Average of 480 and 1020 = 750 min = 12 小时 30 分.
    expect(find.text('平均卧床 ${formatJournalBedDurationChinese(750)}'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Select 2026-12-20 (>16h) -> non-blocking gentle reminder banner appears cleanly.
    await tester.ensureVisible(find.byKey(const Key('journal_day_chip_2026-12-20')));
    await tester.tap(find.byKey(const Key('journal_day_chip_2026-12-20')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journal_over_16h_banner')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
