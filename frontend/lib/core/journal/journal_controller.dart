import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import '../auth/auth_models.dart';
import '../auth/mochi_sha256.dart';
import '../storage/local_kv_store.dart';
import '../sync/mochi_records_gateway.dart';
import '../sync/records_models.dart';
import '../sync/records_sync_controller.dart';
import '../time/beijing_clock.dart';
import 'journal_models.dart';
import 'mochi_journal_gateway.dart';

/// Manages morning journal drafts, locked `wakeDay` editing, conflict
/// preservation, cross-day move, deletion, and 7-day trend reads (APP-14).
class JournalController extends ChangeNotifier {
  JournalController({
    required this._clock,
    required this._store,
    required this._authController,
    required this._journalGateway,
    required this._recordsGateway,
    this._recordsSyncController,
  }) : _activeWakeDay = BeijingDateTime.fromUtc(_clock.nowUtc()).dayKey;

  static String draftsKeyForAccount(String accountId) =>
      'mochi_journal_drafts_v1:$accountId';

  final AppClock _clock;
  final LocalKeyValueStore _store;
  final AuthController _authController;
  final MochiJournalGateway _journalGateway;
  final MochiRecordsGateway _recordsGateway;
  final RecordsSyncController? _recordsSyncController;

  int _epoch = 0;
  bool _disposed = false;
  String? _activeAccountId;

  /// Locked editing day — never shifts silently across midnight (APP-14 D1).
  String _activeWakeDay;

  /// Server-confirmed journals keyed by `wakeDay` (`YYYY-MM-DD`).
  final Map<String, JournalSummaryModel> _confirmedByDay =
      <String, JournalSummaryModel>{};

  /// Unsaved local drafts keyed by `wakeDay`, strictly separated from confirmed data.
  final Map<String, JournalDraft> _draftsByDay = <String, JournalDraft>{};

  /// In-memory guest draft preserved when bouncing to 01 Login and cancelling.
  /// Never persisted to disk or auto-uploaded after login.
  JournalDraft? _guestDraft;

  /// Conflict state per day (kept until user resolves or retries).
  final Map<String, JournalConflictState> _conflictsByDay =
      <String, JournalConflictState>{};

  bool _loading = false;
  bool _saving = false;
  String? _lastError;

  String get todayDayKey => BeijingDateTime.fromUtc(_clock.nowUtc()).dayKey;
  String get activeWakeDay => _activeWakeDay;
  bool get isApiConfigured => _journalGateway.config.isConfigured;
  bool get loading => _loading;
  bool get saving => _saving;
  String? get lastError => _lastError;

  bool get isActiveDayWithinRecent7Days =>
      isJournalDayWithinRecent7Days(_activeWakeDay, todayDayKey);

  JournalSummaryModel? confirmedForDay(String wakeDay) => _confirmedByDay[wakeDay];

  JournalDraft? draftForDay(String wakeDay) {
    if (!_authController.state.isLoggedIn) {
      return _guestDraft?.wakeDay == wakeDay ? _guestDraft : null;
    }
    return _draftsByDay[wakeDay];
  }

  JournalDraft? get guestDraft => _guestDraft;

  JournalConflictState? conflictForDay(String wakeDay) => _conflictsByDay[wakeDay];

  JournalSummaryModel? get activeConfirmed => confirmedForDay(_activeWakeDay);
  JournalDraft? get activeDraft => draftForDay(_activeWakeDay);
  JournalConflictState? get activeConflict => conflictForDay(_activeWakeDay);

  /// `[today - 6d .. today]` ordered oldest → newest. Missing days have `record == null`.
  List<JournalSevenDayPoint> get sevenDayPoints {
    final today = todayDayKey;
    final keys = journalRecentSevenDayKeys(today);
    return List<JournalSevenDayPoint>.generate(
      keys.length,
      (index) {
        final key = keys[index];
        return JournalSevenDayPoint(
          dayKey: key,
          weekdayLabel: BeijingDateTime.weekdayLabelFromDayKey(key),
          isToday: key == today,
          record: _confirmedByDay[key],
        );
      },
      growable: false,
    );
  }

  /// Floored average bed duration (minutes) across non-null 7-day entries only.
  int? get sevenDayAverageBedDurationMin =>
      journalAverageBedDurationMinutes(
        sevenDayPoints.map((p) => p.bedDurationMin),
      );

  int get sevenDayRecordedCount =>
      sevenDayPoints.where((p) => p.record != null).length;

