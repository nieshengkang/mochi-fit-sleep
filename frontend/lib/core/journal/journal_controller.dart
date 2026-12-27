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
import 'pending_journal_write.dart';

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
  }) : _activeWakeDay = BeijingDateTime.fromUtc(_clock.nowUtc()).dayKey {
    _recordsSyncController?.addListener(_onRecordsChanged);
  }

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

  final Map<String, PendingJournalWrite> _pending = {};
  bool _flushing = false;
  int _loadSequence = 0;

  List<PendingJournalWrite> get pendingWrites => List.unmodifiable(_pending.values);
  int get pendingCount => _pending.length;

  PendingJournalWrite? pendingForDay(String day) {
    for (final op in _pending.values) {
      if (op.touches(day)) return op;
    }
    return null;
  }

  JournalSummaryModel? displayForDay(String day) {
    final op = pendingForDay(day);
    if (op == null) return confirmedForDay(day);
    return day == op.displayDay ? op.preview : null;
  }

  bool get _frozen => _recordsSyncController?.revocationFrozen == true;
  bool get _expired => _authController.state.isSessionExpiredAt(
      _clock.nowUtc().millisecondsSinceEpoch);

  void _onRecordsChanged() {
    if (_frozen && !_disposed && _activeAccountId != null &&
        (_pending.isNotEmpty || _draftsByDay.isNotEmpty || _saving)) {
      _discardUnconfirmed();
    }
  }

  void _discardUnconfirmed() {
    _epoch++;
    _pending.clear();
    _draftsByDay.clear();
    _conflictsByDay.clear();
    _lastError = null;
    unawaited(_persistDrafts());
    notifyListeners();
  }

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
          record: displayForDay(key),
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
      if (_pending.isNotEmpty) {
        await flushPendingQueue();
      } else {
        await loadRecentSevenDays();
      }
    }
  }

  Future<void> handleAuthTransition(AuthTransitionEvent event) async {
    if (_disposed) return;

    // An account switch dispatches a cleanup event followed by installation.
    final installing = event.reason == AuthTransitionReason.switchedAccount &&
        event.nextState.isActiveAccount;
    switch (installing ? AuthTransitionReason.loggedIn : event.reason) {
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
        if (_activeAccountId == event.nextState.accountId &&
            (event.previousState.saveEnabled && !event.nextState.saveEnabled ||
             _pending.values.any((op) =>
                 op.consentVersion != event.nextState.consentVersion))) {
          _discardUnconfirmed();
        }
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
    if (_saving || pendingForDay(wakeDay) != null || _frozen) return;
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
    if (_saving || pendingForDay(wakeDay) != null || _frozen) return;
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
    if (_saving || pendingForDay(wakeDay) != null || _frozen) return;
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
    if (_saving || pendingForDay(wakeDay) != null || _frozen) return;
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
    final sequence = ++_loadSequence;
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
        if (sequence != _loadSequence || _isStale(capturedEpoch, capturedAccountId)) return;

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
      // A refresh must never silently rebase a draft or pending write.
      _lastError = null;
    } on MochiApiError catch (err) {
      if (sequence != _loadSequence || _isStale(capturedEpoch, capturedAccountId)) return;
      if (err.isSessionInvalid) {
        await _authController.handleExternalSessionInvalid(token);
      } else {
        _lastError = err.toUserMessage(clock: _clock);
      }
    } catch (_) {
      if (sequence != _loadSequence || _isStale(capturedEpoch, capturedAccountId)) return;
      _lastError = '加载近七日晨记失败，请检查网络后重试。';
    } finally {
      if (sequence == _loadSequence) _loading = false;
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

    return _submit(PendingJournalWrite(
      requestId: _newId('jrn'),
      consentVersion: auth.consentVersion,
      draft: draft,
      source: _confirmedByDay[wakeDay],
    ));
  }

  /// Moves a confirmed journal atomically, including any staged edits.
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

    return _submit(PendingJournalWrite(
      requestId: _newId('jrnmv'),
      consentVersion: auth.consentVersion,
      draft: draft,
      source: source,
      toWakeDay: toWakeDay,
    ));
  }

  String _newId(String prefix) => MochiAuthCrypto.generateRequestId(
    prefix, timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
  );

  static const _busy = JournalActionOutcome.failure(
    '该日期有操作进行中，请先在「我的记录」重试待同步晨记。',
    errorCode: 'PENDING_SYNC',
  );

  /// Persist the immutable request before sending. A crash after commit but
  /// before the HTTP reply must not turn a retry into a fresh operation.
  Future<JournalActionOutcome> _submit(PendingJournalWrite op, {bool replay = false}) async {
    final auth = _authController.state;
    final account = auth.accountId;
    final token = _authController.sessionToken;
    if (_saving || (!replay && (_flushing || pendingForDay(op.wakeDay) != null ||
        pendingForDay(op.displayDay) != null))) {
      return _busy;
    }
    if (account == null || account != _activeAccountId || token == null ||
        _expired || !auth.canPersistRecovery || _frozen ||
        auth.consentVersion != op.consentVersion || !_journalGateway.config.isConfigured) {
      return const JournalActionOutcome.failure('当前未能确认登录、授权或服务地址，晨记未提交。');
    }
    final epoch = _epoch;
    bool stale() => _isStale(epoch, account) || _frozen ||
        !_authController.state.canPersistRecovery ||
        _authController.state.consentVersion != op.consentVersion;
    const stopped = JournalActionOutcome.failure('账号或授权已变更，本次操作已停止。');
    final day = op.wakeDay;
    final moving = op.toWakeDay != null;
    _saving = true;
    _lastError = null;
    notifyListeners();
    try {
      if (!replay) {
        if (op.draft?.targetJournalId != null &&
            op.draft!.targetJournalId != op.source?.journalId) {
          final conflict = JournalConflictState(
            kind: JournalConflictKind.recordDeleted,
            wakeDay: day,
            message: '原晨记已变更，请先刷新核对。',
          );
          _conflictsByDay[day] = conflict;
          return JournalActionOutcome.failure(conflict.message, conflict: conflict);
        }
        final stored = await _persistDrafts(adding: op);
        if (stale()) return stopped;
        if (!stored) {
          await _persistDrafts();
          return const JournalActionOutcome.failure(
            '本机存储失败，晨记未提交，也未加入待同步。请检查存储空间。',
            errorCode: 'LOCAL_STORAGE_ERROR',
          );
        }
        _pending[day] = op;
      }
      if (stale() || _expired || _authController.sessionToken != token ||
          _pending[day] != op) {
        return stopped;
      }

      final bed = op.sendTimes ? op.draft!.bedAtMs : null;
      final wake = op.sendTimes ? op.draft!.wakeAtMs : null;
      final saved = moving
          ? await _journalGateway.moveJournal(
              sessionToken: token, requestId: op.requestId,
              journalId: op.source!.journalId, fromWakeDay: day,
              toWakeDay: op.toWakeDay!, expectedVersion: op.expectedVersion,
              mood: op.draft?.mood.wireValue, bedAtMs: bed, wakeAtMs: wake,
              clearTimes: op.clearTimes, consentVersion: op.consentVersion,
            )
          : await _journalGateway.upsertJournal(
              sessionToken: token, requestId: op.requestId, wakeDay: day,
              mood: op.draft!.mood.wireValue, bedAtMs: bed, wakeAtMs: wake,
              clearTimes: op.clearTimes, expectedVersion: op.expectedVersion,
              consentVersion: op.consentVersion,
            );
      if (stale()) return stopped;
      _loadSequence++;
      _loading = false;
      _pending.remove(day);
      _draftsByDay.remove(day);
      _conflictsByDay.remove(day);
      final current = _confirmedByDay[saved.wakeDay];
      if (op.cancelRequested) {
        // A matching day is not proof of identity. Only the response to the
        // original idempotency key may supply the ID used for compensation.
        if (current?.journalId == saved.journalId && current?.version == saved.version &&
            saved.version == 1 && saved.wakeDay == day) {
          _pending[day] = op;
          await _journalGateway.deleteJournal(
            sessionToken: token, requestId: op.cancelId!,
            journalId: saved.journalId, expectedVersion: saved.version,
          );
          if (stale()) return stopped;
          _pending.remove(day);
          _loadSequence++;
          _loading = false;
          if (_confirmedByDay[day]?.journalId == saved.journalId) {
            _confirmedByDay.remove(day);
          }
        }
        await _persistDrafts();
        return const JournalActionOutcome.success();
      }
      if (moving && _confirmedByDay[day]?.journalId == saved.journalId) {
        _confirmedByDay.remove(day);
      }
      final superseded = replay && _confirmedByDay.values.any((record) =>
          record.journalId == saved.journalId && record.version > saved.version);
      if (!superseded && (!replay || current == null ||
          (current.journalId == saved.journalId && current.version <= saved.version))) {
        _confirmedByDay[saved.wakeDay] = saved;
      }
      if (moving && !replay) _activeWakeDay = saved.wakeDay;
      await _persistDrafts();
      if (stale()) return stopped;
      if (!replay) unawaited(_notifyRecordsChanged());
      final label = BeijingDateTime.dateLabelFromDayKey(saved.wakeDay);
      return JournalActionOutcome.success(
        message: moving ? '已移动到$label。' : '已保存 $label 的晨记。',
        savedRecord: saved,
      );
    } on MochiApiError catch (err) {
      if (stale()) return stopped;
      if (!err.isSessionInvalid && (err.code == 'NETWORK_ERROR' ||
          (err.retryable && err.statusCode >= 500))) {
        return _deferred();
      }
      _pending.remove(day);
      if (op.cancelRequested) _draftsByDay.remove(day);
      await _persistDrafts();
      if (stale()) return stopped;
      if (op.cancelRequested && !err.isSessionInvalid) {
        return JournalActionOutcome.failure('原记录未能确认删除，已停止新增，请核对最新记录。', errorCode: err.code);
      }
      return _handleWriteApiError(
        requestToken: token, err: err, wakeDay: day,
        targetWakeDay: op.toWakeDay, sourceId: op.source?.journalId,
      );
    } catch (_) {
      if (stale()) return stopped;
      return _deferred();
    } finally {
      _saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  JournalActionOutcome _deferred() {
    _lastError = '晨记待同步，联网后可在「我的记录」重试。';
    return JournalActionOutcome.failure(_lastError, errorCode: 'PENDING_SYNC');
  }

  /// Cancel a creation whose reply was lost. Remember the user's intent
  /// before reconnecting. Never turn an absent record into a new PUT.
  Future<JournalActionOutcome> cancelPendingCreation(String day) async {
    final op = _pending[day];
    final account = _activeAccountId;
    if (_saving || _flushing || _frozen || account == null || op == null ||
        op.toWakeDay != null || op.expectedVersion != 0 || op.cancelRequested) {
      return _busy;
    }
    final epoch = _epoch;
    _pending[day] = op.withCancellation(_newId('jrndel'));
    notifyListeners();
    final persisted = await _persistDrafts();
    if (_isStale(epoch, account) || _frozen) {
      return const JournalActionOutcome.failure('账号或授权已变更。');
    }
    if (!persisted) {
      return const JournalActionOutcome.failure(
        '本次已停止新增，取消请求未能写入本机。请勿重启，恢复存储后重试。',
        errorCode: 'LOCAL_STORAGE_ERROR',
      );
    }
    await flushPendingQueue();
    if (_isStale(epoch, account)) {
      return const JournalActionOutcome.failure('账号或授权已变更。');
    }
    if (_pending.containsKey(day)) {
      return const JournalActionOutcome.failure('已停止新增，待联网核实删除。', errorCode: 'PENDING_SYNC');
    }
    return const JournalActionOutcome.success(
      message: '本机已停止重试新增，请在「我的记录」核对服务端最新记录。',
    );
  }

  Future<void> flushPendingQueue() async {
    final account = _activeAccountId;
    if (_disposed || _saving || _flushing || account == null ||
        _pending.isEmpty || _frozen || _expired ||
        !_authController.state.canPersistRecovery) {
      return;
    }
    _flushing = true;
    final epoch = _epoch;
    try {
      final refreshed = await _authController.refreshMe();
      if (!refreshed.ok || _isStale(epoch, account) || _frozen) return;
      await loadRecentSevenDays();
      if (_lastError != null || _loading || _isStale(epoch, account)) return;
      for (final op in pendingWrites) {
        if (_isStale(epoch, account) || _frozen || _expired) return;
        final day = op.wakeDay;
        if (!isJournalDayWithinRecent7Days(day, todayDayKey) ||
            !isJournalDayWithinRecent7Days(op.displayDay, todayDayKey)) {
          _pending.remove(day);
          if (op.cancelRequested) _draftsByDay.remove(day);
          _lastError = '晨记已超出近 7 日，已停止同步。';
          await _persistDrafts();
          continue;
        }
        // PUT is keyed by day. A deleted and recreated record may also be v1.
        final current = _confirmedByDay[day];
        if (op.cancelRequested && (current == null || current.version != 1 ||
            current.mood != op.preview.mood || current.bedAtMs != op.preview.bedAtMs ||
            current.wakeAtMs != op.preview.wakeAtMs)) {
          // No matching v1 candidate. Do not create, delete or overwrite anything.
          _pending.remove(day);
          _draftsByDay.remove(day);
          await _persistDrafts();
          continue;
        }
        final original = op.draft?.targetJournalId ?? op.source?.journalId;
        if (op.toWakeDay == null && original != null && current?.journalId != original) {
          _pending.remove(day);
          _lastError = '原晨记已被删除或移走，请核对最新记录。';
          _conflictsByDay[day] = JournalConflictState(
            kind: JournalConflictKind.recordDeleted,
            wakeDay: day, message: _lastError!,
          );
          await _persistDrafts();
          continue;
        }
        final result = await _submit(op, replay: true);
        if (_isStale(epoch, account) || _frozen ||
            result.requiresLogin || result.requiresConsent ||
            result.errorCode == 'PENDING_SYNC') {
          return;
        }
      }
      if (!_isStale(epoch, account)) {
        await _notifyRecordsChanged();
        if (!_isStale(epoch, account)) await loadRecentSevenDays();
      }
    } finally {
      _flushing = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Deletes a confirmed journal (allowed even when `saveEnabled == false` or >7 days).
  /// Never revokes `star_trophy`.
  Future<JournalActionOutcome> deleteJournal(JournalSummaryModel item) async {
    if (_saving || _flushing || pendingForDay(item.wakeDay) != null) return _busy;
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
      _forgetDeleted(item);
      await _persistDrafts();
      if (_isStale(capturedEpoch, capturedAccountId)) return const JournalActionOutcome.failure('账号已切换。');
      await _notifyRecordsChanged();
      return const JournalActionOutcome.success(
        message: '已删除该条晨记（已获奖励不会被收回）。',
      );
    } on MochiApiError catch (err) {
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const JournalActionOutcome.failure('账号已切换。');
      }
      if (err.code == 'RECORD_NOT_FOUND' || err.code == 'RECORD_ALREADY_DELETED') {
        _forgetDeleted(item);
        await _persistDrafts();
        if (_isStale(capturedEpoch, capturedAccountId)) return const JournalActionOutcome.failure('账号已切换。');
        unawaited(_notifyRecordsChanged());
        return const JournalActionOutcome.success(message: '该晨记已处于删除状态。');
      }
      return _handleWriteApiError(
        requestToken: token,
        err: err,
        wakeDay: item.wakeDay,
        targetWakeDay: null,
        sourceId: item.journalId,
        deleting: true,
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

  void _forgetDeleted(JournalSummaryModel item) {
    _loadSequence++;
    _loading = false;
    final day = item.wakeDay;
    if (_confirmedByDay[day]?.journalId == item.journalId) {
      _confirmedByDay.remove(day);
      _conflictsByDay.remove(day);
    }
    if (_draftsByDay[day]?.targetJournalId == item.journalId) {
      _draftsByDay.remove(day);
    }
  }

  // Conflict details are applied on receipt. A newer refresh may already have
  // replaced them when the user dismisses the conflict.
  Future<void> resolveConflictUseServerLatest(String wakeDay) async {
    if (_saving || _flushing || pendingForDay(wakeDay) != null ||
        _conflictsByDay.remove(wakeDay) == null) {
      return;
    }
    _draftsByDay.remove(wakeDay);
    _lastError = null;
    final epoch = _epoch;
    await _persistDrafts();
    if (_disposed || _epoch != epoch) return;
    notifyListeners();
    unawaited(loadRecentSevenDays());
  }

  bool canRetryConflict(String wakeDay) {
    final conflict = _conflictsByDay[wakeDay];
    final current = conflict?.currentServerRecord;
    final confirmed = _confirmedByDay[wakeDay];
    final draft = _draftsByDay[wakeDay];
    final target = conflict?.targetWakeDay;
    return !_disposed && !_saving && !_flushing && !_frozen && !_expired &&
        _authController.state.canPersistRecovery &&
        _authController.state.accountId == _activeAccountId &&
        conflict != null && !conflict.deleting &&
        conflict.kind == JournalConflictKind.versionConflict &&
        current != null && current.wakeDay == wakeDay &&
        current.journalId.isNotEmpty && current.version > 0 &&
        confirmed?.journalId == current.journalId && confirmed?.version == current.version &&
        (draft?.targetJournalId == null || draft!.targetJournalId == current.journalId) &&
        isJournalDayWithinRecent7Days(wakeDay, todayDayKey) &&
        pendingForDay(wakeDay) == null &&
        (target == null
            ? draft != null
            : isJournalDayWithinRecent7Days(target, todayDayKey) &&
                pendingForDay(target) == null);
  }

  /// Rebase only the operation the user reviewed, including its move target.
  Future<JournalActionOutcome> retryDraftWithLatestServerVersion(
    String wakeDay,
  ) async {
    if (!canRetryConflict(wakeDay)) {
      return const JournalActionOutcome.failure('原晨记或授权已变更，请刷新后核对。');
    }
    final conflict = _conflictsByDay[wakeDay]!;
    final current = conflict.currentServerRecord!;
    final draft = _draftsByDay[wakeDay];
    if (draft != null) {
      _draftsByDay[wakeDay] = draft.copyWith(
        baseVersion: current.version,
        targetJournalId: current.journalId,
        updatedAtMs: _clock.nowUtc().millisecondsSinceEpoch,
      );
    }
    // _submit persists the reviewed draft and immutable request together.
    final target = conflict.targetWakeDay;
    if (target != null) return moveJournal(source: current, toWakeDay: target);
    return saveDraftForDay(wakeDay);
  }

  Future<JournalActionOutcome> _handleWriteApiError({
    required String requestToken,
    required MochiApiError err,
    required String wakeDay,
    required String? targetWakeDay,
    required String? sourceId,
    bool deleting = false,
  }) async {
    if (err.isSessionInvalid) {
      if (!await _authController.handleExternalSessionInvalid(requestToken)) {
        return const JournalActionOutcome.failure('登录状态已变更，旧错误已丢弃。');
      }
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
      _loadSequence++;
      _loading = false;
      final changedIdentity = current == null || current.wakeDay != wakeDay ||
          (sourceId != null && current.journalId != sourceId);
      if (changedIdentity && _confirmedByDay[wakeDay]?.journalId == sourceId) {
        _confirmedByDay.remove(wakeDay);
      }
      if (current != null) {
        final cached = _confirmedByDay[current.wakeDay];
        if (cached == null || (cached.journalId == current.journalId &&
            cached.version <= current.version)) {
          _confirmedByDay[current.wakeDay] = current;
        }
      }
      final msg = changedIdentity
          ? '原晨记已被移走或替换，请刷新后核对。'
          : deleting
              ? '这条晨记已更新，未删除，请核对最新内容。'
              : '这条晨记在别处已更新，请核对最新内容后决定是否重试。';
      final conflict = JournalConflictState(
        kind: changedIdentity
            ? JournalConflictKind.recordDeleted
            : JournalConflictKind.versionConflict,
        deleting: deleting,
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
      _loadSequence++;
      _loading = false;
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
    if (err.code == 'RECORD_ALREADY_DELETED' || err.code == 'RECORD_NOT_FOUND') {
      _loadSequence++;
      _loading = false;
      if (_confirmedByDay[wakeDay]?.journalId == sourceId) {
        _confirmedByDay.remove(wakeDay);
      }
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

    final friendly = targetWakeDay != null && err.message.contains('must match wakeDay')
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
    _pending.clear();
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
        final auth = _authController.state;
        if (_frozen || (decoded.containsKey('_account') && decoded['_account'] != accountId) ||
            (decoded['_consentVersion'] != null &&
            (!auth.saveEnabled || decoded['_consentVersion'] != auth.consentVersion))) {
          unawaited(_clearPersistedDrafts(accountId));
          return;
        }
        final operations = decoded['_submitted'];
        if (operations is List && auth.canPersistRecovery && decoded['_account'] == accountId) {
          for (final value in operations) {
            final op = PendingJournalWrite.tryParse(value);
            if (op == null || op.consentVersion != auth.consentVersion ||
                pendingForDay(op.wakeDay) != null || pendingForDay(op.displayDay) != null) {
              continue;
            }
            _pending[op.wakeDay] = op;
            if (op.source != null) _confirmedByDay[op.wakeDay] = op.source!;
          }
        }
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

  Future<bool> _persistDrafts({PendingJournalWrite? adding}) async {
    final accountId = _activeAccountId;
    if (accountId == null || accountId.isEmpty ||
        accountId != _authController.state.accountId) {
      return false;
    }
    final auth = _authController.state;
    final payload = <String, Object?>{
      '_account': accountId,
      if (auth.saveEnabled) '_consentVersion': auth.consentVersion,
      '_submitted': [
        for (final op in _pending.values) op.toJson(),
        if (adding != null) adding.toJson(),
      ],
      for (final entry in _draftsByDay.entries) entry.key: entry.value.toJson(),
    };
    try {
      await _store.writeString(draftsKeyForAccount(accountId), jsonEncode(payload));
      return true;
    } catch (_) {
      return false;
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
    _recordsSyncController?.removeListener(_onRecordsChanged);
    _disposed = true;
    super.dispose();
  }
}
