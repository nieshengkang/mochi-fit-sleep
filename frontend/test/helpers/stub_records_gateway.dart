import 'dart:async';

import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/session/session_auth_state.dart';
import 'package:mochi_fit_sleep/core/sync/mochi_records_gateway.dart';
import 'package:mochi_fit_sleep/core/sync/records_models.dart';
import 'package:mochi_fit_sleep/core/time/beijing_clock.dart';

class _StoredWorkout {
  _StoredWorkout({
    required this.accountId,
    required this.workoutId,
    required this.type,
    required this.activityDay,
    required this.startAtMs,
    required this.endedAtMs,
    required this.totalSec,
    required this.seconds,
    required this.endReason,
    required this.sourceEntry,
    required this.confirmedAtMs,
  });

  final String accountId;
  final String workoutId;
  final String type;
  final String activityDay;
  final int startAtMs;
  final int endedAtMs;
  final int totalSec;
  final int seconds;
  final String endReason;
  final String sourceEntry;
  final int confirmedAtMs;
  int? deletedAtMs;
}

class _StoredSleep {
  _StoredSleep({
    required this.accountId,
    required this.sessionId,
    required this.trackId,
    required this.activityDay,
    required this.startAtMs,
    required this.endedAtMs,
    required this.totalSec,
    required this.seconds,
    required this.interrupted,
    required this.endReason,
    required this.confirmedAtMs,
  });

  final String accountId;
  final String sessionId;
  final String trackId;
  final String activityDay;
  final int startAtMs;
  final int endedAtMs;
  final int totalSec;
  final int seconds;
  final bool interrupted;
  final String endReason;
  final int confirmedAtMs;
  int? deletedAtMs;
}

/// Deterministic in-memory gateway mirroring APP-11 / OpenAPI 3.1.0 contracts.
class StubMochiRecordsGateway implements MochiRecordsGateway {
  StubMochiRecordsGateway({
    this.nowMsProvider,
    this.accountIdResolver,
    this.saveEnabledResolver,
    this.consentVersionResolver,
  });

  int Function()? nowMsProvider;
  String? Function(String sessionToken)? accountIdResolver;
  bool Function(String accountId)? saveEnabledResolver;
  int Function(String accountId)? consentVersionResolver;

  MochiApiError? nextCreateWorkoutError;
  MochiApiError? nextCreateSleepError;
  MochiApiError? nextDeleteWorkoutError;
  MochiApiError? nextEquipError;
  Completer<void>? createWorkoutGate;
  Completer<void>? getHomeSummaryGate;
  Completer<void>? nextJournalHistoryGate;

  final List<Map<String, Object?>> workoutRequests = <Map<String, Object?>>[];
  final List<Map<String, Object?>> sleepRequests = <Map<String, Object?>>[];
  final List<String> equipRequests = <String>[];
  final List<String> deleteWorkoutRequests = <String>[];

  final Map<String, _StoredWorkout> _workouts = <String, _StoredWorkout>{};
  final Map<String, _StoredSleep> _sessions = <String, _StoredSleep>{};
  final Map<String, String> _equippedByAccount = <String, String>{};
  final Map<String, TrophyRewardModel> _trophyByAccount =
      <String, TrophyRewardModel>{};
  final Map<String, Set<String>> _a03UsedWorkoutIdsByToken =
      <String, Set<String>>{};
  final Map<String, List<JournalSummaryModel>> _journalsByAccount =
      <String, List<JournalSummaryModel>>{};

  /// Override used to test D5 `50+` pagination without seeding 51 items manually.
  bool? forceWorkoutsHasMore;

  int _nowMs() =>
      nowMsProvider?.call() ??
      DateTime.utc(2026, 12, 24, 10, 0).millisecondsSinceEpoch;

  @override
  MochiApiConfig get config => const MochiApiConfig(
        apiBaseUrl: 'http://127.0.0.1:8000',
        policyVersion: kDefaultPolicyVersion,
      );

  String _requireAccount(String token) {
    if (token.isEmpty) {
      throw const MochiApiError(
        statusCode: 401,
        code: 'SESSION_INVALID',
        message: 'Invalid token.',
      );
    }
    if (accountIdResolver != null) {
      final resolved = accountIdResolver!(token);
      if (resolved == null) {
        throw const MochiApiError(
          statusCode: 401,
          code: 'SESSION_INVALID',
          message: 'Invalid token.',
        );
      }
      return resolved;
    }
    return 'acc_default';
  }

