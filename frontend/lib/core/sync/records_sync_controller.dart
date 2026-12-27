import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../audio/sleep_audio_models.dart';
import '../auth/auth_controller.dart';
import '../auth/auth_models.dart';
import '../auth/mochi_sha256.dart';
import '../session/session_auth_state.dart';
import '../storage/local_kv_store.dart';
import '../time/beijing_clock.dart';
import '../../features/workout/workout_models.dart';
import 'mochi_records_gateway.dart';
import 'records_models.dart';

/// Central offline-safe sync queue, confirmed-snapshot cache, E04 revocation
/// freezer, E05 tombstone guard, A03 result saver, and wardrobe equipper (APP-12).
class RecordsSyncController extends ChangeNotifier {
  RecordsSyncController({
    required this._clock,
    required this._store,
    required this._authController,
    required this._gateway,
  });

  static String queueKeyForAccount(String accountId) =>
      'mochi_sync_queue_v1:$accountId';
  static String cacheKeyForAccount(String accountId) =>
      'mochi_sync_cache_v1:$accountId';

  final AppClock _clock;
  final LocalKeyValueStore _store;
  final AuthController _authController;
  final MochiRecordsGateway _gateway;

  int _epoch = 0;
  Future<void> _storageTail = Future<void>.value();
  bool _disposed = false;
  String? _activeAccountId;

  // Pending queue (strictly isolated from confirmed snapshots & stats).
  bool _revocationFrozen = false;
  String? _revocationErrorMessage;
  // A timed-out PUT may already be committed. Replay it with the same payload.
  PendingRevocation? _revocationAttempt;
  final List<PendingWorkoutSyncItem> _pendingWorkouts =
      <PendingWorkoutSyncItem>[];
  final List<PendingSleepSyncItem> _pendingSessions = <PendingSleepSyncItem>[];

  // An item exists in memory before its first durable write. Never send it
  // from a concurrent flush. Track active POSTs so DELETE cannot overtake one.
  final _writing = <String>{};
  final _posting = <String, Future<SyncActionOutcome>>{};
  int _dashboardGeneration = 0;

  // Tombstone guard so late POST responses can NEVER resurrect deleted records (E05).
  final Set<String> _deletedWorkoutIds = <String>{};
  final Set<String> _deletedSessionIds = <String>{};
  final _deletingWorkouts = <String, Completer<void>>{};
  final _deletingSessions = <String, Completer<void>>{};

  // Track single-result status on 06 Result Page (A03 / normal).
  final Set<String> _confirmedWorkoutIds = <String>{};
  final Map<String, String> _workoutRequestIds = <String, String>{};
  final Set<String> _a03LimitBlockedWorkoutIds = <String>{};

  // Confirmed read-only snapshots from server.
  HomeSummaryModel? _homeSummary;
  WeeklyWorkoutsModel? _weeklyWorkouts;
  WorkoutCountSummary? _workoutCountSummary;
  int _recentSevenDayJournalCount = 0;
  final List<WorkoutHistoryItemModel> _historyWorkouts =
      <WorkoutHistoryItemModel>[];
  String? _workoutsNextCursor;
  bool _workoutsHasMore = false;
  final List<SleepHistoryItemModel> _historySessions =
      <SleepHistoryItemModel>[];
  String? _sessionsNextCursor;
  bool _sessionsHasMore = false;
  final List<JournalSummaryModel> _historyJournals = <JournalSummaryModel>[];
  String? _journalsNextCursor;
  bool _journalsHasMore = false;

  bool _loadingDashboard = false;
  bool _loadingHistory = false;
  bool _flushing = false;
  bool _equippingOutfit = false;
  String? _lastDashboardError;
  String? _lastHistoryError;

  // Read-only getters.
  bool get isApiConfigured => _gateway.config.isConfigured;
  bool get revocationFrozen => _revocationFrozen;
  String? get revocationErrorMessage => _revocationErrorMessage;
  List<PendingWorkoutSyncItem> get pendingWorkouts =>
      List<PendingWorkoutSyncItem>.unmodifiable(_pendingWorkouts);
  List<PendingSleepSyncItem> get pendingSessions =>
      List<PendingSleepSyncItem>.unmodifiable(_pendingSessions);
  int get totalPendingCount =>
      _pendingWorkouts.length + _pendingSessions.length;
  bool get hasPendingWorkouts => _pendingWorkouts.isNotEmpty;
  bool get hasPendingRecords => totalPendingCount > 0;

  HomeSummaryModel? get homeSummary => _homeSummary;
  WeeklyWorkoutsModel? get weeklyWorkouts => _weeklyWorkouts;
  WorkoutCountSummary? get workoutCountSummary => _workoutCountSummary;
  int get recentSevenDayJournalCount => _recentSevenDayJournalCount;

  List<WorkoutHistoryItemModel> get historyWorkouts =>
      List<WorkoutHistoryItemModel>.unmodifiable(_historyWorkouts);
  bool get workoutsHasMore => _workoutsHasMore;
  List<SleepHistoryItemModel> get historySessions =>
      List<SleepHistoryItemModel>.unmodifiable(_historySessions);
  bool get sessionsHasMore => _sessionsHasMore;
  List<JournalSummaryModel> get historyJournals =>
      List<JournalSummaryModel>.unmodifiable(_historyJournals);
  bool get journalsHasMore => _journalsHasMore;

  bool get loadingDashboard => _loadingDashboard;
  bool get loadingHistory => _loadingHistory;
  bool get flushing => _flushing;
  bool get equippingOutfit => _equippingOutfit;
  String? get lastDashboardError => _lastDashboardError;
  String? get lastHistoryError => _lastHistoryError;

  bool isWorkoutConfirmed(String workoutId) =>
      _confirmedWorkoutIds.contains(workoutId);

  bool isWorkoutPending(String workoutId) =>
      _pendingWorkouts.any((item) => item.workoutId == workoutId);

  bool isWorkoutA03Blocked(String workoutId) =>
      _a03LimitBlockedWorkoutIds.contains(workoutId);

  PendingWorkoutSyncItem? pendingWorkoutById(String workoutId) {
    for (final item in _pendingWorkouts) {
      if (item.workoutId == workoutId) {
        return item;
      }
    }
    return null;
  }

  int pendingWorkoutsCountForDay(String dayKey) =>
      _pendingWorkouts
          .where((item) => !item.cancelRequested && item.activityDay == dayKey)
          .length;

  List<PendingWorkoutSyncItem> pendingWorkoutsForDay(String dayKey) =>
      _pendingWorkouts
          .where((item) => !item.cancelRequested && item.activityDay == dayKey)
          .toList(growable: false);

  /// Handles auth lifecycle transitions from `AuthController`.
  /// Strictly preserves `shouldBackfillGuestHistory == false` (SSOT §3.4 / G0 §2.5).
  Future<void> handleAuthTransition(AuthTransitionEvent event) async {
    if (_disposed) return;

    // A switch dispatches A -> guest (purge), then guest -> B (hydrate).
    final installingAccount =
        event.reason == AuthTransitionReason.switchedAccount &&
        event.nextState.isActiveAccount;
    switch (installingAccount ? AuthTransitionReason.loggedIn : event.reason) {
      case AuthTransitionReason.restored:
      case AuthTransitionReason.loggedIn:
        final nextAccountId = event.nextState.accountId;
        if (nextAccountId != null && nextAccountId.isNotEmpty) {
          if (_activeAccountId != nextAccountId) {
            _epoch += 1;
            _resetInMemoryState();
            _activeAccountId = nextAccountId;
            _hydrateAccountState(nextAccountId);
          }
          await _reconcileConsent(event.nextState);
          if (_disposed || _activeAccountId != nextAccountId) return;
          notifyListeners();
          unawaited(refreshAllConfirmed());
        }
        break;
      case AuthTransitionReason.switchedAccount:
      case AuthTransitionReason.loggedOut:
      case AuthTransitionReason.passwordRevoked:
      case AuthTransitionReason.deletionRequested:
      case AuthTransitionReason.sessionExpired:
        final exitedAccountId = _activeAccountId ?? event.previousState.accountId;
        _epoch += 1;
        _resetInMemoryState();
        _activeAccountId = null;
        if (exitedAccountId != null && exitedAccountId.isNotEmpty) {
          await _clearPersistedAccountState(exitedAccountId);
        }
        notifyListeners();
        break;
      case AuthTransitionReason.consentUpdated:
      case AuthTransitionReason.profileRefreshed:
        await _reconcileConsent(event.nextState);
        if (!_disposed) notifyListeners();
        break;
    }
  }

