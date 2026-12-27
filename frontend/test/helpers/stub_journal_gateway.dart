import 'dart:async';

import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/journal/journal_models.dart';
import 'package:mochi_fit_sleep/core/journal/mochi_journal_gateway.dart';
import 'package:mochi_fit_sleep/core/session/session_auth_state.dart';
import 'package:mochi_fit_sleep/core/sync/records_models.dart';

import 'stub_records_gateway.dart';

/// Deterministic in-memory gateway mirroring APP-13 backend rules exactly:
/// - `clearTimes` semantics (omit = preserve existing times; true = clear both)
/// - Beijing `[today - 6d, today]` window on upsert & move
/// - 5-min future clock skew limit on `wakeAtMs`
/// - `VERSION_CONFLICT` with `details.current`
/// - `TARGET_DAY_OCCUPIED` with `details.target`
/// - Retained time day mismatch `400` on move
/// - Delete works even when `saveEnabled == false` and beyond 7 days
/// - Never grants `star_trophy`
class StubMochiJournalGateway implements MochiJournalGateway {
  StubMochiJournalGateway({
    required this.recordsGateway,
    this.nowMsProvider,
    this.accountIdResolver,
    this.saveEnabledResolver,
    this.consentVersionResolver,
  });

  final StubMochiRecordsGateway recordsGateway;
  int Function()? nowMsProvider;
  String? Function(String sessionToken)? accountIdResolver;
  bool Function(String accountId)? saveEnabledResolver;
  int Function(String accountId)? consentVersionResolver;

  Completer<void>? upsertGate;
  MochiApiError? nextUpsertError;
  MochiApiError? nextMoveError;
  MochiApiError? nextDeleteError;

  final List<Map<String, Object?>> upsertRequests = <Map<String, Object?>>[];
  final List<Map<String, Object?>> moveRequests = <Map<String, Object?>>[];
  final List<Map<String, Object?>> deleteRequests = <Map<String, Object?>>[];
  int _seq = 0;

  final Map<String, JournalSummaryModel> _deletedById =
      <String, JournalSummaryModel>{};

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

  void _requireConsent(String accountId, int submittedVersion) {
    if (saveEnabledResolver != null && !saveEnabledResolver!(accountId)) {
      throw const MochiApiError(
        statusCode: 403,
        code: 'CONSENT_DISABLED',
        message: 'Record saving is disabled for this account.',
      );
    }
    if (consentVersionResolver != null &&
        consentVersionResolver!(accountId) != submittedVersion) {
      throw MochiApiError(
        statusCode: 403,
        code: 'CONSENT_DISABLED',
        message: 'Submitted consentVersion is stale.',
        details: <String, Object?>{
          'currentConsentVersion': consentVersionResolver!(accountId),
        },
      );
    }
  }

  (int?, int?) _resolveTimes({
    required String targetWakeDay,
    required int? bedAtMs,
    required int? wakeAtMs,
    required bool clearTimes,
    required int? existingBedAtMs,
    required int? existingWakeAtMs,
    required int nowMs,
  }) {
    if (clearTimes) {
      if (bedAtMs != null || wakeAtMs != null) {
        throw const MochiApiError(
          statusCode: 400,
          code: 'VALIDATION_ERROR',
          message: 'bedAtMs and wakeAtMs must be omitted when clearTimes is true.',
        );
      }
      return (null, null);
    }

    int? finalBed;
    int? finalWake;
    if (bedAtMs == null && wakeAtMs == null) {
      finalBed = existingBedAtMs;
      finalWake = existingWakeAtMs;
    } else if (bedAtMs == null || wakeAtMs == null) {
      throw const MochiApiError(
        statusCode: 400,
        code: 'VALIDATION_ERROR',
        message: 'bedAtMs and wakeAtMs must be provided together as a pair.',
      );
    } else {
      finalBed = bedAtMs;
      finalWake = wakeAtMs;
    }

    if (finalBed != null && finalWake != null) {
      if (finalWake <= finalBed) {
        throw const MochiApiError(
          statusCode: 400,
          code: 'VALIDATION_ERROR',
          message: 'wakeAtMs must be strictly later than bedAtMs.',
        );
      }
      if (finalWake > nowMs + kJournalMaxFutureClockSkewMs) {
        throw const MochiApiError(
          statusCode: 400,
          code: 'VALIDATION_ERROR',
          message: 'wakeAtMs exceeds allowed future clock skew.',
        );
      }
      if (journalBeijingDayFromMs(finalWake) != targetWakeDay) {
        throw const MochiApiError(
          statusCode: 400,
          code: 'VALIDATION_ERROR',
          message: 'wakeAtMs date in Asia/Shanghai must match wakeDay.',
        );
      }
    }
    return (finalBed, finalWake);
  }

