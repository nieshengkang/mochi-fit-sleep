import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_secure_store.dart';
import 'package:mochi_fit_sleep/core/journal/journal_models.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/core/sync/records_models.dart';
import 'package:mochi_fit_sleep/core/time/beijing_clock.dart';
import 'package:mochi_fit_sleep/features/home/home_page.dart';
import 'package:mochi_fit_sleep/main.dart';

import 'helpers/fake_clock.dart';
import 'helpers/fake_sleep_audio_engine.dart';
import 'helpers/stub_auth_gateway.dart';
import 'helpers/stub_journal_gateway.dart';
import 'helpers/stub_records_gateway.dart';

void main() {
  const offline = MochiApiError(
    code: 'NETWORK_ERROR',
    statusCode: 503,
    message: 'offline',
    retryable: true,
  );

  Future<StubMochiJournalGateway> signedIn(WidgetTester tester) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 24, 8, 30);
    final bridge = StubAuthPlatformBridge();
    addTearDown(bridge.dispose);
    String? account;
    var enabled = false;
    var version = 1;
    int nowMs() => clock.nowUtc().millisecondsSinceEpoch;
    final records = StubMochiRecordsGateway(
      nowMsProvider: nowMs,
      accountIdResolver: (_) => account,
      saveEnabledResolver: (_) => enabled,
      consentVersionResolver: (_) => version,
    );
    final gateway = StubMochiJournalGateway(
      recordsGateway: records,
      nowMsProvider: nowMs,
      accountIdResolver: (_) => account,
      saveEnabledResolver: (_) => enabled,
      consentVersionResolver: (_) => version,
    );
    await tester.pumpWidget(
      MochiFitSleepApp(
        clock: clock,
        store: InMemoryKeyValueStore(),
        authGateway: StubMochiAuthGateway(nowMsProvider: nowMs),
        recordsGateway: records,
        journalGateway: gateway,
        authPlatformBridge: bridge,
        onAuthTransition: (event) async {
          account = event.nextState.accountId;
          enabled = event.nextState.saveEnabled;
          version = event.nextState.consentVersion;
        },
        enableBoundaryTimer: false,
      ),
    );
    await tester.pumpAndSettle();
    final auth = tester.widget<HomePage>(find.byType(HomePage)).authController!;
    final reg = await auth.registerWithPassword(
      username: 'pending_user',
      password: 'Password123!',
    );
    expect(reg.ok, isTrue);
    expect((await auth.updateSaveConsent(saveEnabled: true)).ok, isTrue);
    await tester.pumpAndSettle();
    return gateway;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  void expectLocked() {
    expect(find.text('本机已记录 · 待同步'), findsOneWidget);
    expect(find.byKey(const Key('journal_pending_banner')), findsOneWidget);
    for (final action in ['save', 'pick_times', 'move', 'delete']) {
      expect(find.byKey(Key('journal_${action}_btn')), findsNothing);
    }
  }

  testWidgets('E03: cancel a pending creation without resending the PUT', (
    tester,
  ) async {
    final gateway = await signedIn(tester);
    gateway.nextUpsertError = offline;
    await tap(tester, find.text('一般'));
    await tap(tester, find.byTooltip('返回'));
    await tap(tester, find.text('我的'));
    await tap(tester, find.byKey(const Key('profile_my_records_row')));
    await tap(tester, find.text('取消新增'));
    expect(find.textContaining('若服务端已经收到'), findsOneWidget);
    await tap(tester, find.text('保留'));
    expect(find.text('待同步 · 晨记'), findsOneWidget);
    await tap(tester, find.text('取消新增'));
    final verify = Completer<void>();
    gateway.recordsGateway.nextJournalHistoryGate = verify;
    await tap(tester, find.text('确认取消新增'));
    expect(find.text('待核实删除 · 晨记'), findsOneWidget);
    expect(find.text('取消新增'), findsNothing);
    verify.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('records_pending_queue_card')), findsNothing);
    expect(gateway.upsertRequests, hasLength(1));
    await tester.pump(const Duration(seconds: 31));
    expect(gateway.upsertRequests, hasLength(1));
  });

  testWidgets('E03: foreground retry reuses the offline request ID', (
    tester,
  ) async {
    final gateway = await signedIn(tester);
    gateway.nextUpsertError = offline;
    await tap(tester, find.text('一般'));
    expectLocked();
    expect(gateway.upsertRequests, hasLength(1));
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(gateway.upsertRequests, hasLength(2));
    expect(gateway.upsertRequests.last, gateway.upsertRequests.first);
    expect(find.byKey(const Key('journal_pending_banner')), findsNothing);
    expect(find.byKey(const Key('journal_delete_btn')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('E03/E04: retry a new journal, revoke an offline edit', (
    tester,
  ) async {
    final gateway = await signedIn(tester);
    gateway.nextUpsertError = offline;
    await tap(tester, find.text('一般'));
    expectLocked();
    await tap(tester, find.byTooltip('返回'));
    expect(find.text('一般 · 待同步'), findsOneWidget);
    expect(find.text('昨晚休息得怎么样？'), findsNothing);
    await tap(tester, find.text('助眠'));
    expect(find.text('今天：一般 · 待同步'), findsOneWidget);
    expect(find.text('今天晨记待同步'), findsOneWidget);
    await tap(tester, find.text('我的'));
    expect(find.text('1 条待同步'), findsOneWidget);
    await tap(tester, find.byKey(const Key('profile_my_records_row')));
    expect(find.text('待同步队列（1）'), findsOneWidget);
    expect(find.text('待同步 · 晨记'), findsOneWidget);
    await tap(tester, find.byKey(const Key('records_flush_all_btn')));
    expect(find.text('待同步 · 晨记'), findsNothing);
    expect(gateway.upsertRequests, hasLength(2));
    expect(gateway.upsertRequests.last, gateway.upsertRequests.first);
    await tap(tester, find.byTooltip('返回'));
    await tap(tester, find.text('今日'));
    await tap(tester, find.text('昨晚记录'));
    gateway.nextUpsertError = offline;
    await tap(tester, find.byKey(const Key('journal_mood_good')));
    await tap(tester, find.byKey(const Key('journal_save_btn')));
    expectLocked();
    await tap(tester, find.byTooltip('返回'));
    expect(find.text('睡得不错 · 待同步'), findsOneWidget);
    await tap(tester, find.text('我的'));
    await tap(tester, find.byKey(const Key('profile_data_privacy_row')));
    await tap(tester, find.byKey(const Key('privacy_save_consent_switch')));
    expect(find.textContaining('当前有 1 条待同步记录将被丢弃'), findsOneWidget);
    await tap(tester, find.text('关闭并丢弃待同步'));
    await tap(tester, find.byTooltip('返回'));
    expect(find.text('1 条待同步'), findsNothing);
    await tap(tester, find.text('今日'));
    expect(find.text('一般 · 查看晨记'), findsOneWidget);
    expect(gateway.upsertRequests, hasLength(3));
  });

  testWidgets('E03: retry names and keeps the selected move target', (
    tester,
  ) async {
    final gateway = await signedIn(tester);
    await tap(tester, find.text('一般'));
    await tap(tester, find.text('昨晚记录'));
    final account = gateway.accountIdResolver!('test-session')!;
    final source = gateway.recordsGateway.activeJournalsForAccount(account).single;
    gateway.recordsGateway.seedJournal(account, JournalSummaryModel(
      journalId: source.journalId,
      wakeDay: source.wakeDay,
      mood: 'poor',
      version: 2,
      updatedAtMs: source.updatedAtMs + 1,
    ));
    await tap(tester, find.byKey(const Key('journal_move_btn')));
    await tap(tester, find.byKey(const Key('journal_move_target_2026-12-23')));
    expect(find.text('重试移动到12月23日'), findsOneWidget);
    await tap(tester, find.byKey(const Key('journal_conflict_retry_btn')));
    expect(gateway.upsertRequests, hasLength(1));
    expect(gateway.moveRequests, hasLength(2));
    expect(gateway.moveRequests.last['expectedVersion'], 2);
    expect(gateway.moveRequests.last['toWakeDay'], '2026-12-23');
    expect(find.byKey(const Key('journal_conflict_retry_btn')), findsNothing);
  });

  testWidgets('E03: a pending move locks both days and hides the old summary', (
    tester,
  ) async {
    final gateway = await signedIn(tester);
    await tap(tester, find.text('一般'));
    await tap(tester, find.text('昨晚记录'));
    gateway.nextMoveError = offline;
    await tap(tester, find.byKey(const Key('journal_move_btn')));
    await tap(tester, find.byKey(const Key('journal_move_target_2026-12-23')));
    expectLocked();
    await tap(tester, find.byKey(const Key('journal_day_chip_2026-12-23')));
    expectLocked();
    await tap(tester, find.byTooltip('返回'));
    expect(find.text('移动中 · 待同步'), findsOneWidget);
    expect(find.text('一般 · 查看晨记'), findsNothing);
    await tap(tester, find.text('助眠'));
    expect(find.text('今天：晨记移动中 · 待同步'), findsOneWidget);
    await tap(tester, find.text('昨晚记录'));
    expect(find.text('今天醒来感觉怎么样？'), findsOneWidget);
    await tap(tester, find.text('重试同步'));
    expect(find.byKey(const Key('journal_pending_banner')), findsNothing);
    expect(gateway.moveRequests, hasLength(2));
    expect(gateway.moveRequests.last, gateway.moveRequests.first);
    await tap(tester, find.byKey(const Key('journal_day_chip_2026-12-23')));
    expect(find.byKey(const Key('journal_delete_btn')), findsOneWidget);
  });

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
