import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/session/session_auth_state.dart';
import '../../core/storage/local_kv_store.dart';
import '../../core/sync/records_models.dart';
import '../../core/time/beijing_clock.dart';
import 'workout_models.dart';

/// Workout timer state machine implementing PRD §06 and B01-B10 invariants.
class WorkoutController extends ChangeNotifier {
  WorkoutController({
    required this._clock,
    required this._store,
    this._authState = const SessionAuthState.guest(),
    this.readAuthState,
    this.onQualifiedWorkout,
  });

  static const String recoveryStorageKey = 'mochi_workout_recovery_v1';

  final AppClock _clock;
  final LocalKeyValueStore _store;
  SessionAuthState _authState;
  final SessionAuthState Function()? readAuthState;
  final ValueChanged<WorkoutResult>? onQualifiedWorkout;
  bool _saveBlocked = false;

  ActiveWorkoutSession? _activeSession;
  WorkoutResult? _lastResult;
  Duration? _segmentStartMonotonic;
  Duration? _lastCheckpointMonotonic;
  bool _pendingRecoveryPrompt = false;
  bool _lastCheckpointWriteSucceeded = true;
  int _sessionCounter = 0;
  Future<void> _snapshotQueue = Future<void>.value();
  final Set<String> _retiredSessionIds = <String>{};

  ActiveWorkoutSession? get activeSession => _activeSession;
  WorkoutResult? get lastResult => _lastResult;
  bool get hasActiveWorkout => _activeSession != null;
  bool get pendingRecoveryPrompt => _pendingRecoveryPrompt;
  bool get lastCheckpointWriteSucceeded => _lastCheckpointWriteSucceeded;
  SessionAuthState get authState => _authState;

  bool get _hasLiveConsent {
    final live = readAuthState?.call() ?? _authState;
    final nowMs = _clock.nowUtc().millisecondsSinceEpoch;
    return live.canPersistRecovery &&
        _authState.canPersistRecovery &&
        live.accountId == _authState.accountId &&
        live.consentVersion == _authState.consentVersion &&
        !_authState.isSessionExpiredAt(nowMs) &&
        !live.isSessionExpiredAt(nowMs);
  }

  // A03 is available only on the current result, never for a revoked segment.
  bool canSaveResult(WorkoutResult result) {
    final live = readAuthState?.call() ?? _authState;
    return identical(result, _lastResult) &&
        result.isQualified &&
        !_saveBlocked &&
        live.accountId == _authState.accountId &&
        (!result.saveEligibleAtStart || _hasLiveConsent);
  }

  /// Updates auth state; revoking login/save immediately purges persisted recovery.
  Future<void> updateAuthState(SessionAuthState next) async {
    final prev = _authState;
    _authState = next;
    final switchedOrLoggedOut = (prev.isLoggedIn && !next.isLoggedIn) ||
        (prev.isLoggedIn && next.isLoggedIn && prev.accountId != next.accountId);
    // Re-login with the same account and consent cannot bridge an expired session.
    final nowMs = _clock.nowUtc().millisecondsSinceEpoch;
    final lostConsent = prev.canPersistRecovery &&
        (prev.isSessionExpiredAt(nowMs) ||
            next.isSessionExpiredAt(nowMs) ||
            !next.canPersistRecovery ||
            prev.consentVersion != next.consentVersion);
    // Invalidate before yielding to storage. A switch is delivered in two
    // steps (A -> guest -> B), unlike a guest signing in for the current result.
    final activeId = _activeSession?.sessionId;
    if ((switchedOrLoggedOut || lostConsent) && activeId != null) {
      _retiredSessionIds.add(activeId);
    }
    if (switchedOrLoggedOut) {
      _activeSession = null;
      _lastResult = null;
      _segmentStartMonotonic = null;
      _lastCheckpointMonotonic = null;
      _pendingRecoveryPrompt = false;
    }
    if (switchedOrLoggedOut || lostConsent) {
      _saveBlocked = true;
      _activeSession = _activeSession?.copyWith(saveEligibleAtStart: false);
      notifyListeners();
    }
    if (switchedOrLoggedOut || lostConsent || !next.canPersistRecovery) {
      await _clearPersistedSnapshot();
    }
  }