  /// Hydrates persisted queue/cache for the currently logged-in account on boot.
  Future<void> initializeForCurrentSession() async {
    final auth = _authController.state;
    if (!auth.isActiveAccount) {
      return;
    }
    final accountId = auth.accountId!;
    if (_activeAccountId != accountId) {
      _epoch += 1;
      _resetInMemoryState();
      _activeAccountId = accountId;
      _hydrateAccountState(accountId);
      await _reconcileConsent(auth);
      if (_disposed || _activeAccountId != accountId) return;
      notifyListeners();
    }
    if (auth.isLoggedIn && _gateway.config.isConfigured) {
      await refreshAllConfirmed();
    }
  }

  /// A profile refresh or a new login can confirm a revocation by another
  /// device. Never rebind a previously queued record to a newer consent.
  Future<void> _reconcileConsent(SessionAuthState state) async {
    if (_activeAccountId == null || _activeAccountId != state.accountId) return;
    final count = totalPendingCount;
    final wasFrozen = _revocationFrozen;
    _pendingWorkouts.removeWhere(
      (e) => !state.saveEnabled || e.consentVersion != state.consentVersion,
    );
    _pendingSessions.removeWhere(
      (e) => !state.saveEnabled || e.consentVersion != state.consentVersion,
    );
    if (!state.saveEnabled) {
      _revocationFrozen = false;
      _revocationErrorMessage = null;
      _revocationAttempt = null;
    }
    if (wasFrozen != _revocationFrozen || count != totalPendingCount) {
      await _persistQueueState();
    }
  }

  /// E04 / D3: Freezes the pending queue & stops all business uploads BEFORE
  /// requesting `PUT /api/v1/me/consent(saveEnabled=false)`.
  /// On failure, stays frozen so ONLY retrying revocation is allowed.
  Future<AuthActionOutcome> revokeSaveConsentWithFreeze() async {
    final auth = _authController.state;
    if (!auth.isActiveAccount || _activeAccountId != auth.accountId) {
      return const AuthActionOutcome.failure('请先登录后再调整保存授权。');
    }
    if (!auth.saveEnabled) {
      // A confirmed PUT may have failed to persist the session snapshot.
      // Keep uploads frozen until a fresh, persisted profile confirms closure.
      if (_revocationFrozen) {
        final refreshed = await _authController.refreshMe();
        if (!refreshed.ok) return refreshed;
        if (_disposed || _activeAccountId != auth.accountId ||
            _authController.state.saveEnabled || _revocationFrozen) {
          return const AuthActionOutcome.failure('授权状态已变更，请重新确认。');
        }
        return const AuthActionOutcome.success('个人记录保存已关闭。');
      }
      await _reconcileConsent(auth);
      return const AuthActionOutcome.success('个人记录保存已关闭。');
    }

    final epoch = _epoch;
    final accountId = _activeAccountId!;
    final policy = _authController.activePolicyVersion;
    if (_revocationAttempt?.consentVersion != auth.consentVersion ||
        _revocationAttempt?.policyVersion != policy) {
      _revocationAttempt = PendingRevocation(
        requestId: MochiAuthCrypto.generateRequestId(
          'consent',
          timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
        ),
        consentVersion: auth.consentVersion,
        policyVersion: policy,
      );
    }
    final attempt = _revocationAttempt!;
    _revocationFrozen = true;
    _revocationErrorMessage = null;
    // Freeze dependent journal edits before awaiting disk or network I/O.
    notifyListeners();
    if (!await _persistQueueState() && !_isStale(epoch, accountId)) {
      // Never leave an unfrozen queue available to a future controller.
      _pendingWorkouts.clear();
      _pendingSessions.clear();
      final saved = await _authController.backUpRevocation(attempt);
      await _storeInOrder(() => _store.remove(queueKeyForAccount(accountId)));
      if (!saved && !_isStale(epoch, accountId)) {
        _revocationErrorMessage =
            '本机存储失败，本次已停止上传，未能持久保存撤回请求。请勿重启，恢复存储后重试撤回。';
        notifyListeners();
        return AuthActionOutcome.failure(
          _revocationErrorMessage,
          errorCode: 'LOCAL_STORAGE_ERROR',
        );
      }
    }
    if (_isStale(epoch, accountId) ||
        _revocationAttempt != attempt ||
        _authController.state.consentVersion != attempt.consentVersion) {
      return const AuthActionOutcome.failure('登录或授权状态已变更，本次操作已停止。');
    }
    notifyListeners();

    final outcome = await _authController.updateSaveConsent(
      saveEnabled: false,
      requestId: attempt.requestId,
      policyVersion: attempt.policyVersion,
    );
    if (_isStale(epoch, accountId) || _revocationAttempt != attempt) {
      return outcome;
    }
    if (outcome.ok) {
      await _reconcileConsent(_authController.state);
      if (!_disposed) notifyListeners();
      return outcome;
    }
    if (outcome.errorCode == 'SESSION_INVALID') {
      // AuthController transition hook already cleared local account state.
      return outcome;
    }

    // Revocation failed: NEVER unfreeze business uploads, NEVER mutate saveEnabled!
    _revocationFrozen = true;
    _revocationErrorMessage =
        outcome.message ?? '撤回保存授权失败，请重试撤回后再继续操作。';
    await _persistQueueState();
    notifyListeners();
    return outcome;
  }

  /// Submits the current finished workout from 06 Result Page (supports A03 exception).
  /// Strictly reuses `workoutId` and `requestId` on retries.
  Future<SyncActionOutcome> submitWorkoutResult(
    WorkoutResult result, {
    required bool useA03Exception,
  }) async {
    if (!result.isQualified) {
      return const SyncActionOutcome.failure(
        '本次运动未满 5 分钟，不计入打卡。',
        status: RecordSyncStatus.notSaved,
      );
    }
    final auth = _authController.state;
    final token = _authController.sessionToken;
    final accountId = auth.accountId;
    if (!auth.isActiveAccount ||
        _sessionExpired ||
        token == null ||
        token.isEmpty ||
        accountId == null) {
      return const SyncActionOutcome.failure(
        '请先登录后保存本次记录。',
        status: RecordSyncStatus.notSaved,
      );
    }
    if (_revocationFrozen) {
      return const SyncActionOutcome.failure(
        '正在撤回保存授权，队列已冻结，请先完成或重试撤回授权。',
        errorCode: 'CONSENT_DISABLED',
        status: RecordSyncStatus.rejected,
      );
    }
    if (!auth.saveEnabled) {
      return const SyncActionOutcome.failure(
        '当前账号未开启「个人记录保存」，开启后可保存本次记录。',
        errorCode: 'CONSENT_DISABLED',
        status: RecordSyncStatus.notSaved,
      );
    }
    if (_confirmedWorkoutIds.contains(result.sessionId)) {
      return const SyncActionOutcome.success(
        message: '本次记录已确认保存。',
      );
    }
    if (_deletedWorkoutIds.contains(result.sessionId)) {
      return const SyncActionOutcome.failure(
        '该记录已被删除，不会重新恢复。',
        errorCode: 'RECORD_ALREADY_DELETED',
        status: RecordSyncStatus.rejected,
      );
    }
    if (_a03LimitBlockedWorkoutIds.contains(result.sessionId)) {
      return const SyncActionOutcome.failure(
        '本登录会话的单条补存额度已用完，本次记录未保存。',
        errorCode: 'CONSENT_DISABLED',
        status: RecordSyncStatus.rejected,
        a03LimitExceeded: true,
      );
    }

    _ensureActiveAccount(accountId);

    var item = pendingWorkoutById(result.sessionId);
    if (item == null) {
      final requestId = _workoutRequestIds.putIfAbsent(
        result.sessionId,
        () => MochiAuthCrypto.generateRequestId(
          'wk',
          timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
        ),
      );
      final sourceEntry = useA03Exception
          ? WorkoutSourceEntry.a03ResultException
          : WorkoutSourceEntry.normal;
      item = PendingWorkoutSyncItem(
        requestId: requestId,
        workoutId: result.sessionId,
        type: result.spec.type.id,
        startAtMs: result.startedAtUtc.toUtc().millisecondsSinceEpoch,
        endedAtMs: result.endedAtUtc.toUtc().millisecondsSinceEpoch,
        totalSec: result.plannedSeconds,
        seconds: result.elapsedSeconds,
        endReason: result.endReason.wireValue,
        consentVersion: auth.consentVersion,
        sourceEntry: sourceEntry.wireValue,
        enqueuedAtMs: _clock.nowUtc().millisecondsSinceEpoch,
      );
      _pendingWorkouts.insert(0, item);
      _writing.add(item.requestId);
      final saved = await _persistQueueState();
      _writing.remove(item.requestId);
      if (!saved) {
        _pendingWorkouts.remove(item);
        await _persistQueueState();
        if (!_disposed) notifyListeners();
        return const SyncActionOutcome.failure(
          '本机存储失败，运动结果未保存，请检查存储空间后重试。',
          status: RecordSyncStatus.notSaved,
        );
      }
      if (!_disposed) notifyListeners();
    }

    return _uploadPendingWorkout(item);
  }