  @override
  Future<JournalSummaryModel> upsertJournal({
    required String sessionToken,
    required String requestId,
    required String wakeDay,
    required String mood,
    int? bedAtMs,
    int? wakeAtMs,
    bool clearTimes = false,
    required int expectedVersion,
    required int consentVersion,
  }) async {
    upsertRequests.add(<String, Object?>{
      'requestId': requestId,
      'wakeDay': wakeDay,
      'mood': mood,
      'bedAtMs': bedAtMs,
      'wakeAtMs': wakeAtMs,
      'clearTimes': clearTimes,
      'expectedVersion': expectedVersion,
      'consentVersion': consentVersion,
    });
    if (upsertGate != null) await upsertGate!.future;
    if (nextUpsertError != null) {
      final err = nextUpsertError!;
      nextUpsertError = null;
      throw err;
    }
    final accountId = _requireAccount(sessionToken);
    final nowMs = _nowMs();
    final todayKey = journalBeijingDayFromMs(nowMs);
    if (!isJournalDayWithinRecent7Days(wakeDay, todayKey)) {
      throw const MochiApiError(
        statusCode: 400,
        code: 'VALIDATION_ERROR',
        message: 'wakeDay must be within the recent 7 Beijing calendar days.',
      );
    }
    _requireConsent(accountId, consentVersion);

    final existing = recordsGateway.findJournalByDay(accountId, wakeDay);
    if (existing == null) {
      if (expectedVersion != 0) {
        throw const MochiApiError(
          statusCode: 409,
          code: 'VERSION_CONFLICT',
          message: 'No active journal exists for this wakeDay.',
          details: <String, Object?>{'current': null},
        );
      }
      final (finalBed, finalWake) = _resolveTimes(
        targetWakeDay: wakeDay,
        bedAtMs: bedAtMs,
        wakeAtMs: wakeAtMs,
        clearTimes: clearTimes,
        existingBedAtMs: null,
        existingWakeAtMs: null,
        nowMs: nowMs,
      );
      _seq += 1;
      final created = JournalSummaryModel(
        journalId: 'jrn_$_seq',
        wakeDay: wakeDay,
        mood: mood,
        bedAtMs: finalBed,
        wakeAtMs: finalWake,
        bedDurationMin: journalBedDurationMinutes(finalBed, finalWake),
        version: 1,
        updatedAtMs: nowMs,
      );
      recordsGateway.seedJournal(accountId, created);
      return created;
    }

    if (expectedVersion == 0 || existing.version != expectedVersion) {
      throw MochiApiError(
        statusCode: 409,
        code: 'VERSION_CONFLICT',
        message: 'Journal version is stale.',
        details: <String, Object?>{'current': existing.toJson()},
      );
    }

    final (finalBed, finalWake) = _resolveTimes(
      targetWakeDay: wakeDay,
      bedAtMs: bedAtMs,
      wakeAtMs: wakeAtMs,
      clearTimes: clearTimes,
      existingBedAtMs: existing.bedAtMs,
      existingWakeAtMs: existing.wakeAtMs,
      nowMs: nowMs,
    );
    final updated = JournalSummaryModel(
      journalId: existing.journalId,
      wakeDay: wakeDay,
      mood: mood,
      bedAtMs: finalBed,
      wakeAtMs: finalWake,
      bedDurationMin: journalBedDurationMinutes(finalBed, finalWake),
      version: existing.version + 1,
      updatedAtMs: nowMs,
    );
    recordsGateway.seedJournal(accountId, updated);
    return updated;
  }