  void seedJournal(String accountId, JournalSummaryModel journal) {
    final list =
        _journalsByAccount.putIfAbsent(accountId, () => <JournalSummaryModel>[]);
    list.removeWhere((e) => e.wakeDay == journal.wakeDay);
    list.add(journal);
  }

  List<JournalSummaryModel> activeJournalsForAccount(String accountId) =>
      List<JournalSummaryModel>.unmodifiable(
        _journalsByAccount[accountId] ?? const <JournalSummaryModel>[],
      );

  JournalSummaryModel? findJournalByDay(String accountId, String wakeDay) {
    for (final j in _journalsByAccount[accountId] ?? const <JournalSummaryModel>[]) {
      if (j.wakeDay == wakeDay) return j;
    }
    return null;
  }

  JournalSummaryModel? findJournalById(String accountId, String journalId) {
    for (final j in _journalsByAccount[accountId] ?? const <JournalSummaryModel>[]) {
      if (j.journalId == journalId) return j;
    }
    return null;
  }

  void removeJournalById(String accountId, String journalId) {
    _journalsByAccount[accountId]?.removeWhere((e) => e.journalId == journalId);
  }

  void seedConfirmedWorkout({
    required String accountId,
    required String workoutId,
    required String type,
    required int startAtMs,
    required int totalSec,
    required int seconds,
    String endReason = 'early_stop',
  }) {
    final day = BeijingDateTime.fromUtc(
      DateTime.fromMillisecondsSinceEpoch(startAtMs, isUtc: true),
    ).dayKey;
    _workouts['$accountId::$workoutId'] = _StoredWorkout(
      accountId: accountId,
      workoutId: workoutId,
      type: type,
      activityDay: day,
      startAtMs: startAtMs,
      endedAtMs: startAtMs + seconds * 1000,
      totalSec: totalSec,
      seconds: seconds,
      endReason: endReason,
      sourceEntry: 'normal',
      confirmedAtMs: _nowMs(),
    );
  }

  int activeWorkoutCount(String accountId) => _workouts.values
      .where((w) => w.accountId == accountId && w.deletedAtMs == null)
      .length;

  int activeSleepCount(String accountId) => _sessions.values
      .where((s) => s.accountId == accountId && s.deletedAtMs == null)
      .length;

  bool hasTrophy(String accountId) =>
      _trophyByAccount[accountId]?.unlocked ?? false;

  WardrobeSummaryModel wardrobeForAccount(String accountId) {
    final trophy = _trophyByAccount[accountId] ??
        const TrophyRewardModel(unlocked: false);
    final unlocked = trophy.unlocked
        ? <String>[...kDefaultUnlockedOutfits, 'star_trophy']
        : kDefaultUnlockedOutfits;
    return WardrobeSummaryModel(
      equippedOutfit: _equippedByAccount[accountId] ?? 'moon_collar',
      unlockedOutfits: unlocked,
      trophy: trophy,
    );
  }

  bool _grantTrophyIfNeeded(String accountId, String sourceKind, String id) {
    final existing = _trophyByAccount[accountId];
    if (existing != null && existing.unlocked) {
      return false;
    }
    _trophyByAccount[accountId] = TrophyRewardModel(
      unlocked: true,
      rewardCode: 'star_trophy',
      grantedAtMs: _nowMs(),
      sourceKind: sourceKind,
      sourceRecordId: id,
    );
    return true;
  }

