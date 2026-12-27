// Run via test_dual_account_e2e.py --dart local|docker. No widgets, mocks or device.
import 'dart:convert';
import 'dart:io';

import '../../frontend/lib/core/auth/auth_models.dart';
import '../../frontend/lib/core/auth/mochi_auth_gateway.dart';
import '../../frontend/lib/core/journal/mochi_journal_gateway.dart';
import '../../frontend/lib/core/session/session_auth_state.dart';
import '../../frontend/lib/core/sync/mochi_records_gateway.dart';
import '../../frontend/lib/core/sync/records_models.dart';

void check(bool ok, String step) {
  if (!ok) throw StateError(step);
}

Future<void> rejects(String code, Future<Object?> Function() operation) async {
  try {
    await operation();
  } on MochiApiError catch (e) {
    check(e.code == code, 'expected $code, got ${e.code}');
    return;
  }
  throw StateError('expected $code');
}

// Same fixed Beijing date as the Python harness. Never depend on the host zone.
int bjt(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, day, hour - 8, minute).millisecondsSinceEpoch;

Future<void> main(List<String> args) async {
  check(
    args.length == 2 &&
        const ['127.0.0.1', 'host.docker.internal'].contains(args.first),
    'isolated host required',
  );
  final port = int.parse(args.last);
  check(port > 0 && port < 65536, 'invalid test port');
  final config = MochiApiConfig(
    apiBaseUrl: 'http://${args.first}:$port',
    policyVersion: kDefaultPolicyVersion,
  );
  final http = HttpClient()..findProxy = (_) => 'DIRECT';
  final auth = HttpMochiAuthGateway(config: config, httpClient: http);
  final records = HttpMochiRecordsGateway(config: config, httpClient: http);
  final journal = HttpMochiJournalGateway(config: config, httpClient: http);
  final passed = <String>[];
  try {
    Future<AuthSessionResponseModel> register(String name) =>
        auth.registerPassword(
          requestId: 'dart-register-user-$name',
          username: name,
          password: 'LocalGateway#2026',
          acceptedPolicyVersion: config.policyVersion,
        );
    final first = await register('dart_first');
    final second = await register('dart_second');
    final token = first.sessionToken;
    check(
      token.isNotEmpty &&
          first.accountId != second.accountId &&
          !first.consent.saveEnabled &&
          !second.consent.saveEnabled,
      'new accounts',
    );
    final outfit = await records.equipOutfit(
      sessionToken: token,
      requestId: 'dart-wardrobe-00001',
      outfitId: 'aurora_phones',
    );
    check(outfit.equippedOutfit == 'aurora_phones', 'wardrobe without consent');
    Future<ConsentSnapshotModel> consent(bool enabled, int version) =>
        auth.updateConsent(
          sessionToken: token,
          requestId: 'dart-consent-change-$version',
          saveEnabled: enabled,
          expectedConsentVersion: version,
          policyVersion: config.policyVersion,
        );
    final grant = await consent(true, first.consent.consentVersion);
    check(
      grant.saveEnabled && grant.consentVersion > first.consent.consentVersion,
      'enable',
    );
    passed.add('DART-account');

    Future<ActivityConfirmResponseModel> stretch(
      String id,
      int day,
      int hour,
      int seconds,
    ) => records.createWorkout(
      sessionToken: token,
      requestId: 'dart-request-workout-$id',
      workoutId: id,
      type: 'stretch',
      startAtMs: bjt(day, hour),
      endedAtMs: bjt(day, hour) + seconds * 1000,
      totalSec: 600,
      seconds: seconds,
      endReason: WorkoutEndReason.earlyStop.wireValue,
      consentVersion: grant.consentVersion,
      sourceEntry: WorkoutSourceEntry.normal.wireValue,
    );
    await rejects('QUALIFICATION_NOT_MET', () => stretch('short', 23, 17, 299));
    final night = await stretch('night', 23, 18, 300);
    check(
      night.newlyGrantedTrophy &&
          night.recordId == 'night' &&
          night.activityDay == '2026-12-23',
      'threshold and trophy',
    );
    await stretch('night', 23, 18, 300);
    final dawn = await stretch('dawn', 24, 4, 301);
    check(!dawn.newlyGrantedTrophy, 'no second trophy');
    final sleep = await records.createSleepSession(
      sessionToken: token,
      requestId: 'dart-sleep-session-01',
      sessionId: 'night-rain',
      trackId: 'rain_purr_v1',
      startAtMs: bjt(23, 23, 55),
      endedAtMs: bjt(24, 0, 10),
      totalSec: 900,
      seconds: 900,
      interrupted: false,
      endReason: 'timer_ended',
      consentVersion: grant.consentVersion,
    );
    check(
      sleep.seconds == 900 && sleep.activityDay == night.activityDay,
      'cross-midnight audio',
    );
    const today = '2026-12-24';
    Future<HomeSummaryModel> home(String owner) =>
        records.getHomeSummary(sessionToken: owner, day: today);
    final summary = await home(token);
    check(
      summary.nightStretchSeconds == 300 &&
          summary.nightSleepSeconds == 900 &&
          summary.todayWorkoutSeconds == 301,
      'half-open night window',
    );
    final week = await records.getWeeklyWorkouts(
      sessionToken: token,
      weekStart: '2026-12-21',
    );
    check(
      week.totalSeconds == 601 && week.checkedDays == 2,
      'weekly deduplication',
    );
    Future<RecordHistoryPageModel> history([String? cursor]) =>
        records.listRecordHistory(
          sessionToken: token,
          category: RecordHistoryCategory.workouts,
          limit: 1,
          cursor: cursor,
        );
    final page = await history();
    check(
      page.hasMore &&
          page.nextCursor != null &&
          page.items.single['workoutId'] == 'dawn',
      'first page',
    );
    final next = await history(page.nextCursor);
    check(
      !next.hasMore && next.items.single['workoutId'] == 'night',
      'second page',
    );
    final isolated = await home(second.sessionToken);
    check(
      isolated.day == today &&
          isolated.nightStretchSeconds == 0 &&
          isolated.nightSleepSeconds == 0 &&
          isolated.todayWorkoutCount == 0,
      'account isolation',
    );
    passed.add('DART-activity');

    Future<JournalSummaryModel> write(String id) => journal.upsertJournal(
      sessionToken: token,
      requestId: 'dart-write-journal-$id',
      wakeDay: today,
      mood: 'good',
      bedAtMs: bjt(23, 23),
      wakeAtMs: bjt(24, 7),
      expectedVersion: 0,
      consentVersion: grant.consentVersion,
    );
    final entry = await write('new');
    check(
      entry.bedDurationMin == 480 &&
          (await home(token)).todayJournal?.journalId == entry.journalId,
      'today journal',
    );
    await rejects('VERSION_CONFLICT', () => write('conflict'));
    final moved = await journal.moveJournal(
      sessionToken: token,
      requestId: 'dart-move-journal-01',
      journalId: entry.journalId,
      fromWakeDay: today,
      toWakeDay: '2026-12-22',
      expectedVersion: entry.version,
      clearTimes: true,
      consentVersion: grant.consentVersion,
    );
    check(
      moved.version > entry.version &&
          moved.bedDurationMin == null &&
          moved.wakeDay == '2026-12-22' &&
          (await home(token)).todayJournal == null,
      'move and clear',
    );
    passed.add('DART-journal');

    final denied = await consent(false, grant.consentVersion);
    check(!denied.saveEnabled, 'revoke');
    await rejects('CONSENT_DISABLED', () => stretch('revoked', 24, 8, 300));
    final removed = await journal.deleteJournal(
      sessionToken: token,
      requestId: 'dart-remove-journal-01',
      journalId: moved.journalId,
      expectedVersion: moved.version,
    );
    check(
      removed.deleted && removed.recordId == moved.journalId,
      'delete after consent withdrawal',
    );
    final deleted = await records.deleteSleepSession(
      sessionToken: token,
      requestId: 'dart-remove-session-01',
      sessionId: sleep.recordId,
    );
    check(
      deleted.deleted && (await home(token)).nightSleepSeconds == 0,
      'deleted session excluded',
    );
    await auth.logout(sessionToken: token, requestId: 'dart-logout-first-01');
    await rejects('SESSION_INVALID', () => auth.getMe(sessionToken: token));
    check(
      (await auth.getMe(sessionToken: second.sessionToken)).accountId ==
          second.accountId,
      'other session retained',
    );
    passed.add('DART-revocation');
    // Contract 19: both the initiating and the other active session expire.
    // Keep save consent ON to ensure a stale write fails on session validity.
    Future<AuthSessionResponseModel> login(String password) =>
        auth.loginPassword(username: 'dart_second', password: password);
    const oldPassword = 'LocalGateway#2026';
    const newPassword = 'LocalReplaced#2026';
    final other = await login(oldPassword);
    check(
      other.accountId == second.accountId &&
          other.sessionToken != second.sessionToken,
      'two active sessions',
    );
    final enabled = await auth.updateConsent(
      sessionToken: other.sessionToken,
      requestId: 'dart-enable-second-01',
      saveEnabled: true,
      expectedConsentVersion: second.consent.consentVersion,
      policyVersion: config.policyVersion,
    );
    check(
      (await auth.getMe(sessionToken: second.sessionToken)).consent.saveEnabled,
      'original session still active',
    );
    check(
      await auth.changePassword(
        sessionToken: other.sessionToken,
        requestId: 'dart-change-password-01',
        currentPassword: oldPassword,
        newPassword: newPassword,
      ),
      'password change',
    );
    await rejects('SESSION_INVALID', () => home(other.sessionToken));
    await rejects(
      'SESSION_INVALID',
      () => auth.updateConsent(
        sessionToken: second.sessionToken,
        requestId: 'dart-stale-consent-01',
        saveEnabled: false,
        expectedConsentVersion: enabled.consentVersion,
        policyVersion: config.policyVersion,
      ),
    );
    await rejects('AUTH_INVALID_CREDENTIALS', () => login(oldPassword));
    final replacement = await login(newPassword);
    check(
      replacement.accountId == second.accountId &&
          replacement.consent.saveEnabled &&
          replacement.consent.consentVersion == enabled.consentVersion,
      'consent unchanged after rejected stale write',
    );
    passed.add('DART-password-revocation');
    stdout.writeln(jsonEncode(passed));
  } finally {
    http.close(force: true);
  }
}