  /// Exact accumulated active milliseconds without per-segment rounding (B02).
  int currentElapsedMs() {
    final session = _activeSession;
    if (session == null) {
      return 0;
    }
    var currentSegmentMs = 0;
    if (session.running && _segmentStartMonotonic != null) {
      final deltaMs = (_clock.monotonicElapsed() - _segmentStartMonotonic!).inMilliseconds;
      currentSegmentMs = deltaMs < 0 ? 0 : deltaMs;
    }
    return math.min(session.totalMs, math.max(0, session.accumulatedMs + currentSegmentMs));
  }

  int currentElapsedSeconds() => currentElapsedMs() ~/ 1000;

  int currentRemainingSeconds() {
    final session = _activeSession;
    if (session == null) {
      return 0;
    }
    return math.max(0, session.plannedSeconds - currentElapsedSeconds());
  }

  double currentProgressRatio() {
    final session = _activeSession;
    if (session == null || session.totalMs <= 0) {
      return 0;
    }
    return (currentElapsedMs() / session.totalMs).clamp(0.0, 1.0);
  }

  /// Priority cues per PRD §06.1:
  /// paused -> <30s spec desc -> <=60s left -> >=half -> type default.
  String currentCue() {
    final session = _activeSession;
    if (session == null) {
      return '';
    }
    if (!session.running) {
      return '已暂停，休息一会儿吧';
    }
    final elapsedSec = currentElapsedSeconds();
    if (elapsedSec < 30) {
      return session.spec.openingDesc;
    }
    final remainingSec = session.plannedSeconds - elapsedSec;
    if (remainingSec <= 60) {
      return '最后一分钟，量力而行';
    }
    if (elapsedSec * 2 >= session.plannedSeconds) {
      return '过半啦，煤球陪你继续';
    }
    return session.spec.type == WorkoutType.stretch
        ? '慢慢舒展，轻轻呼吸'
        : '按自己的节奏来吧';
  }

  /// Starts a workout mutually exclusively (B01). Returns false if one is active.
  bool startWorkout(WorkoutType type, {required WorkoutOrigin origin}) {
    if (_activeSession != null) {
      return false;
    }
    final nowUtc = _clock.nowUtc();
    // A recovered session may have been created at this exact millisecond.
    String sessionId;
    do {
      _sessionCounter += 1;
      sessionId = 'workout-${nowUtc.millisecondsSinceEpoch}-${type.id}-$_sessionCounter';
    } while (_retiredSessionIds.contains(sessionId));
    final nowMono = _clock.monotonicElapsed();
    final spec = specForWorkout(type);
    _lastResult = null;
    _saveBlocked = _authState.canPersistRecovery && !_hasLiveConsent;
    _pendingRecoveryPrompt = false;
    _segmentStartMonotonic = nowMono;
    _lastCheckpointMonotonic = nowMono;
    _activeSession = ActiveWorkoutSession(
      sessionId: sessionId,
      spec: spec,
      origin: origin,
      startedAtUtc: nowUtc,
      accumulatedMs: 0,
      running: true,
      saveEligibleAtStart: _hasLiveConsent,
    );
    checkpoint();
    notifyListeners();
    return true;
  }

  /// Freezes active milliseconds without losing sub-second precision.
  void pause() {
    final session = _activeSession;
    if (session == null || !session.running) {
      return;
    }
    final frozenMs = currentElapsedMs();
    _segmentStartMonotonic = null;
    _lastCheckpointMonotonic = null;
    if (frozenMs >= session.totalMs) {
      _activeSession = session.copyWith(accumulatedMs: session.totalMs, running: false);
      finish();
      return;
    }
    _activeSession = session.copyWith(accumulatedMs: frozenMs, running: false);
    checkpoint();
    notifyListeners();
  }

  /// Resumes a paused workout with a fresh monotonic segment origin.
  void resume() {
    final session = _activeSession;
    if (session == null) {
      return;
    }
    _pendingRecoveryPrompt = false;
    if (session.accumulatedMs >= session.totalMs) {
      finish();
      return;
    }
    if (session.running) {
      notifyListeners();
      return;
    }
    final nowMono = _clock.monotonicElapsed();
    _segmentStartMonotonic = nowMono;
    _lastCheckpointMonotonic = nowMono;
    _activeSession = session.copyWith(running: true);
    checkpoint();
    notifyListeners();
  }