  @override
  Future<ActivityConfirmResponseModel> createWorkout({
    required String sessionToken,
    required String requestId,
    required String workoutId,
    required String type,
    required int startAtMs,
    required int endedAtMs,
    required int totalSec,
    required int seconds,
    required String endReason,
    required int consentVersion,
    required String sourceEntry,
  }) async {
    workoutRequests.add(<String, Object?>{
      'sessionToken': sessionToken,
      'requestId': requestId,
      'workoutId': workoutId,
      'type': type,
      'startAtMs': startAtMs,
      'endedAtMs': endedAtMs,
      'totalSec': totalSec,
      'seconds': seconds,
      'endReason': endReason,
      'consentVersion': consentVersion,
      'sourceEntry': sourceEntry,
    });
    if (createWorkoutGate != null) {
      await createWorkoutGate!.future;
    }
    if (nextCreateWorkoutError != null) {
      final err = nextCreateWorkoutError!;
      nextCreateWorkoutError = null;
      throw err;
    }
    final accountId = _requireAccount(sessionToken);
    final key = '$accountId::$workoutId';
    final existing = _workouts[key];
    if (existing != null && existing.deletedAtMs != null) {
      throw const MochiApiError(
        statusCode: 409,
        code: 'RECORD_ALREADY_DELETED',
        message: 'Workout already deleted.',
      );
    }
    if (saveEnabledResolver != null && !saveEnabledResolver!(accountId)) {
      throw const MochiApiError(
        statusCode: 403,
        code: 'CONSENT_DISABLED',
        message: 'Save consent disabled.',
      );
    }
    if (consentVersionResolver != null &&
        consentVersionResolver!(accountId) != consentVersion) {
      throw const MochiApiError(
        statusCode: 403,
        code: 'CONSENT_DISABLED',
        message: 'Stale consent version.',
      );
    }
    if (sourceEntry == 'a03_result_exception') {
      final used =
          _a03UsedWorkoutIdsByToken.putIfAbsent(sessionToken, () => <String>{});
      if (used.isNotEmpty && !used.contains(workoutId)) {
        throw const MochiApiError(
          statusCode: 403,
          code: 'CONSENT_DISABLED',
          message: 'A03 limit exceeded.',
          details: <String, Object?>{'reason': 'a03_limit_exceeded'},
        );
      }
      used.add(workoutId);
    }
    if (existing != null) {
      return ActivityConfirmResponseModel(
        recordId: existing.workoutId,
        activityDay: existing.activityDay,
        seconds: existing.seconds,
        confirmedAtMs: existing.confirmedAtMs,
        newlyGrantedTrophy: false,
      );
    }
    final day = BeijingDateTime.fromUtc(
      DateTime.fromMillisecondsSinceEpoch(startAtMs, isUtc: true),
    ).dayKey;
    final now = _nowMs();
    _workouts[key] = _StoredWorkout(
      accountId: accountId,
      workoutId: workoutId,
      type: type,
      activityDay: day,
      startAtMs: startAtMs,
      endedAtMs: endedAtMs,
      totalSec: totalSec,
      seconds: seconds,
      endReason: endReason,
      sourceEntry: sourceEntry,
      confirmedAtMs: now,
    );
    final granted = _grantTrophyIfNeeded(accountId, 'workout', workoutId);
    return ActivityConfirmResponseModel(
      recordId: workoutId,
      activityDay: day,
      seconds: seconds,
      confirmedAtMs: now,
      newlyGrantedTrophy: granted,
    );
  }

  @override
  Future<DeleteRecordResponseModel> deleteWorkout({
    required String sessionToken,
    required String workoutId,
    required String requestId,
  }) async {
    deleteWorkoutRequests.add(workoutId);
    if (nextDeleteWorkoutError != null) {
      final err = nextDeleteWorkoutError!;
      nextDeleteWorkoutError = null;
      throw err;
    }
    final accountId = _requireAccount(sessionToken);
    final existing = _workouts['$accountId::$workoutId'];
    if (existing == null) {
      throw const MochiApiError(
        statusCode: 404,
        code: 'RECORD_NOT_FOUND',
        message: 'Workout not found.',
      );
    }
    final now = _nowMs();
    existing.deletedAtMs ??= now;
    return DeleteRecordResponseModel(
      recordId: workoutId,
      deleted: true,
      deletedAtMs: existing.deletedAtMs!,
    );
  }

  @override
  Future<ActivityConfirmResponseModel> createSleepSession({
    required String sessionToken,
    required String requestId,
    required String sessionId,
    required String trackId,
    required int startAtMs,
    required int endedAtMs,
    required int totalSec,
    required int seconds,
    required bool interrupted,
    required String endReason,
    required int consentVersion,
  }) async {
    sleepRequests.add(<String, Object?>{
      'requestId': requestId,
      'sessionId': sessionId,
      'trackId': trackId,
      'seconds': seconds,
      'endReason': endReason,
    });
    if (nextCreateSleepError != null) {
      final err = nextCreateSleepError!;
      nextCreateSleepError = null;
      throw err;
    }
    final accountId = _requireAccount(sessionToken);
    final key = '$accountId::$sessionId';
    final existing = _sessions[key];
    if (existing != null && existing.deletedAtMs != null) {
      throw const MochiApiError(
        statusCode: 409,
        code: 'RECORD_ALREADY_DELETED',
        message: 'Session already deleted.',
      );
    }
    if (saveEnabledResolver != null && !saveEnabledResolver!(accountId)) {
      throw const MochiApiError(
        statusCode: 403,
        code: 'CONSENT_DISABLED',
        message: 'Save consent disabled.',
      );
    }
    if (existing != null) {
      return ActivityConfirmResponseModel(
        recordId: existing.sessionId,
        activityDay: existing.activityDay,
        seconds: existing.seconds,
        confirmedAtMs: existing.confirmedAtMs,
        newlyGrantedTrophy: false,
      );
    }
    final day = BeijingDateTime.fromUtc(
      DateTime.fromMillisecondsSinceEpoch(startAtMs, isUtc: true),
    ).dayKey;
    final now = _nowMs();
    _sessions[key] = _StoredSleep(
      accountId: accountId,
      sessionId: sessionId,
      trackId: trackId,
      activityDay: day,
      startAtMs: startAtMs,
      endedAtMs: endedAtMs,
      totalSec: totalSec,
      seconds: seconds,
      interrupted: interrupted,
      endReason: endReason,
      confirmedAtMs: now,
    );
    final granted = _grantTrophyIfNeeded(accountId, 'sleep_session', sessionId);
    return ActivityConfirmResponseModel(
      recordId: sessionId,
      activityDay: day,
      seconds: seconds,
      confirmedAtMs: now,
      newlyGrantedTrophy: granted,
    );
  }