  /// Automatically enqueues a save-eligible workout started while authorized.
  Future<SyncActionOutcome> enqueueAuthorizedWorkout(WorkoutResult result) async {
    final auth = _authController.state;
    if (!result.isQualified ||
        !result.saveEligibleAtStart ||
        !auth.canPersistRecovery ||
        _revocationFrozen) {
      return const SyncActionOutcome.failure(
        '未满足保存条件',
        status: RecordSyncStatus.notSaved,
      );
    }
    return submitWorkoutResult(result, useA03Exception: false);
  }

  /// Silently enqueues and tries syncing a save-eligible sleep audio session (>= 300s).
  /// Never pops login/award/journal dialogs per SSOT.
  Future<SyncActionOutcome> enqueueQualifiedSleepSession(
    SleepSessionResult result,
  ) async {
    final auth = _authController.state;
    final token = _authController.sessionToken;
    final accountId = auth.accountId;
    if (!result.isQualified ||
        !result.saveEligible ||
        _sessionExpired ||
        !auth.canPersistRecovery ||
        token == null ||
        token.isEmpty ||
        accountId == null ||
        _revocationFrozen) {
      return const SyncActionOutcome.failure(
        '当前助眠会话不保存',
        status: RecordSyncStatus.notSaved,
      );
    }
    if (_deletedSessionIds.contains(result.sessionId)) {
      return const SyncActionOutcome.failure(
        '该助眠记录已删除',
        errorCode: 'RECORD_ALREADY_DELETED',
        status: RecordSyncStatus.rejected,
      );
    }

    _ensureActiveAccount(accountId);
    if (_pendingSessions.any((e) => e.sessionId == result.sessionId)) {
      return retryPendingSleepSession(result.sessionId);
    }

    final item = PendingSleepSyncItem(
      requestId: MochiAuthCrypto.generateRequestId(
        'slp',
        timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
      ),
      sessionId: result.sessionId,
      trackId: result.trackId,
      startAtMs: result.startAtMs,
      endedAtMs: result.endedAtMs,
      totalSec: result.totalSec,
      seconds: result.seconds,
      interrupted: result.interrupted,
      endReason: result.endReason.wireValue,
      consentVersion: auth.consentVersion,
      enqueuedAtMs: _clock.nowUtc().millisecondsSinceEpoch,
    );
    _pendingSessions.insert(0, item);
    _writing.add(item.requestId);
    final saved = await _persistQueueState();
    _writing.remove(item.requestId);
    if (!saved) {
      _pendingSessions.remove(item);
      await _persistQueueState();
      if (!_disposed) notifyListeners();
      return const SyncActionOutcome.failure(
        '本机存储失败，助眠记录未保存。',
        status: RecordSyncStatus.notSaved,
      );
    }
    if (!_disposed) notifyListeners();
    return _uploadPendingSleepSession(item);
  }

  /// Retries uploading a single pending workout item (blocked while frozen).
  Future<SyncActionOutcome> retryPendingWorkout(String workoutId) async {
    if (_revocationFrozen) {
      return const SyncActionOutcome.failure(
        '队列已冻结，请先完成撤回保存授权。',
        errorCode: 'CONSENT_DISABLED',
        status: RecordSyncStatus.rejected,
      );
    }
    final item = pendingWorkoutById(workoutId);
    if (item == null) {
      return const SyncActionOutcome.failure('未找到该待同步运动记录。');
    }
    return _uploadPendingWorkout(item);
  }

  /// Retries uploading a single pending sleep session item (blocked while frozen).
  Future<SyncActionOutcome> retryPendingSleepSession(String sessionId) async {
    if (_revocationFrozen) {
      return const SyncActionOutcome.failure(
        '队列已冻结，请先完成撤回保存授权。',
        errorCode: 'CONSENT_DISABLED',
        status: RecordSyncStatus.rejected,
      );
    }
    PendingSleepSyncItem? item;
    for (final entry in _pendingSessions) {
      if (entry.sessionId == sessionId) {
        item = entry;
        break;
      }
    }
    if (item == null) {
      return const SyncActionOutcome.failure('未找到该待同步助眠记录。');
    }
    if (item.blockedPermanent) {
      return SyncActionOutcome.failure(
        item.lastErrorMessage ?? '该记录无法继续同步。',
        errorCode: item.lastErrorCode,
        status: RecordSyncStatus.rejected,
      );
    }
    return _uploadPendingSleepSession(item);
  }

  /// Retries all retryable pending records sequentially when authorized & unfrozen.
  Future<void> flushPendingQueue() async {
    final auth = _authController.state;
    if (_flushing ||
        _sessionExpired ||
        _revocationFrozen ||
        !auth.canPersistRecovery ||
        !_gateway.config.isConfigured) {
      return;
    }
    final epoch = _epoch;
    _flushing = true;
    notifyListeners();
    try {
      // Both lists are newest first. Merge their snapshots from the oldest
      // end, without picking up new writes or a new login during a retry.
      final workouts = [..._pendingWorkouts];
      final sessions = [..._pendingSessions];
      while (workouts.isNotEmpty || sessions.isNotEmpty) {
        if (_disposed || epoch != _epoch || _revocationFrozen ||
            _sessionExpired || !_authController.state.canPersistRecovery) {
          break;
        }
        if (sessions.isEmpty || (workouts.isNotEmpty &&
            workouts.last.enqueuedAtMs <= sessions.last.enqueuedAtMs)) {
          final item = workouts.removeLast();
          if (!item.blockedPermanent) await _uploadPendingWorkout(item);
        } else {
          final item = sessions.removeLast();
          if (!item.blockedPermanent) await _uploadPendingSleepSession(item);
        }
      }
    } finally {
      if (!_disposed && epoch == _epoch) {
        _flushing = false;
        notifyListeners();
      }
    }
  }

  Future<SyncActionOutcome> discardPendingWorkout(
    String workoutId, {
    String? requestId,
  }) async {
    final index = _pendingWorkouts.indexWhere((item) =>
        item.workoutId == workoutId &&
        (requestId == null || requestId == item.requestId));
    if (index < 0 || _revocationFrozen || _disposed) return _itemChanged;
    final item = _pendingWorkouts[index];
    if (item.cancelRequested) return _uploadPendingWorkout(item);
    if (item.blockedPermanent ||
        _neverSent(item.requestId, item.attemptCount, item.lastErrorCode)) {
      _pendingWorkouts.removeAt(index);
      return _discardUnsent(onFailure: () {
        if (_authController.state.consentVersion == item.consentVersion &&
            !_pendingWorkouts.any((e) => e.workoutId == item.workoutId)) {
          _pendingWorkouts.insert(0, item.copyWith(
            blockedPermanent: true,
            lastErrorMessage: '本机移除失败，请恢复存储后再次放弃。',
          ));
        }
      });
    }
    final cancelled = item.copyWith(
      cancelRequestId: _deleteRequestId(workout: true),
      clearError: true,
    );
    _pendingWorkouts[index] = cancelled;
    notifyListeners();
    return _uploadPendingWorkout(cancelled);
  }