  @override
  Future<JournalSummaryModel> moveJournal({
    required String sessionToken,
    required String requestId,
    required String journalId,
    required String fromWakeDay,
    required String toWakeDay,
    required int expectedVersion,
    String? mood,
    int? bedAtMs,
    int? wakeAtMs,
    bool clearTimes = false,
    required int consentVersion,
  }) async {
    moveRequests.add(<String, Object?>{
      'requestId': requestId,
      'journalId': journalId,
      'fromWakeDay': fromWakeDay,
      'toWakeDay': toWakeDay,
      'expectedVersion': expectedVersion,
      'mood': mood,
      'bedAtMs': bedAtMs,
      'wakeAtMs': wakeAtMs,
      'clearTimes': clearTimes,
      'consentVersion': consentVersion,
    });
    if (nextMoveError != null) {
      final err = nextMoveError!;
      nextMoveError = null;
      throw err;
    }
    final accountId = _requireAccount(sessionToken);
    if (fromWakeDay == toWakeDay) {
      throw const MochiApiError(
        statusCode: 400,
        code: 'VALIDATION_ERROR',
        message: 'fromWakeDay and toWakeDay must be different.',
      );
    }
    final nowMs = _nowMs();
    final todayKey = journalBeijingDayFromMs(nowMs);
    if (!isJournalDayWithinRecent7Days(fromWakeDay, todayKey) ||
        !isJournalDayWithinRecent7Days(toWakeDay, todayKey)) {
      throw const MochiApiError(
        statusCode: 400,
        code: 'VALIDATION_ERROR',
        message: 'Both days must be within recent 7 days.',
      );
    }
    _requireConsent(accountId, consentVersion);

    final row = recordsGateway.findJournalById(accountId, journalId);
    if (row == null) {
      if (_deletedById.containsKey('$accountId::$journalId')) {
        throw const MochiApiError(
          statusCode: 409,
          code: 'RECORD_ALREADY_DELETED',
          message: 'This journal was already deleted.',
        );
      }
      throw const MochiApiError(
        statusCode: 404,
        code: 'RECORD_NOT_FOUND',
        message: 'Journal record not found.',
      );
    }
    if (row.wakeDay != fromWakeDay || row.version != expectedVersion) {
      throw MochiApiError(
        statusCode: 409,
        code: 'VERSION_CONFLICT',
        message: 'Journal day or version is stale.',
        details: <String, Object?>{'current': row.toJson()},
      );
    }
    final occupied = recordsGateway.findJournalByDay(accountId, toWakeDay);
    if (occupied != null) {
      throw MochiApiError(
        statusCode: 409,
        code: 'TARGET_DAY_OCCUPIED',
        message: 'Target wakeDay already has an active journal record.',
        details: <String, Object?>{'target': occupied.toJson()},
      );
    }

    final (finalBed, finalWake) = _resolveTimes(
      targetWakeDay: toWakeDay,
      bedAtMs: bedAtMs,
      wakeAtMs: wakeAtMs,
      clearTimes: clearTimes,
      existingBedAtMs: row.bedAtMs,
      existingWakeAtMs: row.wakeAtMs,
      nowMs: nowMs,
    );
    final moved = JournalSummaryModel(
      journalId: row.journalId,
      wakeDay: toWakeDay,
      mood: mood ?? row.mood,
      bedAtMs: finalBed,
      wakeAtMs: finalWake,
      bedDurationMin: journalBedDurationMinutes(finalBed, finalWake),
      version: row.version + 1,
      updatedAtMs: nowMs,
    );
    recordsGateway.removeJournalById(accountId, row.journalId);
    recordsGateway.seedJournal(accountId, moved);
    return moved;
  }

  @override
  Future<DeleteRecordResponseModel> deleteJournal({
    required String sessionToken,
    required String requestId,
    required String journalId,
    required int expectedVersion,
  }) async {
    deleteRequests.add(<String, Object?>{
      'requestId': requestId,
      'journalId': journalId,
      'expectedVersion': expectedVersion,
    });
    if (nextDeleteError != null) {
      final err = nextDeleteError!;
      nextDeleteError = null;
      throw err;
    }
    final accountId = _requireAccount(sessionToken);
    final existing = recordsGateway.findJournalById(accountId, journalId);
    if (existing == null) {
      final prevDeleted = _deletedById['$accountId::$journalId'];
      if (prevDeleted != null) {
        return DeleteRecordResponseModel(
          recordId: journalId,
          deleted: true,
          deletedAtMs: prevDeleted.updatedAtMs,
        );
      }
      throw const MochiApiError(
        statusCode: 404,
        code: 'RECORD_NOT_FOUND',
        message: 'Journal record not found.',
      );
    }
    if (existing.version != expectedVersion) {
      throw MochiApiError(
        statusCode: 409,
        code: 'VERSION_CONFLICT',
        message: 'Journal version is stale.',
        details: <String, Object?>{'current': existing.toJson()},
      );
    }
    final nowMs = _nowMs();
    recordsGateway.removeJournalById(accountId, journalId);
    _deletedById['$accountId::$journalId'] = existing;
    return DeleteRecordResponseModel(
      recordId: journalId,
      deleted: true,
      deletedAtMs: nowMs,
    );
  }

  @override
  void close() {}
}