  /// Effective mood currently displayed in the editor for [wakeDay].
  JournalMood? effectiveMoodForDay(String wakeDay) {
    final draft = draftForDay(wakeDay);
    if (draft != null) return draft.mood;
    final confirmed = confirmedForDay(wakeDay);
    return confirmed != null ? JournalMood.tryFromWire(confirmed.mood) : null;
  }

  Future<void> initializeForCurrentSession() async {
    final auth = _authController.state;
    if (!auth.isActiveAccount) {
      return;
    }
    final accountId = auth.accountId!;
    if (_activeAccountId != accountId) {
      _epoch += 1;
      _resetAccountScopedState();
      _activeAccountId = accountId;
      _hydrateDrafts(accountId);
      notifyListeners();
    }
    if (auth.isLoggedIn && _recordsGateway.config.isConfigured) {
      await loadRecentSevenDays();
    }
  }

  Future<void> handleAuthTransition(AuthTransitionEvent event) async {
    if (_disposed) return;

    switch (event.reason) {
      case AuthTransitionReason.restored:
      case AuthTransitionReason.loggedIn:
        final nextAccountId = event.nextState.accountId;
        if (nextAccountId != null && nextAccountId.isNotEmpty) {
          final carriedGuestDraft = event.reason == AuthTransitionReason.loggedIn
              ? _guestDraft
              : null;
          if (_activeAccountId != nextAccountId) {
            _epoch += 1;
            _resetAccountScopedState();
            _activeAccountId = nextAccountId;
            _hydrateDrafts(nextAccountId);
          }
          // Preserve guest selection strictly as an unsaved local draft (never auto-save!).
          if (carriedGuestDraft != null &&
              !_draftsByDay.containsKey(carriedGuestDraft.wakeDay)) {
            _draftsByDay[carriedGuestDraft.wakeDay] = carriedGuestDraft;
            await _persistDrafts();
          }
          _guestDraft = null;
          notifyListeners();
          unawaited(loadRecentSevenDays());
        }
        break;
      case AuthTransitionReason.switchedAccount:
      case AuthTransitionReason.loggedOut:
      case AuthTransitionReason.passwordRevoked:
      case AuthTransitionReason.deletionRequested:
      case AuthTransitionReason.sessionExpired:
        final exitedAccountId = _activeAccountId ?? event.previousState.accountId;
        _epoch += 1;
        _resetAccountScopedState();
        _guestDraft = null;
        _activeAccountId = null;
        _activeWakeDay = todayDayKey;
        if (exitedAccountId != null && exitedAccountId.isNotEmpty) {
          await _clearPersistedDrafts(exitedAccountId);
        }
        notifyListeners();
        break;
      case AuthTransitionReason.consentUpdated:
      case AuthTransitionReason.profileRefreshed:
        break;
    }
  }

  /// Selects a day to view/edit without erasing drafts on other days.
  void selectWakeDay(String wakeDay) {
    if (_activeWakeDay == wakeDay) return;
    _activeWakeDay = wakeDay;
    _lastError = null;
    notifyListeners();
  }

  /// Focuses an existing journal record (supports >7d read-only viewing & delete).
  void openJournalRecord(JournalSummaryModel item) {
    _confirmedByDay[item.wakeDay] = item;
    _activeWakeDay = item.wakeDay;
    _lastError = null;
    notifyListeners();
  }

  /// Sets mood on the locked [wakeDay] draft without touching times.
  void stageMood(String wakeDay, JournalMood mood) {
    final nowMs = _clock.nowUtc().millisecondsSinceEpoch;
    final confirmed = _confirmedByDay[wakeDay];
    if (!_authController.state.isLoggedIn) {
      final base = (_guestDraft?.wakeDay == wakeDay) ? _guestDraft : null;
      _guestDraft = JournalDraft(
        wakeDay: wakeDay,
        mood: mood,
        bedAtMs: base?.bedAtMs,
        wakeAtMs: base?.wakeAtMs,
        clearTimes: base?.clearTimes ?? false,
        timesEdited: base?.timesEdited ?? false,
        baseVersion: 0,
        updatedAtMs: nowMs,
      );
      _activeWakeDay = wakeDay;
      notifyListeners();
      return;
    }

    final existingDraft = _draftsByDay[wakeDay];
    _draftsByDay[wakeDay] = JournalDraft(
      wakeDay: wakeDay,
      mood: mood,
      bedAtMs: existingDraft?.bedAtMs,
      wakeAtMs: existingDraft?.wakeAtMs,
      clearTimes: existingDraft?.clearTimes ?? false,
      timesEdited: existingDraft?.timesEdited ?? false,
      targetJournalId: existingDraft?.targetJournalId ?? confirmed?.journalId,
      baseVersion: existingDraft?.baseVersion ?? confirmed?.version ?? 0,
      updatedAtMs: nowMs,
    );
    _activeWakeDay = wakeDay;
    _lastError = null;
    unawaited(_persistDrafts());
    notifyListeners();
  }