  Future<SyncActionOutcome> discardPendingSleepSession(
    String sessionId, {
    String? requestId,
  }) async {
    final index = _pendingSessions.indexWhere((item) =>
        item.sessionId == sessionId &&
        (requestId == null || requestId == item.requestId));
    if (index < 0 || _revocationFrozen || _disposed) return _itemChanged;
    final item = _pendingSessions[index];
    if (item.cancelRequested) return _uploadPendingSleepSession(item);
    if (item.blockedPermanent ||
        _neverSent(item.requestId, item.attemptCount, item.lastErrorCode)) {
      _pendingSessions.removeAt(index);
      return _discardUnsent(onFailure: () {
        if (_authController.state.consentVersion == item.consentVersion &&
            !_pendingSessions.any((e) => e.sessionId == item.sessionId)) {
          _pendingSessions.insert(0, item.copyWith(
            blockedPermanent: true,
            lastErrorMessage: '本机移除失败，请恢复存储后再次放弃。',
          ));
        }
      });
    }
    final cancelled = item.copyWith(
      cancelRequestId: _deleteRequestId(workout: false),
      clearError: true,
    );
    _pendingSessions[index] = cancelled;
    notifyListeners();
    return _uploadPendingSleepSession(cancelled);
  }

  bool _neverSent(String requestId, int attempts, String? lastError) =>
      _writing.contains(requestId) ||
      (attempts == 1 && lastError == 'AUTH_CHANNEL_DISABLED' &&
          !_posting.containsKey(requestId));

  static const _deletionPending = SyncActionOutcome.pending(
    message: '正在核实删除，请稍后核对。',
  );

  static const _itemChanged = SyncActionOutcome.failure(
    '账号、授权或记录状态已变更，请核对最新记录。',
    status: RecordSyncStatus.notSaved,
  );
  static const _cancelStorageError = SyncActionOutcome.failure(
    '已停止新增，取消请求未能写入本机。请勿重启，恢复存储后重试。',
    errorCode: 'LOCAL_STORAGE_ERROR',
  );

  Future<SyncActionOutcome> _discardUnsent({void Function()? onFailure}) async {
    final epoch = _epoch;
    final saved = await _persistQueueState();
    if (_disposed || epoch != _epoch || _revocationFrozen) return _itemChanged;
    if (!saved && _authController.state.canPersistRecovery) onFailure?.call();
    notifyListeners();
    return saved
        ? const SyncActionOutcome.success(message: '已从待同步队列移除。')
        : _cancelStorageError;
  }

  // E05: persist the intent before waiting. A restart must resume the DELETE
  // with this same operation ID and must never retry the original POST.
  Future<SyncActionOutcome> _verifyCancellation({
    required String id,
    required bool workout,
    required String requestId,
    required String cancelId,
    required int consentVersion,
    required bool Function() current,
  }) async {
    final account = _activeAccountId;
    if (account == null || !current() || _revocationFrozen) return _itemChanged;
    final epoch = _epoch;
    final running = _posting[requestId];
    if (!await _persistQueueState()) return _cancelStorageError;
    final reply = await running;
    if (_isStale(epoch, account) || !current() || _revocationFrozen ||
        !_canSend(account, consentVersion)) {
      return _itemChanged;
    }
    if (_sessionExpired) return _pendingLogin;
    if (reply != null && _rejectedPost(reply.errorCode)) {
      // The request was definitively rejected while cancellation was pending.
      // In particular, a conflict may refer to someone else's earlier write.
      if (workout) {
        _pendingWorkouts.removeWhere((e) => e.cancelRequestId == cancelId);
      } else {
        _pendingSessions.removeWhere((e) => e.cancelRequestId == cancelId);
      }
      return _discardUnsent();
    }
    return _deleteActivity(id, workout: workout, cancelId: cancelId);
  }

  static bool _rejectedPost(String? code) =>
      code == 'QUALIFICATION_NOT_MET' ||
      code == 'VALIDATION_ERROR' ||
      code == 'IDEMPOTENCY_CONFLICT' ||
      code == 'ACCOUNT_DELETING';

  Future<SyncActionOutcome> _postOnce(
    String requestId,
    Future<SyncActionOutcome> Function() post,
  ) async {
    if (_writing.contains(requestId)) {
      return const SyncActionOutcome.pending(message: '正在写入本机，请稍后核对。');
    }
    final active = _posting[requestId];
    if (active != null) return active;
    final operation = _posting[requestId] = post();
    try {
      return await operation;
    } finally {
      if (_posting[requestId] == operation) _posting.remove(requestId);
    }
  }

  bool get _sessionExpired => _authController.state.isSessionExpiredAt(
    _clock.nowUtc().millisecondsSinceEpoch,
  );

  // Expiry during disk I/O pauses an already authorized item. Keep its
  // requestId so a later retry under the same account is idempotent.
  static const _pendingLogin = SyncActionOutcome.pending(
    message: '登录已过期，记录待同步，请重新登录后重试。',
    errorCode: 'SESSION_INVALID',
  );

  // A queue snapshot can outlive its login or consent during a disk write,
  // a preceding upload or a retry. Validate ownership just before HTTP.
  bool _canSend(String accountId, int consentVersion) {
    final auth = _authController.state;
    return !_disposed &&
        _activeAccountId == accountId &&
        auth.canPersistRecovery &&
        auth.consentVersion == consentVersion;
  }

  Future<SyncActionOutcome> _uploadPendingWorkout(
    PendingWorkoutSyncItem item,
  ) async {
    if (item.blockedPermanent) {
      return SyncActionOutcome.failure(
        item.lastErrorMessage ?? '该记录无法继续同步。',
        errorCode: item.lastErrorCode,
        status: RecordSyncStatus.rejected,
      );
    }
    if (item.cancelRequested) {
      return _verifyCancellation(
        id: item.workoutId,
        workout: true,
        requestId: item.requestId,
        cancelId: item.cancelRequestId!,
        consentVersion: item.consentVersion,
        current: () => _pendingWorkouts.contains(item),
      );
    }
    return _postOnce(item.requestId, () => _postWorkout(item));
  }

  Future<SyncActionOutcome> _postWorkout(
    PendingWorkoutSyncItem item,
  ) async {
    final token = _authController.sessionToken;
    final accountId = _authController.state.accountId;
    if (token == null || token.isEmpty || accountId == null) {
      return const SyncActionOutcome.failure(
        '登录状态无效，请重新登录。',
        errorCode: 'SESSION_INVALID',
      );
    }
    if (_revocationFrozen) {
      return const SyncActionOutcome.failure(
        '队列已冻结，请先完成撤回保存授权。',
        errorCode: 'CONSENT_DISABLED',
        status: RecordSyncStatus.rejected,
      );
    }
    final deleting = _deletingWorkouts[item.workoutId];
    if (deleting != null) {
      await deleting.future;
      if (_disposed || _activeAccountId != accountId) return _itemChanged;
      if (!_deletedWorkoutIds.contains(item.workoutId)) return _deletionPending;
    }
    if (_deletedWorkoutIds.contains(item.workoutId)) {
      return const SyncActionOutcome.failure('记录已删除。',
          errorCode: 'RECORD_ALREADY_DELETED', status: RecordSyncStatus.rejected);
    }
    if (!_canSend(accountId, item.consentVersion) ||
        !_pendingWorkouts.contains(item)) {
      return const SyncActionOutcome.failure('保存条件已变更，已停止上传。',
          status: RecordSyncStatus.notSaved);
    }
    if (_sessionExpired) return _pendingLogin;
    final capturedEpoch = _epoch;
    final capturedAccountId = accountId;

    try {
      final res = await _gateway.createWorkout(
        sessionToken: token,
        requestId: item.requestId,
        workoutId: item.workoutId,
        type: item.type,
        startAtMs: item.startAtMs,
        endedAtMs: item.endedAtMs,
        totalSec: item.totalSec,
        seconds: item.seconds,
        endReason: item.endReason,
        consentVersion: item.consentVersion,
        sourceEntry: item.sourceEntry,
      );
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const SyncActionOutcome.failure('账号已切换，旧回包已丢弃。');
      }
      // E05: tombstone always wins over a late POST response.
      final concurrentDelete = _deletingWorkouts[item.workoutId];
      if (concurrentDelete != null) {
        await concurrentDelete.future;
        if (_isStale(capturedEpoch, capturedAccountId)) return _itemChanged;
      }
      if (_deletedWorkoutIds.contains(item.workoutId)) {
        _pendingWorkouts.removeWhere((e) => e.workoutId == item.workoutId);
        await _persistQueueState();
        notifyListeners();
        return const SyncActionOutcome.failure(
          '该记录已被删除，已丢弃迟到的保存回包。',
          errorCode: 'RECORD_ALREADY_DELETED',
          status: RecordSyncStatus.rejected,
        );
      }

      if (!_pendingWorkouts.contains(item) || _revocationFrozen) return _itemChanged;

      _pendingWorkouts.removeWhere((e) => e.workoutId == item.workoutId);
      _confirmedWorkoutIds.add(item.workoutId);
      await _persistQueueState();
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const SyncActionOutcome.failure('账号已切换，旧回包已丢弃。');
      }