  @override
  Future<DeleteRecordResponseModel> deleteSleepSession({
    required String sessionToken,
    required String sessionId,
    required String requestId,
  }) async {
    final accountId = _requireAccount(sessionToken);
    final existing = _sessions['$accountId::$sessionId'];
    if (existing == null) {
      throw const MochiApiError(
        statusCode: 404,
        code: 'RECORD_NOT_FOUND',
        message: 'Sleep session not found.',
      );
    }
    final now = _nowMs();
    existing.deletedAtMs ??= now;
    return DeleteRecordResponseModel(
      recordId: sessionId,
      deleted: true,
      deletedAtMs: existing.deletedAtMs!,
    );
  }

  @override
  Future<HomeSummaryModel> getHomeSummary({
    required String sessionToken,
    required String day,
  }) async {
    if (getHomeSummaryGate != null) {
      await getHomeSummaryGate!.future;
    }
    final accountId = _requireAccount(sessionToken);
    final targetDate = BeijingDateTime.parseDayKey(day);
    final prevDay = DateTime.utc(targetDate.year, targetDate.month, targetDate.day - 1);
    final nightStartMs =
        BeijingDateTime.fromDate(prevDay.year, prevDay.month, prevDay.day, 18)
            .toUtc()
            .millisecondsSinceEpoch;
    final nightEndMs =
        BeijingDateTime.fromDate(targetDate.year, targetDate.month, targetDate.day, 4)
            .toUtc()
            .millisecondsSinceEpoch;

    var nightStretch = 0;
    var todayCount = 0;
    var todaySeconds = 0;
    for (final w in _workouts.values) {
      if (w.accountId != accountId || w.deletedAtMs != null) continue;
      if (w.activityDay == day) {
        todayCount += 1;
        todaySeconds += w.seconds;
      }
      if (w.type == 'stretch' &&
          w.startAtMs >= nightStartMs &&
          w.startAtMs < nightEndMs) {
        nightStretch += w.seconds;
      }
    }
    var nightSleep = 0;
    for (final s in _sessions.values) {
      if (s.accountId != accountId || s.deletedAtMs != null) continue;
      if (s.startAtMs >= nightStartMs && s.startAtMs < nightEndMs) {
        nightSleep += s.seconds;
      }
    }
    JournalSummaryModel? todayJournal;
    for (final j in _journalsByAccount[accountId] ?? const <JournalSummaryModel>[]) {
      if (j.wakeDay == day) {
        todayJournal = j;
        break;
      }
    }
    return HomeSummaryModel(
      day: day,
      nightStretchSeconds: nightStretch,
      nightSleepSeconds: nightSleep,
      todayWorkoutCount: todayCount,
      todayWorkoutSeconds: todaySeconds,
      todayJournal: todayJournal,
    );
  }

  @override
  Future<WeeklyWorkoutsModel> getWeeklyWorkouts({
    required String sessionToken,
    required String weekStart,
  }) async {
    final accountId = _requireAccount(sessionToken);
    final weekKeys = BeijingDateTime.weekDayKeys(weekStart);
    final buckets = <WeeklyDayBucketModel>[];
    var totalSeconds = 0;
    var checkedDays = 0;
    for (final key in weekKeys) {
      final items = _workouts.values
          .where((w) =>
              w.accountId == accountId &&
              w.deletedAtMs == null &&
              w.activityDay == key)
          .map(
            (w) => WeeklyWorkoutItemModel(
              workoutId: w.workoutId,
              type: w.type,
              startAtMs: w.startAtMs,
              totalSec: w.totalSec,
              seconds: w.seconds,
              endReason: w.endReason,
            ),
          )
          .toList(growable: false);
      final daySec = items.fold<int>(0, (prev, e) => prev + e.seconds);
      totalSeconds += daySec;
      if (items.isNotEmpty) checkedDays += 1;
      buckets.add(WeeklyDayBucketModel(day: key, totalSeconds: daySec, items: items));
    }
    return WeeklyWorkoutsModel(
      weekStart: weekStart,
      totalSeconds: totalSeconds,
      checkedDays: checkedDays,
      days: buckets,
    );
  }