  /// Updates bed & wake times explicitly (`clearTimes` becomes `false`, `timesEdited = true`).
  void stageTimes(String wakeDay, {required int bedAtMs, required int wakeAtMs}) {
    final nowMs = _clock.nowUtc().millisecondsSinceEpoch;
    final confirmed = _confirmedByDay[wakeDay];
    final currentMood = effectiveMoodForDay(wakeDay) ?? JournalMood.fine;
    if (!_authController.state.isLoggedIn) {
      _guestDraft = JournalDraft(
        wakeDay: wakeDay,
        mood: currentMood,
        bedAtMs: bedAtMs,
        wakeAtMs: wakeAtMs,
        clearTimes: false,
        timesEdited: true,
        baseVersion: 0,
        updatedAtMs: nowMs,
      );
      notifyListeners();
      return;
    }

    final existingDraft = _draftsByDay[wakeDay];
    _draftsByDay[wakeDay] = JournalDraft(
      wakeDay: wakeDay,
      mood: currentMood,
      bedAtMs: bedAtMs,
      wakeAtMs: wakeAtMs,
      clearTimes: false,
      timesEdited: true,
      targetJournalId: existingDraft?.targetJournalId ?? confirmed?.journalId,
      baseVersion: existingDraft?.baseVersion ?? confirmed?.version ?? 0,
      updatedAtMs: nowMs,
    );
    _lastError = null;
    unawaited(_persistDrafts());
    notifyListeners();
  }

  /// Explicitly marks times for clearing (`clearTimes = true` sent ONLY after this action).
  void stageClearTimes(String wakeDay) {
    final nowMs = _clock.nowUtc().millisecondsSinceEpoch;
    final confirmed = _confirmedByDay[wakeDay];
    final currentMood = effectiveMoodForDay(wakeDay) ?? JournalMood.fine;
    if (!_authController.state.isLoggedIn) {
      _guestDraft = JournalDraft(
        wakeDay: wakeDay,
        mood: currentMood,
        bedAtMs: null,
        wakeAtMs: null,
        clearTimes: true,
        timesEdited: true,
        baseVersion: 0,
        updatedAtMs: nowMs,
      );
      notifyListeners();
      return;
    }

    final existingDraft = _draftsByDay[wakeDay];
    _draftsByDay[wakeDay] = JournalDraft(
      wakeDay: wakeDay,
      mood: currentMood,
      bedAtMs: null,
      wakeAtMs: null,
      clearTimes: true,
      timesEdited: true,
      targetJournalId: existingDraft?.targetJournalId ?? confirmed?.journalId,
      baseVersion: existingDraft?.baseVersion ?? confirmed?.version ?? 0,
      updatedAtMs: nowMs,
    );
    _lastError = null;
    unawaited(_persistDrafts());
    notifyListeners();
  }

  /// Discards unsaved local edits and conflict banner for [wakeDay].
  Future<void> discardDraft(String wakeDay) async {
    if (!_authController.state.isLoggedIn) {
      if (_guestDraft?.wakeDay == wakeDay) {
        _guestDraft = null;
        notifyListeners();
      }
      return;
    }
    _draftsByDay.remove(wakeDay);
    _conflictsByDay.remove(wakeDay);
    _lastError = null;
    await _persistDrafts();
    notifyListeners();
  }