  /// Called by foreground UI ticker and upon resuming from normal background.
  void syncTick() {
    final session = _activeSession;
    if (session == null || !session.running) {
      return;
    }
    final elapsedMs = currentElapsedMs();
    if (elapsedMs >= session.totalMs) {
      finish();
      return;
    }
    final lastCp = _lastCheckpointMonotonic;
    final nowMono = _clock.monotonicElapsed();
    if (lastCp == null || nowMono - lastCp >= kWorkoutCheckpointInterval) {
      _commitRunningCheckpoint(nowMono, elapsedMs);
    }
    notifyListeners();
  }

  void _commitRunningCheckpoint(Duration nowMono, int elapsedMs) {
    final session = _activeSession;
    if (session == null || !session.running) {
      return;
    }
    _activeSession = session.copyWith(accumulatedMs: elapsedMs);
    _segmentStartMonotonic = nowMono;
    _lastCheckpointMonotonic = nowMono;
    checkpoint();
  }

  /// Persists crash-recovery snapshot ONLY when logged in with saveEnabled.
  /// Storage failures never interrupt foreground timing (PRD §06.3).
  Future<void> checkpoint() async {
    final session = _activeSession;
    if (session == null || !session.saveEligibleAtStart || !_hasLiveConsent) {
      return;
    }
    final snapshot = WorkoutRecoverySnapshot(
      sessionId: session.sessionId,
      typeId: session.spec.type.id,
      plannedSeconds: session.plannedSeconds,
      startedAtUtcIso: session.startedAtUtc.toUtc().toIso8601String(),
      accumulatedMs: currentElapsedMs(),
      accountId: _authState.accountId!,
      consentVersion: _authState.consentVersion,
    );
    // Serialize checkpoints and deletion for this key. A queued checkpoint
    // must still belong to the active, continuously authorized segment.
    _snapshotQueue = _snapshotQueue.then((_) async {
      final current = _activeSession;
      if (current == null ||
          current.sessionId != snapshot.sessionId ||
          !current.saveEligibleAtStart ||
          !_hasLiveConsent) {
        return;
      }
      try {
        await _store.writeString(recoveryStorageKey, jsonEncode(snapshot.toJson()));
        _lastCheckpointWriteSucceeded = true;
      } catch (_) {
        _lastCheckpointWriteSucceeded = false;
      }
    });
    await _snapshotQueue;
  }

  Future<void> _clearPersistedSnapshot() {
    _snapshotQueue = _snapshotQueue.then((_) async {
      try {
        await _store.remove(recoveryStorageKey);
      } catch (_) {
        _lastCheckpointWriteSucceeded = false;
      }
    });
    return _snapshotQueue;
  }

  /// Idempotently finishes the active workout and produces at most one result (B08).
  WorkoutResult? finish() {
    final session = _activeSession;
    if (session == null) {
      return null;
    }
    final finalMs = currentElapsedMs();
    final elapsedSeconds = finalMs ~/ 1000;
    final endReason = session.wasRecovered
        ? WorkoutEndReason.recoveredStop
        : (elapsedSeconds >= session.plannedSeconds
            ? WorkoutEndReason.completed
            : WorkoutEndReason.earlyStop);
    final rawEnded = _clock.nowUtc();
    final minEndedMs =
        session.startedAtUtc.toUtc().millisecondsSinceEpoch + elapsedSeconds * 1000;
    final endedAtUtc = rawEnded.millisecondsSinceEpoch < minEndedMs
        ? DateTime.fromMillisecondsSinceEpoch(minEndedMs, isUtc: true)
        : rawEnded;
    final eligible = session.saveEligibleAtStart && _hasLiveConsent;
    if (session.saveEligibleAtStart && !eligible) _saveBlocked = true;
    final result = WorkoutResult(
      sessionId: session.sessionId,
      spec: session.spec,
      origin: session.origin,
      startedAtUtc: session.startedAtUtc,
      endedAtUtc: endedAtUtc,
      elapsedSeconds: elapsedSeconds,
      endReason: endReason,
      saveEligibleAtStart: eligible,
    );
    _activeSession = null;
    _segmentStartMonotonic = null;
    _lastCheckpointMonotonic = null;
    _pendingRecoveryPrompt = false;
    _lastResult = result;
    _retiredSessionIds.add(session.sessionId);
    _clearPersistedSnapshot();
    // One settlement point for ticker, foreground resume, pause and manual end.
    if (eligible && result.isQualified) {
      onQualifiedWorkout?.call(result);
    }
    notifyListeners();
    return result;
  }