  @override
  Future<RecordHistoryPageModel> listRecordHistory({
    required String sessionToken,
    required RecordHistoryCategory category,
    String? cursor,
    int limit = 20,
  }) async {
    final accountId = _requireAccount(sessionToken);
    final offset = int.tryParse(cursor ?? '0') ?? 0;

    switch (category) {
      case RecordHistoryCategory.workouts:
        final rows = _workouts.values
            .where((w) => w.accountId == accountId && w.deletedAtMs == null)
            .toList()
          ..sort((a, b) => b.startAtMs.compareTo(a.startAtMs));
        final slice = rows.skip(offset).take(limit).toList(growable: false);
        final hasMore = forceWorkoutsHasMore ?? (offset + slice.length < rows.length);
        return RecordHistoryPageModel(
          category: category,
          hasMore: hasMore,
          nextCursor: hasMore ? '${offset + slice.length}' : null,
          items: slice
              .map(
                (w) => <String, dynamic>{
                  'workoutId': w.workoutId,
                  'recordId': w.workoutId,
                  'type': w.type,
                  'activityDay': w.activityDay,
                  'startAtMs': w.startAtMs,
                  'endedAtMs': w.endedAtMs,
                  'totalSec': w.totalSec,
                  'seconds': w.seconds,
                  'endReason': w.endReason,
                  'sourceEntry': w.sourceEntry,
                  'confirmedAtMs': w.confirmedAtMs,
                },
              )
              .toList(growable: false),
        );
      case RecordHistoryCategory.sessions:
        final rows = _sessions.values
            .where((s) => s.accountId == accountId && s.deletedAtMs == null)
            .toList()
          ..sort((a, b) => b.startAtMs.compareTo(a.startAtMs));
        final slice = rows.skip(offset).take(limit).toList(growable: false);
        final hasMore = offset + slice.length < rows.length;
        return RecordHistoryPageModel(
          category: category,
          hasMore: hasMore,
          nextCursor: hasMore ? '${offset + slice.length}' : null,
          items: slice
              .map(
                (s) => <String, dynamic>{
                  'sessionId': s.sessionId,
                  'recordId': s.sessionId,
                  'trackId': s.trackId,
                  'activityDay': s.activityDay,
                  'startAtMs': s.startAtMs,
                  'endedAtMs': s.endedAtMs,
                  'totalSec': s.totalSec,
                  'seconds': s.seconds,
                  'interrupted': s.interrupted,
                  'endReason': s.endReason,
                  'confirmedAtMs': s.confirmedAtMs,
                },
              )
              .toList(growable: false),
        );
      case RecordHistoryCategory.journals:
        final rows = List<JournalSummaryModel>.from(
          _journalsByAccount[accountId] ?? const <JournalSummaryModel>[],
        )..sort((a, b) => b.wakeDay.compareTo(a.wakeDay));
        final slice = rows.skip(offset).take(limit).toList(growable: false);
        final hasMore = offset + slice.length < rows.length;
        final gate = nextJournalHistoryGate;
        nextJournalHistoryGate = null;
        if (gate != null) await gate.future;
        return RecordHistoryPageModel(
          category: category,
          hasMore: hasMore,
          nextCursor: hasMore ? '${offset + slice.length}' : null,
          items: slice
              .map(
                (j) => <String, dynamic>{
                  ...j.toJson(),
                  'recordId': j.journalId,
                },
              )
              .toList(growable: false),
        );
    }
  }

  @override
  Future<WardrobeSummaryModel> equipOutfit({
    required String sessionToken,
    required String requestId,
    required String outfitId,
  }) async {
    equipRequests.add(outfitId);
    if (nextEquipError != null) {
      final err = nextEquipError!;
      nextEquipError = null;
      throw err;
    }
    final accountId = _requireAccount(sessionToken);
    if (outfitId == 'star_trophy' && !hasTrophy(accountId)) {
      throw const MochiApiError(
        statusCode: 403,
        code: 'ITEM_NOT_OWNED',
        message: 'Trophy not unlocked.',
      );
    }
    _equippedByAccount[accountId] = outfitId;
    return wardrobeForAccount(accountId);
  }

  @override
  void close() {}
}