  /// Fetches recent confirmed journals (paginating until we pass `today - 6d` or hit end).
  Future<void> loadRecentSevenDays() async {
    final token = _authController.sessionToken;
    final accountId = _authController.state.accountId;
    if (!_authController.state.isActiveAccount ||
        token == null ||
        token.isEmpty ||
        accountId == null ||
        !_recordsGateway.config.isConfigured) {
      return;
    }

    final capturedEpoch = _epoch;
    final capturedAccountId = accountId;
    final earliest = BeijingDateTime.shiftDayKey(todayDayKey, -6);

    _loading = true;
    _lastError = null;
    notifyListeners();

    try {
      String? cursor;
      final fetched = <String, JournalSummaryModel>{};
      for (var pageIndex = 0; pageIndex < 4; pageIndex++) {
        final page = await _recordsGateway.listRecordHistory(
          sessionToken: token,
          category: RecordHistoryCategory.journals,
          cursor: cursor,
          limit: 50,
        );
        if (_isStale(capturedEpoch, capturedAccountId)) return;

        var reachedOlder = false;
        for (final raw in page.items) {
          final item = JournalSummaryModel.fromJson(raw);
          if (item.wakeDay.isNotEmpty) {
            fetched[item.wakeDay] = item;
            if (item.wakeDay.compareTo(earliest) < 0) {
              reachedOlder = true;
            }
          }
        }
        if (!page.hasMore || page.nextCursor == null || reachedOlder) {
          break;
        }
        cursor = page.nextCursor;
      }

      // Preserve any opened >7d record while refreshing recent 7 days authoritatively.
      final sevenKeys = journalRecentSevenDayKeys(todayDayKey).toSet();
      _confirmedByDay.removeWhere((key, _) => sevenKeys.contains(key));
      _confirmedByDay.addAll(fetched);
      // If a draft was carried over from guest or created before server record loaded,
      // sync its baseVersion ONLY when it wasn't already locked to an existing version/conflict.
      _lastError = null;
    } on MochiApiError catch (err) {
      if (_isStale(capturedEpoch, capturedAccountId)) return;
      if (err.isSessionInvalid) {
        await _authController.handleExternalSessionInvalid();
      } else {
        _lastError = err.toUserMessage(clock: _clock);
      }
    } catch (_) {
      if (_isStale(capturedEpoch, capturedAccountId)) return;
      _lastError = '加载近七日晨记失败，请检查网络后重试。';
    } finally {
      _loading = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// Quick save helper for `02 今日` morning mood buttons or direct editor saves.
  Future<JournalActionOutcome> saveMoodForDay(String wakeDay, JournalMood mood) {
    stageMood(wakeDay, mood);
    return saveDraftForDay(wakeDay);
  }

  /// Saves the local draft for [wakeDay] via `PUT /api/v1/journals/{wakeDay}`.
  Future<JournalActionOutcome> saveDraftForDay(String wakeDay) async {
    final auth = _authController.state;
    final token = _authController.sessionToken;
    final accountId = auth.accountId;

    final draft = draftForDay(wakeDay);
    if (draft == null) {
      return const JournalActionOutcome.failure('请先选择一个醒来感受后再保存。');
    }

    if (!auth.isActiveAccount || token == null || token.isEmpty || accountId == null) {
      return const JournalActionOutcome.failure(
        '登录后可保存晨记；取消登录会保留当前草稿。',
        requiresLogin: true,
      );
    }

    if (_recordsSyncController?.revocationFrozen == true) {
      return const JournalActionOutcome.failure(
        '正在撤回个人记录保存授权，当前暂停写入晨记。',
        errorCode: 'CONSENT_DISABLED',
      );
    }

    if (!auth.saveEnabled) {
      return const JournalActionOutcome.failure(
        '当前未开启「个人记录保存」，请在「数据与隐私」开启后再保存晨记（草稿已保留）。',
        errorCode: 'CONSENT_DISABLED',
        requiresConsent: true,
      );
    }

    if (!isJournalDayWithinRecent7Days(wakeDay, todayDayKey)) {
      return JournalActionOutcome.failure(
        '仅支持编辑含今天在内的近 7 个自然日（${BeijingDateTime.dateLabelFromDayKey(wakeDay)}已超出窗口，草稿已保留）。',
        errorCode: 'VALIDATION_ERROR',
      );
    }

    final validationError = _validateDraftTimes(draft);
    if (validationError != null) {
      return JournalActionOutcome.failure(
        validationError,
        errorCode: 'VALIDATION_ERROR',
      );
    }

    final capturedEpoch = _epoch;
    final capturedAccountId = accountId;
    final confirmed = _confirmedByDay[wakeDay];
    final expectedVersion = draft.baseVersion > 0
        ? draft.baseVersion
        : (confirmed?.version ?? 0);
    final sendTimes = !draft.clearTimes && draft.timesEdited && draft.hasTimePair;

    _saving = true;
    _lastError = null;
    notifyListeners();

    try {
      final reqId = MochiAuthCrypto.generateRequestId(
        'jrn',
        timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
      );
      final saved = await _journalGateway.upsertJournal(
        sessionToken: token,
        requestId: reqId,
        wakeDay: wakeDay,
        mood: draft.mood.wireValue,
        bedAtMs: sendTimes ? draft.bedAtMs : null,
        wakeAtMs: sendTimes ? draft.wakeAtMs : null,
        clearTimes: draft.clearTimes,
        expectedVersion: expectedVersion,
        consentVersion: auth.consentVersion,
      );
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const JournalActionOutcome.failure('账号已切换，旧操作已丢弃。');
      }
      _confirmedByDay[saved.wakeDay] = saved;
      _draftsByDay.remove(wakeDay);
      _conflictsByDay.remove(wakeDay);
      _lastError = null;
      await _persistDrafts();
      notifyListeners();
      unawaited(_notifyRecordsChanged());
      return JournalActionOutcome.success(
        message: '已保存 ${BeijingDateTime.dateLabelFromDayKey(saved.wakeDay)} 的晨记。',
        savedRecord: saved,
      );
    } on MochiApiError catch (err) {
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const JournalActionOutcome.failure('账号已切换，旧错误已丢弃。');
      }
      return _handleWriteApiError(
        err: err,
        wakeDay: wakeDay,
        targetWakeDay: null,
        isMove: false,
      );
    } catch (_) {
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const JournalActionOutcome.failure('账号已切换。');
      }
      const message = '网络异常，晨记未确认保存（本地草稿已保留）。';
      _lastError = message;
      return const JournalActionOutcome.failure(
        message,
        errorCode: 'NETWORK_ERROR',
      );
    } finally {
      _saving = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// Atomically moves an existing confirmed journal from its `wakeDay` to [toWakeDay].
  Future<JournalActionOutcome> moveJournal({
    required JournalSummaryModel source,
    required String toWakeDay,
  }) async {
    final auth = _authController.state;
    final token = _authController.sessionToken;
    final accountId = auth.accountId;

    if (!auth.isActiveAccount || token == null || token.isEmpty || accountId == null) {
      return const JournalActionOutcome.failure(
        '请先登录后再移动晨记。',
        requiresLogin: true,
      );
    }
    if (_recordsSyncController?.revocationFrozen == true) {
      return const JournalActionOutcome.failure(
        '正在撤回个人记录保存授权，当前暂停修改晨记。',
        errorCode: 'CONSENT_DISABLED',
      );
    }
    if (!auth.saveEnabled) {
      return const JournalActionOutcome.failure(
        '当前未开启「个人记录保存」，请在「数据与隐私」开启后再移动晨记。',
        errorCode: 'CONSENT_DISABLED',
        requiresConsent: true,
      );
    }
    if (source.wakeDay == toWakeDay) {
      return const JournalActionOutcome.failure(
        '目标日期与当前日期相同，无需移动。',
        errorCode: 'VALIDATION_ERROR',
      );
    }
    if (!isJournalDayWithinRecent7Days(source.wakeDay, todayDayKey) ||
        !isJournalDayWithinRecent7Days(toWakeDay, todayDayKey)) {
      return const JournalActionOutcome.failure(
        '仅支持在近 7 个自然日内移动晨记。',
        errorCode: 'VALIDATION_ERROR',
      );
    }

    final draft = _draftsByDay[source.wakeDay];
    final sendClearTimes = draft?.clearTimes ?? false;
    final sendTimes =
        !sendClearTimes && (draft?.timesEdited ?? false) && (draft?.hasTimePair ?? false);
    if (draft != null && !sendClearTimes && draft.timesEdited && draft.hasPartialTime) {
      return const JournalActionOutcome.failure(
        '入睡与醒来时间需同时填写或一起清空。',
        errorCode: 'VALIDATION_ERROR',
      );
    }

    final effectiveBed = sendTimes ? draft?.bedAtMs : source.bedAtMs;
    final effectiveWake = sendTimes ? draft?.wakeAtMs : source.wakeAtMs;
    if (!sendClearTimes && effectiveWake != null) {
      final wakeDayOfTime = journalBeijingDayFromMs(effectiveWake);
      if (wakeDayOfTime != toWakeDay) {
        return JournalActionOutcome.failure(
          '当前保留的醒来时间属于 ${BeijingDateTime.dateLabelFromDayKey(wakeDayOfTime)}，与目标日期 ${BeijingDateTime.dateLabelFromDayKey(toWakeDay)} 不一致；请先修改醒来时间或点击「清空时间」后再移动。',
          errorCode: 'VALIDATION_ERROR',
        );
      }
      if (effectiveBed != null && effectiveWake <= effectiveBed) {
        return const JournalActionOutcome.failure(
          '醒来时间必须晚于入睡时间。',
          errorCode: 'VALIDATION_ERROR',
        );
      }
    }

    final capturedEpoch = _epoch;
    final capturedAccountId = accountId;
    final expectedVersion =
        (draft != null && draft.baseVersion > 0) ? draft.baseVersion : source.version;

    _saving = true;
    _lastError = null;
    notifyListeners();

    try {
      final reqId = MochiAuthCrypto.generateRequestId(
        'jrnmv',
        timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
      );
      final moved = await _journalGateway.moveJournal(
        sessionToken: token,
        requestId: reqId,
        journalId: source.journalId,
        fromWakeDay: source.wakeDay,
        toWakeDay: toWakeDay,
        expectedVersion: expectedVersion,
        mood: draft?.mood.wireValue,
        bedAtMs: sendTimes ? draft?.bedAtMs : null,
        wakeAtMs: sendTimes ? draft?.wakeAtMs : null,
        clearTimes: sendClearTimes,
        consentVersion: auth.consentVersion,
      );
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const JournalActionOutcome.failure('账号已切换，旧操作已丢弃。');
      }
      _confirmedByDay.remove(source.wakeDay);
      _confirmedByDay[moved.wakeDay] = moved;
      _draftsByDay.remove(source.wakeDay);
      _conflictsByDay.remove(source.wakeDay);
      _activeWakeDay = moved.wakeDay;
      _lastError = null;
      await _persistDrafts();
      notifyListeners();
      unawaited(_notifyRecordsChanged());
      return JournalActionOutcome.success(
        message: '已移动到 ${BeijingDateTime.dateLabelFromDayKey(moved.wakeDay)}。',
        savedRecord: moved,
      );
    } on MochiApiError catch (err) {
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const JournalActionOutcome.failure('账号已切换，旧错误已丢弃。');
      }
      return _handleWriteApiError(
        err: err,
        wakeDay: source.wakeDay,
        targetWakeDay: toWakeDay,
        isMove: true,
      );
    } catch (_) {
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const JournalActionOutcome.failure('账号已切换。');
      }
      const message = '网络异常，移动未完成（原记录与草稿已保留）。';
      _lastError = message;
      return const JournalActionOutcome.failure(
        message,
        errorCode: 'NETWORK_ERROR',
      );
    } finally {
      _saving = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// Deletes a confirmed journal (allowed even when `saveEnabled == false` or >7 days).
  /// Never revokes `star_trophy`.
  Future<JournalActionOutcome> deleteJournal(JournalSummaryModel item) async {
    final token = _authController.sessionToken;
    final accountId = _authController.state.accountId;
    if (token == null || token.isEmpty || accountId == null) {
      return const JournalActionOutcome.failure(
        '请先登录后再删除晨记。',
        requiresLogin: true,
      );
    }

    final capturedEpoch = _epoch;
    final capturedAccountId = accountId;
    _saving = true;
    _lastError = null;
    notifyListeners();

    try {
      final reqId = MochiAuthCrypto.generateRequestId(
        'jrndel',
        timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
      );
      await _journalGateway.deleteJournal(
        sessionToken: token,
        requestId: reqId,
        journalId: item.journalId,
        expectedVersion: item.version,
      );
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const JournalActionOutcome.failure('账号已切换。');
      }
      if (_confirmedByDay[item.wakeDay]?.journalId == item.journalId) {
        _confirmedByDay.remove(item.wakeDay);
      }
      _draftsByDay.remove(item.wakeDay);
      _conflictsByDay.remove(item.wakeDay);
      await _persistDrafts();
      notifyListeners();
      await _notifyRecordsChanged();
      return const JournalActionOutcome.success(
        message: '已删除该条晨记（已获奖励不会被收回）。',
      );
    } on MochiApiError catch (err) {
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const JournalActionOutcome.failure('账号已切换。');
      }
      if (err.isSessionInvalid) {
        await _authController.handleExternalSessionInvalid();
        return JournalActionOutcome.failure(
          err.toUserMessage(clock: _clock),
          errorCode: err.code,
          requiresLogin: true,
        );
      }
      if (err.code == 'RECORD_NOT_FOUND' || err.code == 'RECORD_ALREADY_DELETED') {
        if (_confirmedByDay[item.wakeDay]?.journalId == item.journalId) {
          _confirmedByDay.remove(item.wakeDay);
        }
        _draftsByDay.remove(item.wakeDay);
        _conflictsByDay.remove(item.wakeDay);
        await _persistDrafts();
        notifyListeners();
        unawaited(_notifyRecordsChanged());
        return const JournalActionOutcome.success(message: '该晨记已处于删除状态。');
      }
      return _handleWriteApiError(
        err: err,
        wakeDay: item.wakeDay,
        targetWakeDay: null,
        isMove: false,
      );
    } catch (_) {
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const JournalActionOutcome.failure('账号已切换。');
      }
      const message = '删除失败，请检查网络后重试（原记录未改变）。';
      _lastError = message;
      return const JournalActionOutcome.failure(
        message,
        errorCode: 'NETWORK_ERROR',
      );
    } finally {
      _saving = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// Drops local draft & conflict and adopts the server snapshot returned in conflict details.
  Future<void> resolveConflictUseServerLatest(String wakeDay) async {
    final conflict = _conflictsByDay.remove(wakeDay);
    _draftsByDay.remove(wakeDay);
    if (conflict?.kind == JournalConflictKind.versionConflict) {
      if (conflict?.currentServerRecord != null) {
        _confirmedByDay[wakeDay] = conflict!.currentServerRecord!;
      } else {
        _confirmedByDay.remove(wakeDay);
      }
    } else if (conflict?.kind == JournalConflictKind.recordDeleted) {
      _confirmedByDay.remove(wakeDay);
    } else if (conflict?.kind == JournalConflictKind.targetDayOccupied &&
        conflict?.targetServerRecord != null &&
        conflict?.targetWakeDay != null) {
      _confirmedByDay[conflict!.targetWakeDay!] = conflict.targetServerRecord!;
    }
    _lastError = null;
    await _persistDrafts();
    notifyListeners();
    unawaited(loadRecentSevenDays());
  }

  /// Keeps local draft values, bumps `baseVersion` to latest server version, and resubmits.
  Future<JournalActionOutcome> retryDraftWithLatestServerVersion(
    String wakeDay,
  ) async {
    final draft = _draftsByDay[wakeDay];
    final conflict = _conflictsByDay[wakeDay];
    if (draft == null) {
      return const JournalActionOutcome.failure('当前没有待重试的草稿。');
    }
    final nextVersion = conflict?.currentServerRecord?.version ??
        _confirmedByDay[wakeDay]?.version ??
        0;
    _draftsByDay[wakeDay] = draft.copyWith(
      baseVersion: nextVersion,
      clearTargetJournalId: nextVersion == 0,
      targetJournalId: nextVersion > 0
          ? (conflict?.currentServerRecord?.journalId ?? draft.targetJournalId)
          : null,
      updatedAtMs: _clock.nowUtc().millisecondsSinceEpoch,
    );
    _conflictsByDay.remove(wakeDay);
    await _persistDrafts();
    notifyListeners();
    return saveDraftForDay(wakeDay);
  }

  Future<JournalActionOutcome> _handleWriteApiError({
    required MochiApiError err,
    required String wakeDay,
    required String? targetWakeDay,
    required bool isMove,
  }) async {
    if (err.isSessionInvalid) {
      await _authController.handleExternalSessionInvalid();
      return JournalActionOutcome.failure(
        err.toUserMessage(clock: _clock),
        errorCode: err.code,
        requiresLogin: true,
      );
    }
    if (err.code == 'CONSENT_DISABLED') {
      final msg = '当前保存授权已关闭或已更新，请重新开启或刷新后再试（本地草稿已保留）。';
      _lastError = msg;
      return JournalActionOutcome.failure(
        msg,
        errorCode: err.code,
        requiresConsent: true,
      );
    }
    if (err.code == 'VERSION_CONFLICT') {
      final current = _parseJournalDetail(err.details['current']);
      if (current != null) {
        _confirmedByDay[current.wakeDay] = current;
      }
      final msg = '这条晨记在别处已更新，你的本地草稿已保留，可查看最新内容后决定覆盖或放弃。';
      final conflict = JournalConflictState(
        kind: JournalConflictKind.versionConflict,
        wakeDay: wakeDay,
        targetWakeDay: targetWakeDay,
        message: msg,
        currentServerRecord: current,
      );
      _conflictsByDay[wakeDay] = conflict;
      _lastError = msg;
      return JournalActionOutcome.failure(
        msg,
        errorCode: err.code,
        conflict: conflict,
      );
    }
    if (err.code == 'TARGET_DAY_OCCUPIED') {
      final target = _parseJournalDetail(err.details['target']);
      if (target != null) {
        _confirmedByDay[target.wakeDay] = target;
      }
      final targetLabel = targetWakeDay != null
          ? BeijingDateTime.dateLabelFromDayKey(targetWakeDay)
          : '目标日期';
      final msg = '$targetLabel 已有晨记，不会自动覆盖。你的原记录与草稿已保留。';
      final conflict = JournalConflictState(
        kind: JournalConflictKind.targetDayOccupied,
        wakeDay: wakeDay,
        targetWakeDay: targetWakeDay,
        message: msg,
        targetServerRecord: target,
      );
      _conflictsByDay[wakeDay] = conflict;
      _lastError = msg;
      return JournalActionOutcome.failure(
        msg,
        errorCode: err.code,
        conflict: conflict,
      );
    }
    if (err.code == 'RECORD_ALREADY_DELETED') {
      final msg = '该晨记已被删除，本地草稿已保留，如需重新记录请先刷新最新状态。';
      final conflict = JournalConflictState(
        kind: JournalConflictKind.recordDeleted,
        wakeDay: wakeDay,
        message: msg,
      );
      _conflictsByDay[wakeDay] = conflict;
      _lastError = msg;
      return JournalActionOutcome.failure(
        msg,
        errorCode: err.code,
        conflict: conflict,
      );
    }

    final friendly = isMove && err.message.contains('must match wakeDay')
        ? '保留的醒来时间与目标日期不一致，请先修改醒来时间或清空时间后再移动。'
        : err.toUserMessage(clock: _clock);
    _lastError = friendly;
    return JournalActionOutcome.failure(friendly, errorCode: err.code);
  }

  String? _validateDraftTimes(JournalDraft draft) {
    if (draft.clearTimes || !draft.timesEdited) {
      return null;
    }
    if (draft.hasPartialTime) {
      return '入睡时间与醒来时间需同时填写或一起清空。';
    }
    if (!draft.hasTimePair) {
      return null;
    }
    final bedAtMs = draft.bedAtMs!;
    final wakeAtMs = draft.wakeAtMs!;
    if (wakeAtMs <= bedAtMs) {
      return '醒来时间必须晚于入睡时间。';
    }
    final nowMs = _clock.nowUtc().millisecondsSinceEpoch;
    if (wakeAtMs > nowMs + kJournalMaxFutureClockSkewMs) {
      return '醒来时间不能超过当前时间 5 分钟以上，请调整后再保存。';
    }
    final wakeDayFromTs = journalBeijingDayFromMs(wakeAtMs);
    if (wakeDayFromTs != draft.wakeDay) {
      return '醒来时间在北京时间日期为 ${BeijingDateTime.dateLabelFromDayKey(wakeDayFromTs)}，须与当前编辑日期 ${BeijingDateTime.dateLabelFromDayKey(draft.wakeDay)} 一致。';
    }
    return null;
  }

  JournalSummaryModel? _parseJournalDetail(Object? raw) {
    if (raw is Map<String, dynamic>) {
      return JournalSummaryModel.fromJson(raw);
    }
    if (raw is Map) {
      return JournalSummaryModel.fromJson(Map<String, dynamic>.from(raw));
    }
    return null;
  }

  Future<void> _notifyRecordsChanged() async {
    final sync = _recordsSyncController;
    if (sync == null || _disposed) return;
    await sync.refreshAllConfirmed();
    if (_disposed) return;
    await sync.loadHistory(RecordHistoryCategory.journals, reset: true);
  }

  bool _isStale(int capturedEpoch, String capturedAccountId) =>
      _disposed ||
      capturedEpoch != _epoch ||
      _authController.state.accountId != capturedAccountId;

  void _resetAccountScopedState() {
    _confirmedByDay.clear();
    _draftsByDay.clear();
    _conflictsByDay.clear();
    _lastError = null;
  }

  void _hydrateDrafts(String accountId) {
    final raw = _store.readString(draftsKeyForAccount(accountId));
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        for (final entry in decoded.entries) {
          final parsed = JournalDraft.tryFromJson(entry.value);
          if (parsed != null) {
            _draftsByDay[parsed.wakeDay] = parsed;
          }
        }
      }
    } catch (_) {
      // Corrupt draft cache safely ignored.
    }
  }

  Future<void> _persistDrafts() async {
    final accountId = _activeAccountId;
    if (accountId == null || accountId.isEmpty) return;
    final payload = <String, Object?>{};
    for (final entry in _draftsByDay.entries) {
      payload[entry.key] = entry.value.toJson();
    }
    try {
      await _store.writeString(
        draftsKeyForAccount(accountId),
        jsonEncode(payload),
      );
    } catch (_) {
      // Storage failure never blocks foreground UI.
    }
  }

  Future<void> _clearPersistedDrafts(String accountId) async {
    try {
      await _store.remove(draftsKeyForAccount(accountId));
    } catch (_) {
      // Ignore cleanup failures.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