  void clearLastResult() {
    if (_lastResult == null) {
      return;
    }
    _lastResult = null;
    notifyListeners();
  }

  void markRecoveryPromptHandled() {
    if (!_pendingRecoveryPrompt) {
      return;
    }
    _pendingRecoveryPrompt = false;
    notifyListeners();
  }

  /// Restores last confirmed paused progress after unexpected termination if and
  /// only if the session is authorized, belongs to the same account, and passes
  /// structural integrity validation (PRD §06.3, B07).
  Future<bool> restoreFromStorageIfAuthorized() async {
    if (_activeSession != null) {
      return false;
    }
    final raw = _store.readString(recoveryStorageKey);
    if (raw == null || raw.trim().isEmpty) {
      return false;
    }
    if (!_hasLiveConsent) {
      await _clearPersistedSnapshot();
      return false;
    }
    WorkoutRecoverySnapshot? snapshot;
    try {
      snapshot = WorkoutRecoverySnapshot.tryParse(jsonDecode(raw));
    } catch (_) {
      snapshot = null;
    }
    if (snapshot == null ||
        _retiredSessionIds.contains(snapshot.sessionId) ||
        snapshot.accountId != _authState.accountId ||
        (snapshot.consentVersion != null &&
            snapshot.consentVersion != _authState.consentVersion)) {
      await _clearPersistedSnapshot();
      return false;
    }
    final workoutType = WorkoutType.fromId(snapshot.typeId);
    if (workoutType == null) {
      await _clearPersistedSnapshot();
      return false;
    }
    final spec = specForWorkout(workoutType);
    final totalMs = spec.plannedSeconds * 1000;
    if (snapshot.plannedSeconds != spec.plannedSeconds ||
        snapshot.accumulatedMs < 0 ||
        snapshot.accumulatedMs >= totalMs) {
      await _clearPersistedSnapshot();
      return false;
    }
    final startedAt = DateTime.tryParse(snapshot.startedAtUtcIso)?.toUtc();
    // DateTime.tryParse normalizes invalid dates. Require the exact UTC
    // encoding we persist and enough time for the confirmed whole seconds.
    if (startedAt == null ||
        startedAt.millisecondsSinceEpoch < 0 ||
        startedAt.toIso8601String() != snapshot.startedAtUtcIso ||
        _clock.nowUtc().difference(startedAt) <
            Duration(seconds: snapshot.accumulatedMs ~/ 1000)) {
      await _clearPersistedSnapshot();
      return false;
    }

    // Same-account legacy progress remains visible but cannot be uploaded or
    // re-checkpointed under a new consent version.
    _saveBlocked = snapshot.consentVersion == null;
    _activeSession = ActiveWorkoutSession(
      sessionId: snapshot.sessionId,
      spec: spec,
      origin: WorkoutOrigin.sport,
      startedAtUtc: startedAt,
      accumulatedMs: snapshot.accumulatedMs,
      running: false,
      saveEligibleAtStart: !_saveBlocked,
      wasRecovered: true,
    );
    _segmentStartMonotonic = null;
    _lastCheckpointMonotonic = null;
    _pendingRecoveryPrompt = true;
    _lastResult = null;
    notifyListeners();
    return true;
  }

  /// App lifecycle hook: checkpoints on backgrounding and syncs capped time on resume.
  void handleAppLifecycleState(AppLifecycleState state) {
    final session = _activeSession;
    if (session == null) {
      return;
    }
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        if (session.running) {
          _commitRunningCheckpoint(_clock.monotonicElapsed(), currentElapsedMs());
        } else {
          checkpoint();
        }
        break;
      case AppLifecycleState.resumed:
        if (session.running) {
          syncTick();
        }
        break;
    }
  }
}
