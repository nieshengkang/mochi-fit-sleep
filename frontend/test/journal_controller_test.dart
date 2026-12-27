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

class _FullStore extends InMemoryKeyValueStore {
  @override
  Future<void> writeString(String key, String value) async {
    if (key.startsWith('mochi_journal_')) throw const FileSystemException('full');
    await super.writeString(key, value);
  }
}

Future<({
  FakeAppClock clock,
  InMemoryKeyValueStore store,
  AuthController auth,
  StubMochiRecordsGateway recordsGateway,
  StubMochiJournalGateway journalGateway,
  RecordsSyncController sync,
  JournalController journals,
  StubAuthPlatformBridge bridge,
})> _buildRig({bool enableConsent = true, InMemoryKeyValueStore? storage}) async {
  final clock = FakeAppClock.fromBeijing(2026, 12, 24, 9, 0);
  final store = storage ?? InMemoryKeyValueStore();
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
  const day = '2026-12-24';
  const offline = MochiApiError(
    code: 'NETWORK_ERROR', statusCode: 503, message: 'offline', retryable: true,
  );

  test('E03: restart retries the exact operation once, never an unsent draft', () async {
    final r = await _buildRig();
    r.journals.stageMood('2026-12-23', JournalMood.poor);
    r.journalGateway.nextUpsertError = offline;
    final out = await r.journals.saveMoodForDay(day, JournalMood.good);
    expect(out.errorCode, 'PENDING_SYNC');
    expect(r.journals.confirmedForDay(day), isNull);
    expect(r.journals.displayForDay(day)?.mood, 'good');
    expect(r.journals.pendingCount, 1);
    r.journals.dispose();
    final next = JournalController(
      clock: r.clock, store: r.store, authController: r.auth,
      journalGateway: r.journalGateway, recordsGateway: r.recordsGateway,
      recordsSyncController: r.sync,
    );
    await next.initializeForCurrentSession();
    await next.flushPendingQueue();
    final requests = r.journalGateway.upsertRequests;
    expect(requests, hasLength(2));
    expect(requests.last, requests.first);
    expect(next.pendingCount, 0);
    expect(next.confirmedForDay(day)?.version, 1);
    expect(next.draftForDay('2026-12-23')?.mood, JournalMood.poor);
    await Future<void>.delayed(Duration.zero);
    next.dispose();
  });

  for (final move in [false, true]) {
    test('E04: revoke restores the original journal and drops the edit (move=$move)', () async {
      final r = await _buildRig();
      final original = await r.journals.saveMoodForDay(day, JournalMood.fine);
      const target = '2026-12-23';
      r.journals.stageMood(day, JournalMood.good);
      if (move) {
        r.journalGateway.nextMoveError = offline;
        await r.journals.moveJournal(source: original.savedRecord!, toWakeDay: target);
      } else {
        r.journalGateway.nextUpsertError = offline;
        await r.journals.saveDraftForDay(day);
      }
      expect(r.journals.pendingCount, 1);
      expect(r.journals.displayForDay(move ? target : day)?.mood, 'good');
      expect(r.journals.confirmedForDay(day)?.mood, 'fine');
      expect(r.journals.sevenDayRecordedCount, 1);
      expect((await r.sync.revokeSaveConsentWithFreeze()).ok, isTrue);
      expect(r.journals.pendingCount, 0);
      expect(r.journals.draftForDay(day), isNull);
      expect(r.journals.displayForDay(day)?.mood, 'fine');
      expect(r.journals.displayForDay(target), isNull);
      await r.auth.updateSaveConsent(saveEnabled: true);
      await r.journals.flushPendingQueue();
      expect(r.journalGateway.upsertRequests.length + r.journalGateway.moveRequests.length, 2);
    });
  }

  test('E03: a failed disk write neither uploads nor reports pending', () async {
    final r = await _buildRig(storage: _FullStore());
    final out = await r.journals.saveMoodForDay(day, JournalMood.good);
    expect(out.errorCode, 'LOCAL_STORAGE_ERROR');
    expect(r.journals.pendingCount, 0);
    expect(r.journalGateway.upsertRequests, isEmpty);
  });

  test('E04: confirmed snapshot survives a late response during withdrawal', () async {
    final r = await _buildRig();
    await r.journals.saveMoodForDay(day, JournalMood.fine);
    final gate = r.journalGateway.upsertGate = Completer<void>();
    final saving = r.journals.saveMoodForDay(day, JournalMood.good);
    await Future<void>.delayed(Duration.zero);
    expect(r.journalGateway.upsertRequests, hasLength(2));
    final revoke = r.sync.revokeSaveConsentWithFreeze();
    expect(r.journals.pendingCount, 0);
    expect(r.journals.draftForDay(day), isNull);
    expect((await revoke).ok, isTrue);
    gate.complete();
    expect((await saving).ok, isFalse);
    expect(r.journals.displayForDay(day)?.mood, 'fine');
    expect(r.journals.pendingCount, 0);
  });

  test('E03: stale edits cannot overwrite a re-created day at the same version', () async {
    final r = await _buildRig();
    await r.journals.saveMoodForDay(day, JournalMood.fine);
    r.journalGateway.nextUpsertError = offline;
    await r.journals.saveMoodForDay(day, JournalMood.good);
    r.recordsGateway.seedJournal(r.auth.state.accountId!, JournalSummaryModel(
      journalId: 'replacement', wakeDay: day, mood: 'poor', version: 1,
      updatedAtMs: r.clock.nowUtc().millisecondsSinceEpoch,
    ));
    await r.journals.flushPendingQueue();
    expect(r.journalGateway.upsertRequests, hasLength(2));
    expect(r.journals.pendingCount, 0);
    expect(r.journals.displayForDay(day)?.mood, 'poor');
    expect(r.journals.draftForDay(day)?.mood, JournalMood.good);
    expect(r.journals.conflictForDay(day), isNotNull);
    expect((await r.journals.retryDraftWithLatestServerVersion(day)).ok, isFalse);
    expect(r.journalGateway.upsertRequests, hasLength(2));
    expect(r.journals.draftForDay(day)?.mood, JournalMood.good);
    await r.journals.resolveConflictUseServerLatest(day);
    expect(r.journals.confirmedForDay(day)?.journalId, 'replacement');
  });

  for (final editing in [true, false]) {
    test('E03: retry a move conflict as a move (editing=$editing)', () async {
      final r = await _buildRig();
      const target = '2026-12-23';
      final source = (await r.journals.saveMoodForDay(day, JournalMood.fine)).savedRecord!;
      if (editing) r.journals.stageMood(day, JournalMood.good);
      r.recordsGateway.seedJournal(r.auth.state.accountId!, JournalSummaryModel(
        journalId: source.journalId, wakeDay: day, mood: 'poor', version: 2,
        updatedAtMs: r.clock.nowUtc().millisecondsSinceEpoch,
      ));
      final conflict = await r.journals.moveJournal(source: source, toWakeDay: target);
      expect(conflict.errorCode, 'VERSION_CONFLICT');
      final retry = await r.journals.retryDraftWithLatestServerVersion(day);
      expect(retry.ok, isTrue);
      expect(retry.savedRecord?.wakeDay, target);
      expect(retry.savedRecord?.version, 3);
      expect(retry.savedRecord?.mood, editing ? 'good' : 'poor');
      expect(r.journals.confirmedForDay(day), isNull);
      expect(r.journals.confirmedForDay(target)?.journalId, source.journalId);
      expect(r.journalGateway.upsertRequests, hasLength(1));
      expect(r.journalGateway.moveRequests, hasLength(2));
      expect(r.journalGateway.moveRequests.last['expectedVersion'], 2);
    });
  }

  test('E03: a moved source cannot be recreated at its old day by retry', () async {
    final r = await _buildRig();
    const other = '2026-12-22';
    final source = (await r.journals.saveMoodForDay(day, JournalMood.fine)).savedRecord!;
    r.journals.stageMood(day, JournalMood.good);
    final account = r.auth.state.accountId!;
    r.recordsGateway.removeJournalById(account, source.journalId);
    r.recordsGateway.seedJournal(account, JournalSummaryModel(
      journalId: source.journalId, wakeDay: other, mood: 'poor', version: 2,
      updatedAtMs: r.clock.nowUtc().millisecondsSinceEpoch,
    ));
    final conflict = await r.journals.moveJournal(source: source, toWakeDay: '2026-12-23');
    expect(conflict.errorCode, 'VERSION_CONFLICT');
    expect(r.journals.confirmedForDay(day), isNull);
    expect((await r.journals.retryDraftWithLatestServerVersion(day)).ok, isFalse);
    expect(r.journalGateway.upsertRequests, hasLength(1));
    expect(r.journalGateway.moveRequests, hasLength(1));
    await r.journals.resolveConflictUseServerLatest(day);
    expect(r.journals.confirmedForDay(day), isNull);
    expect(r.journals.confirmedForDay(other)?.journalId, source.journalId);
  });

  test('E03: deleting an obsolete id preserves the replacement draft', () async {
    final r = await _buildRig();
    final source = (await r.journals.saveMoodForDay(day, JournalMood.fine)).savedRecord!;
    r.recordsGateway.seedJournal(r.auth.state.accountId!, JournalSummaryModel(
      journalId: 'replacement', wakeDay: day, mood: 'poor', version: 1,
      updatedAtMs: r.clock.nowUtc().millisecondsSinceEpoch,
    ));
    await r.journals.loadRecentSevenDays();
    r.journals.stageMood(day, JournalMood.good);
    await r.journals.deleteJournal(source);
    expect(r.journals.confirmedForDay(day)?.journalId, 'replacement');
    expect(r.journals.draftForDay(day)?.targetJournalId, 'replacement');
  });

  for (final deleting in [true, false]) {
    test('E03: no edit retry after delete conflict or newer read (deleting=$deleting)', () async {
      final r = await _buildRig();
      final source = (await r.journals.saveMoodForDay(day, JournalMood.fine)).savedRecord!;
      r.journals.stageMood(day, JournalMood.good);
      void remoteEdit(int version) {
        r.recordsGateway.seedJournal(r.auth.state.accountId!, JournalSummaryModel(
          journalId: source.journalId, wakeDay: day, mood: 'poor', version: version,
          updatedAtMs: r.clock.nowUtc().millisecondsSinceEpoch,
        ));
      }

      remoteEdit(2);
      final conflict = deleting
          ? await r.journals.deleteJournal(source)
          : await r.journals.saveDraftForDay(day);
      expect(conflict.errorCode, 'VERSION_CONFLICT');
      expect(r.journals.canRetryConflict(day), !deleting);
      remoteEdit(3);
      await r.journals.loadRecentSevenDays();
      expect((await r.journals.retryDraftWithLatestServerVersion(day)).ok, isFalse);
      expect(r.journalGateway.upsertRequests, hasLength(deleting ? 1 : 2));
      expect(r.journals.draftForDay(day)?.baseVersion, 1);
      await r.journals.resolveConflictUseServerLatest(day);
      expect(r.journals.confirmedForDay(day)?.version, 3);
    });
  }

  test('E03: a day that expires overnight is not replayed', () async {
    final r = await _buildRig();
    r.journalGateway.nextUpsertError = offline;
    await r.journals.saveMoodForDay('2026-12-18', JournalMood.good);
    expect(r.journals.pendingCount, 1);
    r.clock.advance(const Duration(hours: 16));
    await r.journals.flushPendingQueue();
    expect(r.journalGateway.upsertRequests, hasLength(1));
    expect(r.journals.pendingCount, 0);
  });

  test('E03: replay a move with clearTimes intact and without double counting', () async {
    final r = await _buildRig();
    r.journals.stageMood(day, JournalMood.fine);
    final end = r.clock.nowUtc().millisecondsSinceEpoch;
    r.journals.stageTimes(day, bedAtMs: end - 480 * 60000, wakeAtMs: end);
    final original = await r.journals.saveDraftForDay(day);
    r.journals.stageClearTimes(day);
    r.journalGateway.nextMoveError = offline;
    const target = '2026-12-23';
    await r.journals.moveJournal(source: original.savedRecord!, toWakeDay: target);
    expect(r.journals.displayForDay(day), isNull);
    expect(r.journals.displayForDay(target)?.bedDurationMin, isNull);
    expect(r.journals.sevenDayRecordedCount, 1);
    await Future.wait([r.journals.flushPendingQueue(), r.journals.flushPendingQueue()]);
    final calls = r.journalGateway.moveRequests;
    expect(calls, hasLength(2));
    expect(calls.last, calls.first);
    expect(calls.last['clearTimes'], isTrue);
    expect(r.journals.confirmedForDay(day), isNull);
    expect(r.journals.confirmedForDay(target)?.version, 2);
    expect(r.journals.pendingCount, 0);
  });

  test('E06: switch installs a new queue and clears the previous account', () async {
    final r = await _buildRig();
    final owner = r.auth.state.accountId!;
    r.journalGateway.nextUpsertError = offline;
    await r.journals.saveMoodForDay(day, JournalMood.good);
    expect(r.journals.pendingCount, 1);
    await r.auth.registerWithPassword(username: 'another_owner', password: 'Different1!');
    expect(r.auth.state.accountId, isNot(owner));
    expect(r.journals.pendingCount, 0);
    expect(r.store.readString(JournalController.draftsKeyForAccount(owner)), isNull);
    await r.auth.updateSaveConsent(saveEnabled: true);
    final saved = await r.journals.saveMoodForDay(day, JournalMood.poor);
    expect(saved.ok, isTrue);
    expect(r.journals.confirmedForDay(day)?.mood, 'poor');
  });

  for (final alreadyDeleted in [false, true]) {
    test('E05: late history cannot restore a deleted journal (alreadyDeleted=$alreadyDeleted)', () async {
      final r = await _buildRig();
      final created = await r.journals.saveMoodForDay(day, JournalMood.fine);
      await Future<void>.delayed(Duration.zero);
      final gate = r.recordsGateway.nextJournalHistoryGate = Completer<void>();
      final arrivingLate = r.journals.loadRecentSevenDays();
      expect(r.recordsGateway.nextJournalHistoryGate, isNull);
      if (alreadyDeleted) {
        r.recordsGateway.removeJournalById(
          r.auth.state.accountId!, created.savedRecord!.journalId,
        );
      }
      final deleted = await r.journals.deleteJournal(created.savedRecord!);
      gate.complete();
      await arrivingLate;
      expect(deleted.ok, isTrue);
      expect(r.journals.loading, isFalse);
      expect(r.journals.displayForDay(day), isNull);
      expect(r.journals.sevenDayRecordedCount, 0);
    });
  }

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
      await Future<void>.delayed(Duration.zero);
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
