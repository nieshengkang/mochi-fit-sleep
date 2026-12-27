import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_fit_sleep/core/auth/auth_controller.dart';
import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_secure_store.dart';
import 'package:mochi_fit_sleep/core/journal/journal_controller.dart';
import 'package:mochi_fit_sleep/core/journal/journal_models.dart';
import 'package:mochi_fit_sleep/core/journal/mochi_journal_gateway.dart';
import 'package:mochi_fit_sleep/core/session/session_auth_state.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/core/sync/records_models.dart';
import 'package:mochi_fit_sleep/core/sync/records_sync_controller.dart';
import 'package:mochi_fit_sleep/core/time/beijing_clock.dart';

import 'helpers/fake_clock.dart';
import 'helpers/stub_auth_gateway.dart';
import 'helpers/stub_journal_gateway.dart';
import 'helpers/stub_records_gateway.dart';

Future<({
  FakeAppClock clock,
  InMemoryKeyValueStore store,
  AuthController auth,
  StubMochiRecordsGateway recordsGateway,
  StubMochiJournalGateway journalGateway,
  RecordsSyncController sync,
  JournalController journals,
  StubAuthPlatformBridge bridge,
})> _buildRig({bool enableConsent = true}) async {
  final clock = FakeAppClock.fromBeijing(2026, 12, 24, 9, 0);
  final store = InMemoryKeyValueStore();
  final authGateway = StubMochiAuthGateway(
    nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
  );
  final bridge = StubAuthPlatformBridge();
  final auth = AuthController(
    clock: clock,
    secureStore: InMemoryAuthSecureStore(),
    gateway: authGateway,
    platformBridge: bridge,
  );
  final recordsGateway = StubMochiRecordsGateway(
    nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    accountIdResolver: (_) => auth.state.accountId,
    saveEnabledResolver: (_) => auth.state.saveEnabled,
    consentVersionResolver: (_) => auth.state.consentVersion,
  );
  final journalGateway = StubMochiJournalGateway(
    recordsGateway: recordsGateway,
    nowMsProvider: () => clock.nowUtc().millisecondsSinceEpoch,
    accountIdResolver: (_) => auth.state.accountId,
    saveEnabledResolver: (_) => auth.state.saveEnabled,
    consentVersionResolver: (_) => auth.state.consentVersion,
  );
  final sync = RecordsSyncController(
    clock: clock,
    store: store,
    authController: auth,
    gateway: recordsGateway,
  );
  final journals = JournalController(
    clock: clock,
    store: store,
    authController: auth,
    journalGateway: journalGateway,
    recordsGateway: recordsGateway,
    recordsSyncController: sync,
  );
  auth.addTransitionHook((event) async {
    await sync.handleAuthTransition(event);
    await journals.handleAuthTransition(event);
  });

  final reg = await auth.registerWithPassword(
    username: 'journal_user',
    password: 'Password123!',
  );
  expect(reg.ok, isTrue);
  if (enableConsent) {
    final consent = await auth.updateSaveConsent(saveEnabled: true);
    expect(consent.ok, isTrue);
  }
  await sync.initializeForCurrentSession();
  await journals.initializeForCurrentSession();

  return (
    clock: clock,
    store: store,
    auth: auth,
    recordsGateway: recordsGateway,
    journalGateway: journalGateway,
    sync: sync,
    journals: journals,
    bridge: bridge,
  );
}