      if (res.newlyGrantedTrophy) {
        _applyTrophyUnlockedOptimistic(
          sourceKind: 'workout',
          sourceRecordId: res.recordId,
          grantedAtMs: res.confirmedAtMs,
        );
      }
      unawaited(refreshAllConfirmed());
      notifyListeners();
      return SyncActionOutcome.success(
        message: res.newlyGrantedTrophy
            ? '已保存，并解锁「冠军星光奖杯」'
            : '已确认保存',
        newlyGrantedTrophy: res.newlyGrantedTrophy,
      );
    } on MochiApiError catch (err) {
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const SyncActionOutcome.failure('账号已切换，旧错误已丢弃。');
      }
      if (err.isSessionInvalid) {
        return _handleSessionInvalid(token, err);
      }
      if (_revocationFrozen) return _itemChanged;
      if (!_pendingWorkouts.contains(item) && err.code != 'CONSENT_DISABLED') {
        return SyncActionOutcome.failure(_itemChanged.message, errorCode: err.code);
      }
      return _handleWorkoutUploadError(item, err);
    } catch (_) {
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const SyncActionOutcome.failure('账号已切换，旧错误已丢弃。');
      }
      if (!_pendingWorkouts.contains(item) || _revocationFrozen) return _itemChanged;
      return _updatePendingWorkoutFailure(
        item,
        code: 'NETWORK_ERROR',
        message: '网络异常，已保留在待同步队列，联网后可重试。',
        permanent: false,
      );
    }
  }

  Future<SyncActionOutcome> _handleWorkoutUploadError(
    PendingWorkoutSyncItem item,
    MochiApiError err,
  ) async {
    if (err.code == 'RECORD_ALREADY_DELETED') {
      _deletedWorkoutIds.add(item.workoutId);
      _pendingWorkouts.removeWhere((e) => e.workoutId == item.workoutId);
      await _persistQueueState();
      notifyListeners();
      return const SyncActionOutcome.failure(
        '该记录已被删除，不会重新恢复。',
        errorCode: 'RECORD_ALREADY_DELETED',
        status: RecordSyncStatus.rejected,
      );
    }
    final isA03Limit = err.code == 'CONSENT_DISABLED' &&
        err.details['reason'] == 'a03_limit_exceeded';
    if (isA03Limit) {
      _a03LimitBlockedWorkoutIds.add(item.workoutId);
      _pendingWorkouts.removeWhere((e) => e.workoutId == item.workoutId);
      await _persistQueueState();
      notifyListeners();
      return const SyncActionOutcome.failure(
        '本登录会话的单条补存额度已用完，本次记录未保存。',
        errorCode: 'CONSENT_DISABLED',
        status: RecordSyncStatus.rejected,
        a03LimitExceeded: true,
      );
    }
    if (err.code == 'CONSENT_DISABLED') {
      return _discardRejectedConsent(item.consentVersion);
    }
    if (_rejectedPost(err.code)) {
      return _updatePendingWorkoutFailure(
        item,
        code: err.code,
        message: err.toUserMessage(clock: _clock),
        permanent: true,
      );
    }
    final friendly = err.code == 'AUTH_CHANNEL_DISABLED'
        ? '当前未配置服务端地址，已保存在本机待同步队列。'
        : err.toUserMessage(clock: _clock);
    return _updatePendingWorkoutFailure(
      item,
      code: err.code,
      message: friendly,
      permanent: false,
    );
  }

  // A late rejection for an earlier consent must not purge newer records.
  Future<SyncActionOutcome> _discardRejectedConsent(int version) async {
    _pendingWorkouts.removeWhere((e) => e.consentVersion == version);
    _pendingSessions.removeWhere((e) => e.consentVersion == version);
    await _persistQueueState();
    if (!_disposed) notifyListeners();
    return const SyncActionOutcome.failure(
      '保存授权已变更或关闭，已清除该授权的待同步记录。请刷新账号状态。',
      errorCode: 'CONSENT_DISABLED',
      status: RecordSyncStatus.rejected,
    );
  }

  Future<SyncActionOutcome> _updatePendingWorkoutFailure(
    PendingWorkoutSyncItem item, {
    required String code,
    required String message,
    required bool permanent,
  }) async {
    final idx = _pendingWorkouts.indexWhere((e) => e.workoutId == item.workoutId);
    if (idx >= 0) {
      _pendingWorkouts[idx] = _pendingWorkouts[idx].copyWith(
        attemptCount: _pendingWorkouts[idx].attemptCount + 1,
        lastErrorCode: code,
        lastErrorMessage: message,
        blockedPermanent: permanent,
      );
      await _persistQueueState();
      notifyListeners();
    }
    return permanent
        ? SyncActionOutcome.failure(
            message,
            errorCode: code,
            status: RecordSyncStatus.rejected,
          )
        : SyncActionOutcome.pending(message: message, errorCode: code);
  }

  Future<SyncActionOutcome> _uploadPendingSleepSession(
    PendingSleepSyncItem item,
  ) async {
    if (item.cancelRequested) {
      return _verifyCancellation(
        id: item.sessionId,
        workout: false,
        requestId: item.requestId,
        cancelId: item.cancelRequestId!,
        consentVersion: item.consentVersion,
        current: () => _pendingSessions.contains(item),
      );
    }
    return _postOnce(item.requestId, () => _postSleepSession(item));
  }

  Future<SyncActionOutcome> _postSleepSession(
    PendingSleepSyncItem item,
  ) async {
    final token = _authController.sessionToken;
    final accountId = _authController.state.accountId;
    if (token == null || token.isEmpty || accountId == null) {
      return const SyncActionOutcome.failure(
        '登录状态无效，请重新登录。',
        errorCode: 'SESSION_INVALID',
      );
    }
    if (_revocationFrozen) {
      return const SyncActionOutcome.failure(
        '队列已冻结，请先完成撤回保存授权。',
        errorCode: 'CONSENT_DISABLED',
        status: RecordSyncStatus.rejected,
      );
    }
    final deleting = _deletingSessions[item.sessionId];
    if (deleting != null) {
      await deleting.future;
      if (_disposed || _activeAccountId != accountId) return _itemChanged;
      if (!_deletedSessionIds.contains(item.sessionId)) return _deletionPending;
    }
    if (_deletedSessionIds.contains(item.sessionId)) {
      return const SyncActionOutcome.failure('记录已删除。',
          errorCode: 'RECORD_ALREADY_DELETED', status: RecordSyncStatus.rejected);
    }
    if (!_canSend(accountId, item.consentVersion) ||
        !_pendingSessions.contains(item)) {
      return const SyncActionOutcome.failure('保存条件已变更，已停止上传。',
          status: RecordSyncStatus.notSaved);
    }
    if (_sessionExpired) return _pendingLogin;
    final capturedEpoch = _epoch;
    final capturedAccountId = accountId;

    try {
      final res = await _gateway.createSleepSession(
        sessionToken: token,
        requestId: item.requestId,
        sessionId: item.sessionId,
        trackId: item.trackId,
        startAtMs: item.startAtMs,
        endedAtMs: item.endedAtMs,
        totalSec: item.totalSec,
        seconds: item.seconds,
        interrupted: item.interrupted,
        endReason: item.endReason,
        consentVersion: item.consentVersion,
      );
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const SyncActionOutcome.failure('账号已切换，旧回包已丢弃。');
      }
      final concurrentDelete = _deletingSessions[item.sessionId];
      if (concurrentDelete != null) {
        await concurrentDelete.future;
        if (_isStale(capturedEpoch, capturedAccountId)) return _itemChanged;
      }
      if (_deletedSessionIds.contains(item.sessionId)) {
        _pendingSessions.removeWhere((e) => e.sessionId == item.sessionId);
        await _persistQueueState();
        notifyListeners();
        return const SyncActionOutcome.failure(
          '该助眠记录已被删除，已丢弃迟到的保存回包。',
          errorCode: 'RECORD_ALREADY_DELETED',
          status: RecordSyncStatus.rejected,
        );
      }

      if (!_pendingSessions.contains(item) || _revocationFrozen) return _itemChanged;

      _pendingSessions.removeWhere((e) => e.sessionId == item.sessionId);
      await _persistQueueState();

      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const SyncActionOutcome.failure('账号已切换，旧回包已丢弃。');
      }
      if (res.newlyGrantedTrophy) {
        _applyTrophyUnlockedOptimistic(
          sourceKind: 'sleep_session',
          sourceRecordId: res.recordId,
          grantedAtMs: res.confirmedAtMs,
        );
      }
      unawaited(refreshAllConfirmed());
      notifyListeners();
      return SyncActionOutcome.success(
        message: '助眠记录已确认保存',
        newlyGrantedTrophy: res.newlyGrantedTrophy,
      );
    } on MochiApiError catch (err) {
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const SyncActionOutcome.failure('账号已切换，旧错误已丢弃。');
      }
      if (err.isSessionInvalid) {
        return _handleSessionInvalid(token, err);
      }
      if (_revocationFrozen) return _itemChanged;
      if (!_pendingSessions.contains(item) && err.code != 'CONSENT_DISABLED') {
        return SyncActionOutcome.failure(_itemChanged.message, errorCode: err.code);
      }
      if (err.code == 'RECORD_ALREADY_DELETED') {
        _deletedSessionIds.add(item.sessionId);
        _pendingSessions.removeWhere((e) => e.sessionId == item.sessionId);
        await _persistQueueState();
        notifyListeners();
        return const SyncActionOutcome.failure(
          '该助眠记录已被删除，不会重新恢复。',
          errorCode: 'RECORD_ALREADY_DELETED',
          status: RecordSyncStatus.rejected,
        );
      }
      if (err.code == 'CONSENT_DISABLED') {
        return _discardRejectedConsent(item.consentVersion);
      }
      final permanent = _rejectedPost(err.code);
      final message = err.code == 'AUTH_CHANNEL_DISABLED'
          ? '当前未配置服务端地址，已保存在本机待同步队列。'
          : err.toUserMessage(clock: _clock);
      final idx = _pendingSessions.indexWhere((e) => e.sessionId == item.sessionId);
      if (idx >= 0) {
        _pendingSessions[idx] = _pendingSessions[idx].copyWith(
          attemptCount: _pendingSessions[idx].attemptCount + 1,
          lastErrorCode: err.code,
          lastErrorMessage: message,
          blockedPermanent: permanent,
        );
        await _persistQueueState();
        notifyListeners();
      }
      return permanent
          ? SyncActionOutcome.failure(
              message,
              errorCode: err.code,
              status: RecordSyncStatus.rejected,
            )
          : SyncActionOutcome.pending(message: message, errorCode: err.code);
    } catch (_) {
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const SyncActionOutcome.failure('账号已切换，旧错误已丢弃。');
      }
      if (!_pendingSessions.contains(item) || _revocationFrozen) return _itemChanged;
      const message = '网络异常，助眠记录已留在待同步队列，联网后可重试。';
      final idx = _pendingSessions.indexWhere((e) => e.sessionId == item.sessionId);
      if (idx >= 0) {
        _pendingSessions[idx] = _pendingSessions[idx].copyWith(
          attemptCount: _pendingSessions[idx].attemptCount + 1,
          lastErrorCode: 'NETWORK_ERROR',
          lastErrorMessage: message,
          blockedPermanent: false,
        );
        await _persistQueueState();
        notifyListeners();
      }
      return const SyncActionOutcome.pending(
        message: message,
        errorCode: 'NETWORK_ERROR',
      );
    }
  }

  String _deleteRequestId({required bool workout}) =>
      MochiAuthCrypto.generateRequestId(
        workout ? 'wkdel' : 'slpdel',
        timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
      );

  /// Confirmed history can be deleted even when saving is disabled.
  Future<SyncActionOutcome> deleteConfirmedWorkout(String workoutId) =>
      _deleteActivity(workoutId, workout: true);

  Future<SyncActionOutcome> deleteConfirmedSleepSession(String sessionId) =>
      _deleteActivity(sessionId, workout: false);

  Future<SyncActionOutcome> _deleteActivity(
    String id, {
    required bool workout,
    String? cancelId,
  }) async {
    final token = _authController.sessionToken;
    final accountId = _authController.state.accountId;
    if (token == null || token.isEmpty || accountId == null || _sessionExpired ||
        _disposed || accountId != _activeAccountId) {
      return const SyncActionOutcome.failure('请先登录后再删除记录。');
    }
    final epoch = _epoch;
    final deleting = workout ? _deletingWorkouts : _deletingSessions;
    if (deleting.containsKey(id)) return _deletionPending;
    final finished = deleting[id] = Completer<void>();

    final requestId = cancelId ?? _deleteRequestId(workout: workout);
    try {
      final DeleteRecordResponseModel response;
      if (workout) {
        response = await _gateway.deleteWorkout(
          sessionToken: token,
          workoutId: id,
          requestId: requestId,
        );
      } else {
        response = await _gateway.deleteSleepSession(
          sessionToken: token,
          sessionId: id,
          requestId: requestId,
        );
      }
      if (!response.deleted || response.recordId != id) {
        return const SyncActionOutcome.failure('未能确认该记录已删除，请联网核对或重试。');
      }
    } on MochiApiError catch (err) {
      if (_isStale(epoch, accountId)) return _itemChanged;
      if (err.isSessionInvalid) return _handleSessionInvalid(token, err);
      // A 404 creates no server tombstone. A timed-out POST may still arrive
      // later, so retain this DELETE until the original record is accounted for.
      if (cancelId != null && err.code == 'RECORD_NOT_FOUND') {
        return const SyncActionOutcome.pending(
          message: '已停止新增，服务端暂未找到原记录，删除仍待核实。',
          errorCode: 'RECORD_NOT_FOUND',
        );
      }
      if (err.code != 'RECORD_ALREADY_DELETED' && err.code != 'RECORD_NOT_FOUND') {
        return SyncActionOutcome.failure(
          err.toUserMessage(clock: _clock),
          errorCode: err.code,
        );
      }
    } catch (_) {
      if (_isStale(epoch, accountId)) return _itemChanged;
      if (cancelId != null) {
        return const SyncActionOutcome.pending(
          message: '已停止新增，待联网核实删除。',
          errorCode: 'NETWORK_ERROR',
        );
      }
      return const SyncActionOutcome.failure(
        '删除失败，请检查网络后重试（当前统计未改变）。',
        errorCode: 'NETWORK_ERROR',
      );
    } finally {
      if (deleting[id] == finished) deleting.remove(id);
      finished.complete();
    }
    if (_isStale(epoch, accountId)) return _itemChanged;

    // A pre-delete GET and its cached aggregates are now obsolete. Rewards
    // remain independent of the record that originally granted them.
    _dashboardGeneration++;
    _homeSummary = null;
    if (workout) {
      _deletedWorkoutIds.add(id);
      _pendingWorkouts.removeWhere((e) => e.workoutId == id);
      _confirmedWorkoutIds.remove(id);
      _historyWorkouts.removeWhere((e) => e.workoutId == id);
      _weeklyWorkouts = null;
      _workoutCountSummary = null;
    } else {
      _deletedSessionIds.add(id);
      _pendingSessions.removeWhere((e) => e.sessionId == id);
      _historySessions.removeWhere((e) => e.sessionId == id);
    }
    final cacheSaved = await _persistCacheState(invalidateOnFailure: true);
    if (_isStale(epoch, accountId)) return _itemChanged;
    final saved = await _persistQueueState();
    if (_isStale(epoch, accountId)) return _itemChanged;
    notifyListeners();
    await refreshAllConfirmed();
    if (_isStale(epoch, accountId)) return _itemChanged;
    if (!saved || !cacheSaved) {
      return const SyncActionOutcome.failure(
        '服务端已确认记录不存在，本机状态保存失败，请恢复存储后核对。',
        errorCode: 'LOCAL_STORAGE_ERROR',
      );
    }
    return SyncActionOutcome.success(
      message: cancelId != null
          ? '已取消新增，服务端已确认记录不存在。'
          : workout
              ? '已删除该条运动记录（已获奖励不会被收回）。'
              : '已删除该条助眠记录（已获奖励不会被收回）。',
    );
  }

  /// Saves single equipped outfit (`PUT /api/v1/me/wardrobe/equipped`).
  /// Strictly independent of `saveEnabled` per G0 §2.5 / PRD §09.
  Future<SyncActionOutcome> equipOutfit(String outfitId) async {
    final token = _authController.sessionToken;
    final accountId = _authController.state.accountId;
    if (!_authController.state.isActiveAccount ||
        token == null ||
        token.isEmpty ||
        accountId == null) {
      return const SyncActionOutcome.failure(
        '请先登录后保存当前装扮。',
        errorCode: 'SESSION_INVALID',
      );
    }

    final capturedEpoch = _epoch;
    final capturedAccountId = accountId;
    _equippingOutfit = true;
    notifyListeners();

    try {
      final reqId = MochiAuthCrypto.generateRequestId(
        'outfit',
        timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
      );
      final updated = await _gateway.equipOutfit(
        sessionToken: token,
        requestId: reqId,
        outfitId: outfitId,
      );
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const SyncActionOutcome.failure('账号已切换。');
      }
      await _authController.applyWardrobeSnapshot(updated);
      return SyncActionOutcome.success(
        message: '已保存当前穿戴：${outfitDisplayName(updated.equippedOutfit)}',
        wardrobe: updated,
      );
    } on MochiApiError catch (err) {
      if (_isStale(capturedEpoch, capturedAccountId)) {
        return const SyncActionOutcome.failure('账号已切换。');
      }
      if (err.isSessionInvalid) {
        return _handleSessionInvalid(token, err);
      }
      final friendly = err.code == 'ITEM_NOT_OWNED'
          ? '该装扮尚未解锁，首次确认保存满 300 秒的有效运动或助眠后解锁。'
          : err.toUserMessage(clock: _clock);
      return SyncActionOutcome.failure(friendly, errorCode: err.code);
    } catch (_) {
      return const SyncActionOutcome.failure(
        '装扮保存失败，已保留原穿戴，请稍后重试。',
        errorCode: 'NETWORK_ERROR',
      );
    } finally {
      _equippingOutfit = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// Refreshes server-confirmed home summary, weekly workouts, D5 total count,
  /// and 7-day journal count. Never injects pending items into confirmed snapshots.
  Future<void> refreshAllConfirmed() async {
    final token = _authController.sessionToken;
    final accountId = _authController.state.accountId;
    if (!_authController.state.isActiveAccount ||
        token == null ||
        token.isEmpty ||
        accountId == null ||
        !_gateway.config.isConfigured) {
      return;
    }

    final capturedEpoch = _epoch;
    final generation = ++_dashboardGeneration;
    bool stale() => generation != _dashboardGeneration ||
        _isStale(capturedEpoch, accountId);
    final todayKey = BeijingDateTime.fromUtc(_clock.nowUtc()).dayKey;
    final weekStart = BeijingDateTime.mondayOfWeek(todayKey);
    final sevenDaysAgoKey = BeijingDateTime.shiftDayKey(todayKey, -6);

    _loadingDashboard = true;
    _lastDashboardError = null;
    notifyListeners();

    try {
      final home = await _gateway.getHomeSummary(
        sessionToken: token,
        day: todayKey,
      );
      if (stale()) return;

      final weekly = await _gateway.getWeeklyWorkouts(
        sessionToken: token,
        weekStart: weekStart,
      );
      if (stale()) return;

      final countPage = await _gateway.listRecordHistory(
        sessionToken: token,
        category: RecordHistoryCategory.workouts,
        limit: 50,
      );
      if (stale()) return;

      final journalPage = await _gateway.listRecordHistory(
        sessionToken: token,
        category: RecordHistoryCategory.journals,
        limit: 20,
      );
      if (stale()) return;

      final journalDays = <String>{};
      for (final raw in journalPage.items) {
        final d = raw['wakeDay'];
        if (d is String &&
            d.compareTo(sevenDaysAgoKey) >= 0 &&
            d.compareTo(todayKey) <= 0) {
          journalDays.add(d);
        }
      }

      _homeSummary = home;
      _weeklyWorkouts = weekly;
      _workoutCountSummary = WorkoutCountSummary(
        count: countPage.items.length,
        hasMore: countPage.hasMore,
      );
      _recentSevenDayJournalCount = journalDays.length;
      _lastDashboardError = null;
      await _persistCacheState();
    } on MochiApiError catch (err) {
      if (stale()) return;
      if (err.isSessionInvalid) {
        await _authController.handleExternalSessionInvalid(token);
      } else {
        _lastDashboardError = err.toUserMessage(clock: _clock);
      }
    } catch (_) {
      if (stale()) return;
      _lastDashboardError = '刷新已确认统计失败，当前显示上次缓存结果。';
    } finally {
      if (!stale()) {
        _loadingDashboard = false;
        notifyListeners();
      }
    }
  }

  /// Loads page 1 or appends next cursor page for `category`.
  Future<void> loadHistory(
    RecordHistoryCategory category, {
    bool reset = true,
  }) async {
    final token = _authController.sessionToken;
    final accountId = _authController.state.accountId;
    if (!_authController.state.isActiveAccount ||
        token == null ||
        token.isEmpty ||
        accountId == null) {
      return;
    }
    if (!reset) {
      final hasMore = switch (category) {
        RecordHistoryCategory.workouts => _workoutsHasMore,
        RecordHistoryCategory.sessions => _sessionsHasMore,
        RecordHistoryCategory.journals => _journalsHasMore,
      };
      if (!hasMore) return;
    }

    final capturedEpoch = _epoch;
    final capturedAccountId = accountId;
    final cursor = reset
        ? null
        : switch (category) {
            RecordHistoryCategory.workouts => _workoutsNextCursor,
            RecordHistoryCategory.sessions => _sessionsNextCursor,
            RecordHistoryCategory.journals => _journalsNextCursor,
          };

    _loadingHistory = true;
    _lastHistoryError = null;
    notifyListeners();

    try {
      final page = await _gateway.listRecordHistory(
        sessionToken: token,
        category: category,
        cursor: cursor,
        limit: 20,
      );
      if (_isStale(capturedEpoch, capturedAccountId)) return;

      switch (category) {
        case RecordHistoryCategory.workouts:
          if (reset) {
            _historyWorkouts.clear();
          }
          final seen = _historyWorkouts.map((e) => e.workoutId).toSet();
          for (final raw in page.items) {
            final item = WorkoutHistoryItemModel.fromJson(raw);
            if (!_deletedWorkoutIds.contains(item.workoutId) &&
                seen.add(item.workoutId)) {
              _historyWorkouts.add(item);
            }
          }
          _workoutsNextCursor = page.nextCursor;
          _workoutsHasMore = page.hasMore;
          break;
        case RecordHistoryCategory.sessions:
          if (reset) {
            _historySessions.clear();
          }
          final seen = _historySessions.map((e) => e.sessionId).toSet();
          for (final raw in page.items) {
            final item = SleepHistoryItemModel.fromJson(raw);
            if (!_deletedSessionIds.contains(item.sessionId) &&
                seen.add(item.sessionId)) {
              _historySessions.add(item);
            }
          }
          _sessionsNextCursor = page.nextCursor;
          _sessionsHasMore = page.hasMore;
          break;
        case RecordHistoryCategory.journals:
          if (reset) {
            _historyJournals.clear();
          }
          final seen = _historyJournals.map((e) => e.journalId).toSet();
          for (final raw in page.items) {
            final item = JournalSummaryModel.fromJson(raw);
            if (seen.add(item.journalId)) {
              _historyJournals.add(item);
            }
          }
          _journalsNextCursor = page.nextCursor;
          _journalsHasMore = page.hasMore;
          break;
      }
      _lastHistoryError = null;
      await _persistCacheState();
    } on MochiApiError catch (err) {
      if (_isStale(capturedEpoch, capturedAccountId)) return;
      if (err.isSessionInvalid) {
        await _authController.handleExternalSessionInvalid(token);
      } else {
        _lastHistoryError = err.toUserMessage(clock: _clock);
      }
    } catch (_) {
      if (_isStale(capturedEpoch, capturedAccountId)) return;
      _lastHistoryError = '加载历史记录失败，请检查网络后重试。';
    } finally {
      _loadingHistory = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  void _applyTrophyUnlockedOptimistic({
    required String sourceKind,
    required String sourceRecordId,
    required int grantedAtMs,
  }) {
    final current =
        _authController.state.wardrobe ?? const WardrobeSummaryModel.defaultGuest();
    if (current.trophy.unlocked) {
      return;
    }
    final unlocked = current.unlockedOutfits.contains('star_trophy')
        ? current.unlockedOutfits
        : <String>[...current.unlockedOutfits, 'star_trophy'];
    // Never auto-equip star_trophy upon unlock (E02)!
    final updated = WardrobeSummaryModel(
      equippedOutfit: current.equippedOutfit,
      unlockedOutfits: unlocked,
      trophy: TrophyRewardModel(
        unlocked: true,
        rewardCode: 'star_trophy',
        grantedAtMs: grantedAtMs,
        sourceKind: sourceKind,
        sourceRecordId: sourceRecordId,
      ),
    );
    unawaited(_authController.applyWardrobeSnapshot(updated));
  }

  void _ensureActiveAccount(String accountId) {
    if (_activeAccountId != accountId) {
      _epoch += 1;
      _resetInMemoryState();
      _activeAccountId = accountId;
      _hydrateAccountState(accountId);
    }
  }

  Future<SyncActionOutcome> _handleSessionInvalid(
    String requestToken,
    MochiApiError error,
  ) async {
    if (!await _authController.handleExternalSessionInvalid(requestToken)) {
      return const SyncActionOutcome.failure('登录状态已变更，旧错误已丢弃。');
    }
    return SyncActionOutcome.failure(
      error.toUserMessage(clock: _clock),
      errorCode: error.code,
    );
  }

  bool _isStale(int capturedEpoch, String capturedAccountId) =>
      _disposed ||
      capturedEpoch != _epoch ||
      _authController.state.accountId != capturedAccountId;

  void _resetInMemoryState() {
    _revocationFrozen = false;
    _revocationErrorMessage = null;
    _revocationAttempt = null;
    _pendingWorkouts.clear();
    _pendingSessions.clear();
    _flushing = false;
    _writing.clear();
    _posting.clear();
    _loadingDashboard = false;
    _deletedWorkoutIds.clear();
    _deletedSessionIds.clear();
    _deletingWorkouts.clear();
    _deletingSessions.clear();
    _confirmedWorkoutIds.clear();
    _workoutRequestIds.clear();
    _a03LimitBlockedWorkoutIds.clear();
    _homeSummary = null;
    _weeklyWorkouts = null;
    _workoutCountSummary = null;
    _recentSevenDayJournalCount = 0;
    _historyWorkouts.clear();
    _workoutsNextCursor = null;
    _workoutsHasMore = false;
    _historySessions.clear();
    _sessionsNextCursor = null;
    _sessionsHasMore = false;
    _historyJournals.clear();
    _journalsNextCursor = null;
    _journalsHasMore = false;
    _lastDashboardError = null;
    _lastHistoryError = null;
  }

  void _hydrateAccountState(String accountId) {
    final rawQueue = _store.readString(queueKeyForAccount(accountId));
    if (rawQueue != null && rawQueue.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawQueue);
        if (decoded is Map) {
          _revocationFrozen = decoded['revocationFrozen'] == true;
          _revocationErrorMessage = decoded['revocationErrorMessage'] as String?;
          if (_revocationFrozen) {
            _revocationAttempt = PendingRevocation.tryParse(
              decoded['revocationAttempt'],
            );
          }
          final rawW = decoded['pendingWorkouts'];
          if (rawW is List) {
            for (final entry in rawW) {
              final parsed = PendingWorkoutSyncItem.tryFromJson(entry);
              if (parsed != null) {
                _pendingWorkouts.add(parsed);
                _workoutRequestIds[parsed.workoutId] = parsed.requestId;
              }
            }
          }
          final rawS = decoded['pendingSessions'];
          if (rawS is List) {
            for (final entry in rawS) {
              final parsed = PendingSleepSyncItem.tryFromJson(entry);
              if (parsed != null) {
                _pendingSessions.add(parsed);
              }
            }
          }
          final rawDelW = decoded['deletedWorkoutIds'];
          if (rawDelW is List) {
            _deletedWorkoutIds.addAll(rawDelW.whereType<String>());
          }
          final rawDelS = decoded['deletedSessionIds'];
          if (rawDelS is List) {
            _deletedSessionIds.addAll(rawDelS.whereType<String>());
          }
        }
      } catch (_) {
        // Corrupt local queue safely ignored; never blocks app launch.
      }
    }

    final backup = _authController.pendingRevocation;
    final auth = _authController.state;
    if (backup != null && auth.accountId == accountId && auth.saveEnabled) {
      _pendingWorkouts.clear();
      _pendingSessions.clear();
      _revocationFrozen = true;
      _revocationAttempt ??= backup;
    }

    final rawCache = _store.readString(cacheKeyForAccount(accountId));
    if (rawCache != null && rawCache.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCache);
        if (decoded is Map) {
          final rawHome = decoded['homeSummary'];
          if (rawHome is Map) {
            _homeSummary =
                HomeSummaryModel.fromJson(Map<String, dynamic>.from(rawHome));
          }
          final rawWeekly = decoded['weeklyWorkouts'];
          if (rawWeekly is Map) {
            _weeklyWorkouts = WeeklyWorkoutsModel.fromJson(
              Map<String, dynamic>.from(rawWeekly),
            );
          }
          _workoutCountSummary =
              WorkoutCountSummary.tryFromJson(decoded['workoutCountSummary']);
          final jCount = decoded['recentSevenDayJournalCount'];
          if (jCount is num) {
            _recentSevenDayJournalCount = jCount.toInt();
          }
        }
      } catch (_) {
        // Ignore corrupt cache cleanly.
      }
    }
  }

  // Purge must run after any in-flight write, including writes from a previous
  // account. A failed operation cannot prevent subsequent cleanup.
  Future<bool> _storeInOrder(Future<void> Function() operation) {
    final result = _storageTail.then((_) => operation());
    _storageTail = result.catchError((Object _) {});
    return result.then((_) => true, onError: (Object _) => false);
  }

  Future<bool> _persistQueueState() async {
    final accountId = _activeAccountId;
    if (accountId == null || accountId.isEmpty) return false;
    final payload = <String, Object?>{
      'revocationFrozen': _revocationFrozen,
      'revocationErrorMessage': _revocationErrorMessage,
      if (_revocationAttempt != null)
        'revocationAttempt': _revocationAttempt!.toJson(),
      'pendingWorkouts':
          _pendingWorkouts.map((e) => e.toJson()).toList(growable: false),
      'pendingSessions':
          _pendingSessions.map((e) => e.toJson()).toList(growable: false),
      'deletedWorkoutIds': _deletedWorkoutIds.toList(growable: false),
      'deletedSessionIds': _deletedSessionIds.toList(growable: false),
    };
    final encoded = jsonEncode(payload);
    return _storeInOrder(
      () => _store.writeString(queueKeyForAccount(accountId), encoded),
    );
  }

  Future<bool> _persistCacheState({bool invalidateOnFailure = false}) async {
    final accountId = _activeAccountId;
    if (accountId == null || accountId.isEmpty) return false;
    final payload = <String, Object?>{
      'homeSummary': _homeSummary?.toJson(),
      'weeklyWorkouts': _weeklyWorkouts?.toJson(),
      'workoutCountSummary': _workoutCountSummary?.toJson(),
      'recentSevenDayJournalCount': _recentSevenDayJournalCount,
    };
    final encoded = jsonEncode(payload);
    final key = cacheKeyForAccount(accountId);
    return _storeInOrder(() async {
      try {
        await _store.writeString(key, encoded);
      } catch (_) {
        if (!invalidateOnFailure) rethrow;
        // Do not resurrect aggregates from before a successful DELETE.
        await _store.remove(key);
      }
    });
  }

  Future<void> _clearPersistedAccountState(String accountId) async {
    await _storeInOrder(() => _store.remove(queueKeyForAccount(accountId)));
    await _storeInOrder(() => _store.remove(cacheKeyForAccount(accountId)));
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