void main() {
  test('HttpMochiJournalGateway fails closed when API URL is empty', () async {
    final gateway = HttpMochiJournalGateway(
      config: const MochiApiConfig(
        apiBaseUrl: '',
        policyVersion: kDefaultPolicyVersion,
      ),
    );
    addTearDown(gateway.close);

    expect(
      () => gateway.upsertJournal(
        sessionToken: 'tok',
        requestId: 'req-1',
        wakeDay: '2026-12-24',
        mood: 'good',
        expectedVersion: 0,
        consentVersion: 1,
      ),
      throwsA(
        isA<MochiApiError>()
            .having((e) => e.statusCode, 'statusCode', 503)
            .having((e) => e.code, 'code', 'AUTH_CHANNEL_DISABLED'),
      ),
    );
  });

  test('HttpMochiJournalGateway sends PUT, POST move, and DELETE with exact clearTimes contract', () async {
    final seen = <String>[];
    final bodies = <Map<String, dynamic>>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    server.listen((req) async {
      seen.add('${req.method} ${req.uri.path}');
      final text = await utf8.decoder.bind(req).join();
      if (text.isNotEmpty) {
        bodies.add(jsonDecode(text) as Map<String, dynamic>);
      }
      req.response.headers.contentType = ContentType.json;
      if (req.method == 'DELETE') {
        req.response.write(
          jsonEncode(<String, Object?>{
            'recordId': 'jrn_1',
            'deleted': true,
            'deletedAtMs': 1700000000000,
          }),
        );
      } else {
        req.response.write(
          jsonEncode(<String, Object?>{
            'journalId': 'jrn_1',
            'wakeDay': '2026-12-24',
            'mood': 'good',
            'bedAtMs': null,
            'wakeAtMs': null,
            'bedDurationMin': null,
            'version': 2,
            'updatedAtMs': 1700000000000,
          }),
        );
      }
      await req.response.close();
    });

    final gateway = HttpMochiJournalGateway(
      config: MochiApiConfig(
        apiBaseUrl: 'http://127.0.0.1:${server.port}',
        policyVersion: kDefaultPolicyVersion,
      ),
    );
    addTearDown(gateway.close);

    await gateway.upsertJournal(
      sessionToken: 'tok',
      requestId: 'r1',
      wakeDay: '2026-12-24',
      mood: 'good',
      clearTimes: false,
      expectedVersion: 1,
      consentVersion: 2,
    );
    await gateway.moveJournal(
      sessionToken: 'tok',
      requestId: 'r2',
      journalId: 'jrn_1',
      fromWakeDay: '2026-12-24',
      toWakeDay: '2026-12-23',
      expectedVersion: 2,
      clearTimes: true,
      consentVersion: 2,
    );
    await gateway.deleteJournal(
      sessionToken: 'tok',
      requestId: 'r3',
      journalId: 'jrn_1',
      expectedVersion: 2,
    );

    expect(seen, <String>[
      'PUT /api/v1/journals/2026-12-24',
      'POST /api/v1/journals/jrn_1/move',
      'DELETE /api/v1/journals/jrn_1',
    ]);
    expect(bodies[0].containsKey('bedAtMs'), isFalse);
    expect(bodies[0].containsKey('wakeAtMs'), isFalse);
    expect(bodies[0]['clearTimes'], isFalse);
    expect(bodies[1]['clearTimes'], isTrue);
    expect(bodies[1].containsKey('bedAtMs'), isFalse);
    expect(bodies[2]['expectedVersion'], 2);
  });

  test('D02-D04 & Q04: mood-only preserves times, clearTimes clears them, >16h allowed, average excludes null', () async {
    final rig = await _buildRig();
    addTearDown(() async {
      await Future<void>.delayed(Duration.zero);
      rig.journals.dispose();
      rig.sync.dispose();
      rig.auth.dispose();
      rig.bridge.dispose();
    });

    final bedMs = BeijingDateTime.fromDate(2026, 12, 23, 23, 0).toUtc().millisecondsSinceEpoch;
    final wakeMs = BeijingDateTime.fromDate(2026, 12, 24, 7, 0).toUtc().millisecondsSinceEpoch; // 480m
    rig.journals.stageMood('2026-12-24', JournalMood.good);
    rig.journals.stageTimes('2026-12-24', bedAtMs: bedMs, wakeAtMs: wakeMs);
    final save1 = await rig.journals.saveDraftForDay('2026-12-24');
    expect(save1.ok, isTrue);
    expect(save1.savedRecord!.bedDurationMin, 480);
    // Journals NEVER unlock star_trophy.
    expect(rig.recordsGateway.hasTrophy(rig.auth.state.accountId!), isFalse);

    // Mood-only change omits bedAtMs/wakeAtMs and preserves existing 480m duration.
    rig.journals.stageMood('2026-12-24', JournalMood.poor);
    final save2 = await rig.journals.saveDraftForDay('2026-12-24');
    expect(save2.ok, isTrue);
    expect(rig.journalGateway.upsertRequests.last['bedAtMs'], isNull);
    expect(rig.journalGateway.upsertRequests.last['wakeAtMs'], isNull);
    expect(rig.journalGateway.upsertRequests.last['clearTimes'], isFalse);
    expect(save2.savedRecord!.bedDurationMin, 480);

    // Add a second journal WITHOUT times and a third WITH >16h (17h = 1020m).
    final noTimeSave = await rig.journals.saveMoodForDay('2026-12-23', JournalMood.fine);
    expect(noTimeSave.ok, isTrue);
    expect(noTimeSave.savedRecord!.bedDurationMin, isNull);

    final longBed = BeijingDateTime.fromDate(2026, 12, 21, 14, 0).toUtc().millisecondsSinceEpoch;
    final longWake = BeijingDateTime.fromDate(2026, 12, 22, 7, 0).toUtc().millisecondsSinceEpoch;
    expect(isJournalBedDurationOver16Hours(longBed, longWake), isTrue);
    rig.journals.stageMood('2026-12-22', JournalMood.good);
    rig.journals.stageTimes('2026-12-22', bedAtMs: longBed, wakeAtMs: longWake);
    final longSave = await rig.journals.saveDraftForDay('2026-12-22');
    expect(longSave.ok, isTrue);
    expect(longSave.savedRecord!.bedDurationMin, 1020);

    // Average must exclude null (2026-12-23): floor((480 + 1020) / 2) = 750.
    expect(rig.journals.sevenDayAverageBedDurationMin, 750);

    // Explicit clearTimes sends clearTimes=true and clears both fields.
    rig.journals.stageClearTimes('2026-12-24');
    final cleared = await rig.journals.saveDraftForDay('2026-12-24');
    expect(cleared.ok, isTrue);
    expect(rig.journalGateway.upsertRequests.last['clearTimes'], isTrue);
    expect(cleared.savedRecord!.bedDurationMin, isNull);
    expect(rig.journals.sevenDayAverageBedDurationMin, 1020);
  });

  test('T5 conflicts & move: VERSION_CONFLICT preserves draft, TARGET_DAY_OCCUPIED does not overwrite, retained-time mismatch guides user', () async {
    final rig = await _buildRig();
    addTearDown(() async {
      await Future<void>.delayed(Duration.zero);
      rig.journals.dispose();
      rig.sync.dispose();
      rig.auth.dispose();
      rig.bridge.dispose();
    });

    final bedMs = BeijingDateTime.fromDate(2026, 12, 22, 23, 30).toUtc().millisecondsSinceEpoch;
    final wakeMs = BeijingDateTime.fromDate(2026, 12, 23, 7, 30).toUtc().millisecondsSinceEpoch;
    rig.journals.stageMood('2026-12-23', JournalMood.good);
    rig.journals.stageTimes('2026-12-23', bedAtMs: bedMs, wakeAtMs: wakeMs);
    final created23 = (await rig.journals.saveDraftForDay('2026-12-23')).savedRecord!;

    final created24 = (await rig.journals.saveMoodForDay('2026-12-24', JournalMood.fine)).savedRecord!;

    // Simulate external update bumping 2026-12-23 to v2.
    rig.recordsGateway.seedJournal(
      rig.auth.state.accountId!,
      JournalSummaryModel(
        journalId: created23.journalId,
        wakeDay: '2026-12-23',
        mood: 'poor',
        bedAtMs: bedMs,
        wakeAtMs: wakeMs,
        bedDurationMin: 480,
        version: 2,
        updatedAtMs: rig.clock.nowUtc().millisecondsSinceEpoch,
      ),
    );

    rig.journals.stageMood('2026-12-23', JournalMood.good);
    final conflictRes = await rig.journals.saveDraftForDay('2026-12-23');
    expect(conflictRes.ok, isFalse);
    expect(conflictRes.conflict?.kind, JournalConflictKind.versionConflict);
    expect(conflictRes.conflict?.currentServerRecord?.version, 2);
    // Draft MUST stay preserved.
    expect(rig.journals.draftForDay('2026-12-23')?.mood, JournalMood.good);

    // Retry with latest server version succeeds.
    final retried = await rig.journals.retryDraftWithLatestServerVersion('2026-12-23');
    expect(retried.ok, isTrue);
    expect(retried.savedRecord!.version, 3);

    // Move 2026-12-23 (has wakeAtMs on 23rd) -> 2026-12-22 without clearing times -> blocked with clear hint.
    final mismatchMove = await rig.journals.moveJournal(
      source: retried.savedRecord!,
      toWakeDay: '2026-12-22',
    );
    expect(mismatchMove.ok, isFalse);
    expect(mismatchMove.message, contains('清空时间'));

    // Move 2026-12-24 -> 2026-12-23 (occupied) -> TARGET_DAY_OCCUPIED, neither day overwritten.
    final occupiedMove = await rig.journals.moveJournal(
      source: created24,
      toWakeDay: '2026-12-23',
    );
    expect(occupiedMove.ok, isFalse);
    expect(occupiedMove.conflict?.kind, JournalConflictKind.targetDayOccupied);
    expect(rig.journals.confirmedForDay('2026-12-23')?.journalId, created23.journalId);
    expect(rig.journals.confirmedForDay('2026-12-24')?.journalId, created24.journalId);

    // Move 2026-12-24 -> 2026-12-22 succeeds cleanly.
    final okMove = await rig.journals.moveJournal(
      source: created24,
      toWakeDay: '2026-12-22',
    );
    expect(okMove.ok, isTrue);
    expect(rig.journals.confirmedForDay('2026-12-24'), isNull);
    expect(rig.journals.confirmedForDay('2026-12-22')?.journalId, created24.journalId);
  });

  test('D07 & midnight lock & saveEnabled=false delete: locked wakeDay stays put across midnight and old records remain deletable', () async {
    final rig = await _buildRig();
    addTearDown(() async {
      await Future<void>.delayed(Duration.zero);
      rig.journals.dispose();
      rig.sync.dispose();
      rig.auth.dispose();
      rig.bridge.dispose();
    });

    // Edit D-6 (2026-12-18 when today is 2026-12-24), then cross midnight to 2026-12-25.
    rig.journals.selectWakeDay('2026-12-18');
    rig.journals.stageMood('2026-12-18', JournalMood.fine);
    rig.clock.setBeijingTime(2026, 12, 25, 0, 1);

    // Locked wakeDay MUST NOT shift silently!
    expect(rig.journals.activeWakeDay, '2026-12-18');
    final expiredSave = await rig.journals.saveDraftForDay('2026-12-18');
    expect(expiredSave.ok, isFalse);
    expect(expiredSave.message, contains('近 7 个自然日'));
    expect(rig.journals.draftForDay('2026-12-18'), isNotNull);

    // Seed an old >7d journal and disable save consent -> delete MUST still succeed!
    final oldJournal = JournalSummaryModel(
      journalId: 'jrn_old_1',
      wakeDay: '2026-12-01',
      mood: 'good',
      version: 1,
      updatedAtMs: rig.clock.nowUtc().millisecondsSinceEpoch,
    );
    rig.recordsGateway.seedJournal(rig.auth.state.accountId!, oldJournal);
    final revoke = await rig.auth.updateSaveConsent(saveEnabled: false);
    expect(revoke.ok, isTrue);

    final del = await rig.journals.deleteJournal(oldJournal);
    expect(del.ok, isTrue);
    expect(rig.recordsGateway.findJournalById(rig.auth.state.accountId!, 'jrn_old_1'), isNull);
  });

  for (final relogin in [true, false]) {
    test('E06: journal 401 only invalidates its own session (relogin=$relogin)', () async {
      final rig = await _buildRig();
      addTearDown(() async {
        await Future<void>.delayed(Duration.zero);
        rig.journals.dispose();
        rig.sync.dispose();
        rig.auth.dispose();
        await rig.bridge.dispose();
      });

      const day = '2026-12-24';
      rig.journals.stageMood(day, JournalMood.poor);
      rig.journalGateway.upsertGate = Completer<void>();
      rig.journalGateway.nextUpsertError = const MochiApiError(
        statusCode: 401,
        code: 'SESSION_INVALID',
        message: 'Session expired.',
      );
      final first = rig.auth.sessionToken!;
      final saving = rig.journals.saveDraftForDay(day);
      expect(rig.journalGateway.upsertRequests, hasLength(1));
      if (relogin) {
        await rig.auth.loginWithPassword(
          username: 'journal_user',
          password: 'Password123!',
        );
        expect(rig.auth.sessionToken, isNot(first));
      }
      final current = rig.auth.sessionToken!;
      rig.journalGateway.upsertGate!.complete();
      final outcome = await saving;
      expect(outcome.ok, isFalse);
      expect(rig.auth.sessionToken, relogin ? current : null);
      expect(outcome.requiresLogin, !relogin);
      if (relogin) {
        expect(rig.journals.draftForDay(day), isNotNull);
        expect((await rig.journals.saveDraftForDay(day)).ok, isTrue);
      } else {
        expect(rig.journals.draftForDay(day), isNull);
      }
    });
  }

  test('E06 account switch clears drafts & state cleanly', () async {
    final rig = await _buildRig();
    addTearDown(() async {
      await Future<void>.delayed(Duration.zero);
      rig.journals.dispose();
      rig.sync.dispose();
      rig.auth.dispose();
      rig.bridge.dispose();
    });

    final firstAccount = rig.auth.state.accountId!;
    rig.journals.stageMood('2026-12-24', JournalMood.poor);
    expect(rig.journals.draftForDay('2026-12-24'), isNotNull);

    await rig.auth.logout();
    expect(rig.journals.draftForDay('2026-12-24'), isNull);
    expect(rig.store.readString(JournalController.draftsKeyForAccount(firstAccount)), isNull);
  });
}
