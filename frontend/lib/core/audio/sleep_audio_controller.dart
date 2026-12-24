import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../session/session_auth_state.dart';
import '../storage/local_kv_store.dart';
import '../time/beijing_clock.dart';
import 'sleep_audio_engine.dart';
import 'sleep_audio_models.dart';

/// Single-instance sleep audio state machine implementing PRD §04, §07 & C01-C08.
///
/// Key guarantees:
/// - Progress comes strictly from the media engine (buffering/pause never add time).
/// - Monotonic [generation] rejects late/out-of-order async callbacks after cancel.
/// - Settlement is strictly idempotent per [sessionId].
/// - Independent from [WorkoutController] (parallel clocks, never merged).
/// - Background lockscreen playback promise stays fail-closed until Q01 passes.
class SleepAudioController extends ChangeNotifier {
  SleepAudioController({
    required this._clock,
    required this._store,
    required this._engine,
    this._authState = const SessionAuthState.guest(),
    this.trackSpec = SleepTrackSpec.defaultTestTrack,
    this.onSessionSettled,
  }) {
    _eventSub = _engine.events.listen(_handleEngineEvent);
    _refreshCapabilities();
  }

  final void Function(SleepSessionResult result)? onSessionSettled;

  final AppClock _clock;
  final LocalKeyValueStore _store;
  final SleepAudioEngine _engine;
  final SleepTrackSpec trackSpec;

  SessionAuthState _authState;
  StreamSubscription<SleepAudioEngineEvent>? _eventSub;

  SleepPlaybackState _state = SleepPlaybackState.idle;
  int _selectedMinutes = kDefaultSleepTimerMinutes;
  String? _sessionId;
  DateTime? _startedAtUtc;
  int _playedMs = 0;
  int _lastCheckpointMs = 0;
  bool _buffering = false;
  bool _loadingIsResume = false;
  bool _canSaveAtStart = false;
  bool _saveEligible = false;
  bool _lastCheckpointWriteSucceeded = true;
  bool _notificationsDenied = false;
  bool _engineSupported = true;
  SleepPauseReason? _pauseReason;
  SleepFailureKind? _failureKind;
  String? _failureMessage;
  bool _isRecoveryFailure = false;
  SleepSessionResult? _lastResult;

  int _generation = 0;
  int _sessionCounter = 0;
  final Set<String> _settledSessionIds = <String>{};
  bool _disposed = false;

  // Read-only getters exposed to 04 / 06 / 07 UI.
  SleepPlaybackState get state => _state;
  int get selectedMinutes => _selectedMinutes;
  int get totalSeconds => _selectedMinutes * 60;
  int get totalMs => totalSeconds * 1000;
  String? get sessionId => _sessionId;
  DateTime? get startedAtUtc => _startedAtUtc;
  int get playedMs => _playedMs;
  int get elapsedSeconds => (_playedMs ~/ 1000).clamp(0, totalSeconds);
  int get remainingSeconds => math.max(0, totalSeconds - elapsedSeconds);
  double get progressRatio =>
      totalMs <= 0 ? 0.0 : (_playedMs / totalMs).clamp(0.0, 1.0);
  bool get buffering => _buffering;
  bool get hasActiveSession => _sessionId != null;
  bool get isPlaying => _state == SleepPlaybackState.playing;
  bool get isLoading => _state == SleepPlaybackState.loading;
  bool get isPaused => _state == SleepPlaybackState.paused;
  bool get isEnded => _state == SleepPlaybackState.ended;
  bool get isFailed => _state == SleepPlaybackState.failed;
  bool get canSaveAtStart => _canSaveAtStart;
  bool get saveEligible => _saveEligible;
  bool get lastCheckpointWriteSucceeded => _lastCheckpointWriteSucceeded;
  bool get notificationsDenied => _notificationsDenied;
  bool get engineSupported => _engineSupported;
  bool get isBackgroundPromiseEnabled => kBackgroundPlaybackPromiseEnabled;
  SleepPauseReason? get pauseReason => _pauseReason;
  SleepFailureKind? get failureKind => _failureKind;
  String? get failureMessage => _failureMessage;
  bool get isRecoveryFailure => _isRecoveryFailure;
  SleepSessionResult? get lastResult => _lastResult;
  int get currentGeneration => _generation;
  SessionAuthState get authState => _authState;

  /// Linear fade-out gain in the last 15 seconds (mirrors native audio ramp).
  double currentFadeGain() {
    final fadeWindowMs = kSleepFadeOutSeconds * 1000;
    final remainingMs = math.max(0, totalMs - _playedMs);
    if (remainingMs >= fadeWindowMs) {
      return 1.0;
    }
    return (remainingMs / fadeWindowMs).clamp(0.0, 1.0);
  }

  bool get isInFadeOutWindow =>
      _state == SleepPlaybackState.playing &&
      !_buffering &&
      (totalMs - _playedMs) <= kSleepFadeOutSeconds * 1000;

  /// True when switching timer tiers requires confirmation (active session exists).
  bool get requiresConfirmToChangeTimer =>
      _sessionId != null &&
      (_state == SleepPlaybackState.playing ||
          _state == SleepPlaybackState.paused ||
          (_state == SleepPlaybackState.failed && _isRecoveryFailure));

  String get statusLabel {
    switch (_state) {
      case SleepPlaybackState.idle:
        return '准备就绪 · 轻触播放';
      case SleepPlaybackState.loading:
        return '正在准备雨声…';
      case SleepPlaybackState.playing:
        if (_buffering) {
          return '缓冲中…';
        }
        if (isInFadeOutWindow) {
          return '最后 15 秒，正在轻柔渐弱…';
        }
        return '正在播放 · ${trackSpec.title}';
      case SleepPlaybackState.paused:
        if (_pauseReason == SleepPauseReason.routeChanged) {
          return '耳机已断开，已暂停播放';
        }
        if (_pauseReason == SleepPauseReason.interrupted) {
          return '播放已中断，点播放继续';
        }
        return '已暂停';
      case SleepPlaybackState.failed:
        return _failureMessage ?? '音频未能播放，点播放重试';
      case SleepPlaybackState.ended:
        return _lastResult?.endHeadline ?? '已停止播放';
    }
  }

  String get saveNoticeText {
    if (_state == SleepPlaybackState.ended && _lastResult != null) {
      return _lastResult!.feedbackText;
    }
    if (_sessionId != null && !_saveEligible) {
      return '仅本次体验，不保存播放记录';
    }
    if (_sessionId != null && _saveEligible) {
      return '当前会话满 5 分钟后将同步至云端（失败保留在待同步队列）';
    }
    if (!_authState.canPersistRecovery) {
      return '仅本次体验，不保存播放记录';
    }
    return '播放满 5 分钟后可计入夜间回顾';
  }

  Future<void> _refreshCapabilities() async {
    final caps = await _engine.queryCapabilities();
    if (_disposed) {
      return;
    }
    _engineSupported = caps.supported;
    _notificationsDenied = caps.notificationsDenied;
    notifyListeners();
  }

  /// Attempts to switch timer tier directly when allowed (C03).
  /// Returns `false` if confirmation is required or currently loading/invalid.
  bool selectTimerMinutesDirect(int minutes) {
    if (!isValidSleepTimerMinutes(minutes)) {
      return false;
    }
    if (_state == SleepPlaybackState.loading) {
      return false;
    }
    if (requiresConfirmToChangeTimer) {
      return false;
    }
    if (_selectedMinutes == minutes && _state == SleepPlaybackState.idle) {
      return true;
    }
    if (_selectedMinutes == minutes &&
        (_state == SleepPlaybackState.ended ||
            (_state == SleepPlaybackState.failed && !_isRecoveryFailure))) {
      return true;
    }
    _selectedMinutes = minutes;
    _sessionId = null;
    _startedAtUtc = null;
    _playedMs = 0;
    _lastCheckpointMs = 0;
    _buffering = false;
    _pauseReason = null;
    _failureKind = null;
    _failureMessage = null;
    _isRecoveryFailure = false;
    _canSaveAtStart = false;
    _saveEligible = false;
    _lastResult = null;
    _state = SleepPlaybackState.idle;
    notifyListeners();
    return true;
  }

  /// Settles the active session (if not already settled) and switches to [minutes]
  /// in `idle` state without auto-playing (C03).
  Future<SleepSessionResult?> confirmChangeTimerMinutes(int minutes) async {
    if (!isValidSleepTimerMinutes(minutes)) {
      return null;
    }
    SleepSessionResult? settled;
    if (_sessionId != null) {
      settled = await _settleSession(
        endReason: SleepEndReason.manualStop,
        settledMs: _playedMs,
      );
    }
    _selectedMinutes = minutes;
    _sessionId = null;
    _startedAtUtc = null;
    _playedMs = 0;
    _lastCheckpointMs = 0;
    _buffering = false;
    _pauseReason = null;
    _failureKind = null;
    _failureMessage = null;
    _isRecoveryFailure = false;
    _canSaveAtStart = false;
    _saveEligible = false;
    _lastResult = null;
    _state = SleepPlaybackState.idle;
    notifyListeners();
    return settled;
  }

  /// Starts a new session or resumes the existing paused/recovery-failed session.
  /// Strictly rejects duplicate calls while `loading` or already `playing`.
  Future<bool> playOrResume() async {
    if (_disposed || _state == SleepPlaybackState.loading || _state == SleepPlaybackState.playing) {
      return false;
    }

    final isResume = _sessionId != null &&
        (_state == SleepPlaybackState.paused ||
            (_state == SleepPlaybackState.failed && _isRecoveryFailure));

    if (!isResume) {
      _lastResult = null;
      _playedMs = 0;
      _lastCheckpointMs = 0;
      _sessionId = null;
      _startedAtUtc = null;
      _canSaveAtStart = false;
      _saveEligible = false;
    }

    final requestGen = ++_generation;
    _loadingIsResume = isResume;
    _buffering = false;
    _pauseReason = null;
    _failureKind = null;
    _failureMessage = null;
    _state = SleepPlaybackState.loading;
    notifyListeners();

    final candidateSessionId = isResume
        ? _sessionId!
        : _nextSessionId();
    final startEligibleSnapshot = isResume
        ? _canSaveAtStart
        : _authState.canPersistRecovery;

    final ack = await _engine.startOrResume(
      generation: requestGen,
      sessionId: candidateSessionId,
      track: trackSpec,
      offsetMs: isResume ? _playedMs : 0,
      totalMs: totalMs,
      isResume: isResume,
    );

    // Discard late callbacks after cancel, stop, account switch, or newer request (C04).
    if (_disposed || requestGen != _generation || _state != SleepPlaybackState.loading) {
      if (ack.accepted) {
        unawaited(_engine.stop(generation: _generation));
      }
      return false;
    }

    if (!ack.accepted) {
      _failureKind = ack.failureKind ?? SleepFailureKind.unknown;
      _failureMessage = _messageForFailure(_failureKind!, ack.message);
      _isRecoveryFailure = isResume;
      _state = SleepPlaybackState.failed;
      if (!isResume) {
        _sessionId = null;
        _startedAtUtc = null;
        _playedMs = 0;
        _canSaveAtStart = false;
        _saveEligible = false;
      }
      notifyListeners();
      return false;
    }

    if (!isResume) {
      _sessionId = candidateSessionId;
      _startedAtUtc = _clock.nowUtc();
      _canSaveAtStart = startEligibleSnapshot;
      _saveEligible = startEligibleSnapshot;
      _playedMs = ack.playedMs.clamp(0, totalMs);
      _lastCheckpointMs = _playedMs;
    } else {
      _playedMs = ack.playedMs.clamp(_playedMs, totalMs);
    }
    _isRecoveryFailure = false;
    _failureKind = null;
    _failureMessage = null;
    _pauseReason = null;
    _state = SleepPlaybackState.playing;
    await _checkpoint();
    notifyListeners();
    return true;
  }

  /// Cancels an in-flight load and drops late engine callbacks (C04).
  Future<void> cancelLoading() async {
    if (_disposed || _state != SleepPlaybackState.loading) {
      return;
    }
    final nextGen = ++_generation;
    final wasResume = _loadingIsResume;
    _loadingIsResume = false;
    _buffering = false;
    if (wasResume && _sessionId != null) {
      _state = SleepPlaybackState.paused;
      _pauseReason ??= SleepPauseReason.user;
    } else {
      _state = SleepPlaybackState.idle;
      _sessionId = null;
      _startedAtUtc = null;
      _playedMs = 0;
      _canSaveAtStart = false;
      _saveEligible = false;
    }
    notifyListeners();
    await _engine.stop(generation: nextGen);
  }

  /// User-initiated pause keeping the same sessionId and played position (C02).
  Future<void> pause() async {
    if (_disposed || _state != SleepPlaybackState.playing) {
      return;
    }
    final activeGen = _generation;
    _buffering = false;
    _pauseReason = SleepPauseReason.user;
    _state = SleepPlaybackState.paused;
    await _engine.pause(generation: activeGen);
    await _checkpoint();
    notifyListeners();
  }

  /// Convenience toggle used by 04 card play/pause circular button (C01/C02).
  Future<void> togglePlayPause() async {
    if (_state == SleepPlaybackState.playing) {
      await pause();
    } else if (_state != SleepPlaybackState.loading) {
      await playOrResume();
    }
  }

  /// Manual stop settling the current session idempotently at most once (C05).
  Future<SleepSessionResult?> stop() async {
    if (_disposed) {
      return null;
    }
    if (_state == SleepPlaybackState.loading) {
      await cancelLoading();
      return null;
    }
    if (_sessionId == null) {
      return null;
    }
    return _settleSession(
      endReason: SleepEndReason.manualStop,
      settledMs: _playedMs,
    );
  }

  /// Handles tapping "听雨" from 06 workout result (C07):
  /// - playing -> keep untouched
  /// - paused -> attempt resume
  /// - idle / ended / first-load failed -> attempt start
  Future<void> openFromWorkoutResult() async {
    if (_state == SleepPlaybackState.playing || _state == SleepPlaybackState.loading) {
      return;
    }
    await playOrResume();
  }

  /// Updates session/save-consent boundary (C06, ready for APP-10 integration).
  Future<void> updateAuthState(SessionAuthState next) async {
    final prev = _authState;
    _authState = next;

    final switchedOrLoggedOut = (prev.isLoggedIn && !next.isLoggedIn) ||
        (prev.isLoggedIn && next.isLoggedIn && prev.accountId != next.accountId);

    if (switchedOrLoggedOut) {
      final nextGen = ++_generation;
      await _engine.stop(generation: nextGen);
      await _clearPersistedSnapshot();
      _sessionId = null;
      _startedAtUtc = null;
      _playedMs = 0;
      _lastCheckpointMs = 0;
      _buffering = false;
      _loadingIsResume = false;
      _canSaveAtStart = false;
      _saveEligible = false;
      _pauseReason = null;
      _failureKind = null;
      _failureMessage = null;
      _isRecoveryFailure = false;
      _lastResult = null;
      _state = SleepPlaybackState.idle;
      notifyListeners();
      return;
    }

    // Revoking save consent mid-playback keeps audio running, but permanently
    // disqualifies this segment from saving (C06).
    if (!next.canPersistRecovery) {
      if (_sessionId != null) {
        _saveEligible = false;
      }
      await _clearPersistedSnapshot();
      notifyListeners();
    }
  }

  /// Reconciles playback state on app foreground/background without adding wall time.
  Future<void> handleAppLifecycleState(AppLifecycleState lifecycleState) async {
    if (_disposed) {
      return;
    }
    switch (lifecycleState) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        if (_sessionId != null) {
          await _checkpoint();
        }
        break;
      case AppLifecycleState.resumed:
        if (_state == SleepPlaybackState.playing) {
          final reported = await _engine.currentPlayedMs();
          if (reported != null && !_buffering && !_disposed && _state == SleepPlaybackState.playing) {
            final clamped = reported.clamp(_playedMs, totalMs);
            if (clamped != _playedMs) {
              _playedMs = clamped;
              if (_playedMs >= totalMs) {
                await _settleSession(
                  endReason: SleepEndReason.timerEnded,
                  settledMs: totalMs,
                );
                return;
              }
              await _checkpointIfDue();
              notifyListeners();
            }
          }
        }
        break;
    }
  }

  /// Restores last confirmed playback progress after unexpected exit by settling
  /// directly to `ended(interrupted)` without auto-playing sound (C08).
  Future<bool> restoreFromStorageIfAuthorized() async {
    if (_sessionId != null || _state == SleepPlaybackState.playing) {
      return false;
    }
    final raw = _store.readString(kSleepRecoveryStorageKey);
    if (raw == null || raw.trim().isEmpty) {
      return false;
    }
    if (!_authState.canPersistRecovery) {
      await _clearPersistedSnapshot();
      return false;
    }
    SleepRecoverySnapshot? snapshot;
    try {
      snapshot = SleepRecoverySnapshot.tryParse(jsonDecode(raw));
    } catch (_) {
      snapshot = null;
    }
    if (snapshot == null || snapshot.accountId != _authState.accountId) {
      await _clearPersistedSnapshot();
      return false;
    }
    final startedAt = DateTime.tryParse(snapshot.startedAtUtcIso)?.toUtc();
    if (startedAt == null) {
      await _clearPersistedSnapshot();
      return false;
    }

    await _clearPersistedSnapshot();
    _selectedMinutes = snapshot.totalSec ~/ 60;
    _sessionId = snapshot.sessionId;
    _startedAtUtc = startedAt;
    _playedMs = snapshot.confirmedPlayedMs.clamp(0, snapshot.totalSec * 1000);
    _canSaveAtStart = snapshot.canSaveAtStart;
    _saveEligible = false; // Interrupted across process death; eligible only if confirmed allowed.
    if (snapshot.canSaveAtStart && _authState.canPersistRecovery) {
      _saveEligible = true;
    }
    final settled = await _settleSession(
      endReason: SleepEndReason.interrupted,
      settledMs: _playedMs,
      alreadyClearedEngine: true,
    );
    return settled != null;
  }

  void _handleEngineEvent(SleepAudioEngineEvent event) {
    if (_disposed) {
      return;
    }
    if (event.type == SleepEngineEventType.notificationPermissionStatus) {
      _notificationsDenied = event.notificationsDenied ?? false;
      notifyListeners();
      return;
    }
    if (event.type == SleepEngineEventType.remoteCommand) {
      switch (event.remoteCommand) {
        case 'play':
          if (_state == SleepPlaybackState.paused) {
            unawaited(playOrResume());
          }
          break;
        case 'pause':
          if (_state == SleepPlaybackState.playing) {
            unawaited(pause());
          }
          break;
        case 'stop':
          if (_sessionId != null) {
            unawaited(stop());
          }
          break;
      }
      return;
    }

    // Strict generation guard drops all stale or out-of-order callbacks (C04).
    if (event.generation != _generation) {
      return;
    }

    switch (event.type) {
      case SleepEngineEventType.started:
        if (_state == SleepPlaybackState.playing && event.playedMs != null) {
          _playedMs = event.playedMs!.clamp(_playedMs, totalMs);
          notifyListeners();
        }
        break;
      case SleepEngineEventType.bufferingChanged:
        final nextBuffering = event.buffering ?? false;
        if (_buffering != nextBuffering) {
          _buffering = nextBuffering;
          notifyListeners();
        }
        break;
      case SleepEngineEventType.progress:
        if (_state != SleepPlaybackState.playing) {
          return;
        }
        if (event.buffering != null) {
          _buffering = event.buffering!;
        }
        // Progress never advances while buffering (PRD §07.3, C10).
        if (_buffering || event.playedMs == null) {
          notifyListeners();
          return;
        }
        final nextMs = event.playedMs!.clamp(_playedMs, totalMs);
        if (nextMs != _playedMs) {
          _playedMs = nextMs;
          if (_playedMs >= totalMs) {
            unawaited(
              _settleSession(
                endReason: SleepEndReason.timerEnded,
                settledMs: totalMs,
              ),
            );
            return;
          }
          unawaited(_checkpointIfDue());
        }
        notifyListeners();
        break;
      case SleepEngineEventType.paused:
        if (_state == SleepPlaybackState.playing) {
          if (event.playedMs != null && !_buffering) {
            _playedMs = event.playedMs!.clamp(_playedMs, totalMs);
          }
          _buffering = false;
          _pauseReason = event.pauseReason ?? SleepPauseReason.user;
          _state = SleepPlaybackState.paused;
          unawaited(_checkpoint());
          notifyListeners();
        }
        break;
      case SleepEngineEventType.interrupted:
        if (_state == SleepPlaybackState.playing || _state == SleepPlaybackState.loading) {
          if (event.playedMs != null && !_buffering) {
            _playedMs = event.playedMs!.clamp(_playedMs, totalMs);
          }
          _buffering = false;
          _pauseReason = event.pauseReason ?? SleepPauseReason.interrupted;
          if (_state == SleepPlaybackState.loading && !_loadingIsResume) {
            _failureKind = SleepFailureKind.device;
            _failureMessage = event.message ?? '音频已中断，点播放重试';
            _isRecoveryFailure = false;
            _sessionId = null;
            _startedAtUtc = null;
            _playedMs = 0;
            _state = SleepPlaybackState.failed;
          } else {
            _state = SleepPlaybackState.paused;
            unawaited(_checkpoint());
          }
          notifyListeners();
        }
        break;
      case SleepEngineEventType.completed:
        if (_state == SleepPlaybackState.playing) {
          unawaited(
            _settleSession(
              endReason: SleepEndReason.timerEnded,
              settledMs: event.playedMs != null
                  ? event.playedMs!.clamp(_playedMs, totalMs)
                  : totalMs,
            ),
          );
        }
        break;
      case SleepEngineEventType.failed:
        if (_state == SleepPlaybackState.playing || _state == SleepPlaybackState.loading) {
          if (event.playedMs != null && !_buffering && _sessionId != null) {
            _playedMs = event.playedMs!.clamp(_playedMs, totalMs);
          }
          _buffering = false;
          _failureKind = event.failureKind ?? SleepFailureKind.unknown;
          _failureMessage = _messageForFailure(_failureKind!, event.message);
          _isRecoveryFailure = _sessionId != null;
          _state = SleepPlaybackState.failed;
          if (_sessionId != null) {
            unawaited(_checkpoint());
          }
          notifyListeners();
        }
        break;
      case SleepEngineEventType.notificationPermissionStatus:
      case SleepEngineEventType.remoteCommand:
        break;
    }
  }

  Future<SleepSessionResult?> _settleSession({
    required SleepEndReason endReason,
    required int settledMs,
    bool alreadyClearedEngine = false,
  }) async {
    final activeId = _sessionId;
    final startedAt = _startedAtUtc;
    if (activeId == null || startedAt == null || _settledSessionIds.contains(activeId)) {
      return null;
    }
    _settledSessionIds.add(activeId);

    final nextGen = ++_generation;
    final clampedMs = settledMs.clamp(_playedMs, totalMs);
    final seconds = (clampedMs ~/ 1000).clamp(0, totalSeconds);
    final eligible = _saveEligible && _authState.canPersistRecovery;
    final SleepSaveOutcome outcome;
    if (seconds < kMinValidSleepSeconds) {
      outcome = SleepSaveOutcome.notQualified;
    } else if (!eligible) {
      outcome = SleepSaveOutcome.ineligibleGuestOrRevoked;
    } else {
      outcome = SleepSaveOutcome.pendingLocalIntegration;
    }

    final result = SleepSessionResult(
      sessionId: activeId,
      trackId: trackSpec.trackId,
      startAtUtc: startedAt,
      endedAtUtc: _clock.nowUtc(),
      totalSec: totalSeconds,
      seconds: seconds,
      interrupted: endReason == SleepEndReason.interrupted,
      endReason: endReason,
      saveEligible: eligible,
      saveOutcome: outcome,
      isTestAudio: trackSpec.isTestPlaceholder,
    );

    _playedMs = clampedMs;
    _buffering = false;
    _loadingIsResume = false;
    _pauseReason = null;
    _failureKind = null;
    _failureMessage = null;
    _isRecoveryFailure = false;
    _lastResult = result;
    _state = SleepPlaybackState.ended;

    await _clearPersistedSnapshot();
    if (!alreadyClearedEngine) {
      await _engine.stop(generation: nextGen);
    }
    notifyListeners();
    onSessionSettled?.call(result);
    return result;
  }

  String _nextSessionId() {
    _sessionCounter += 1;
    return 'sleep-${_clock.nowUtc().millisecondsSinceEpoch}-$_sessionCounter';
  }

  String _messageForFailure(SleepFailureKind kind, String? fallback) {
    if (fallback != null && fallback.trim().isNotEmpty) {
      return fallback;
    }
    switch (kind) {
      case SleepFailureKind.asset:
        return '音频资源暂不可用，点播放重试';
      case SleepFailureKind.network:
        return '网络中断导致无法加载，点播放重试';
      case SleepFailureKind.device:
        return '音频设备暂不可用，点播放重试';
      case SleepFailureKind.unknown:
        return '音频未能播放，点播放重试';
    }
  }

  Future<void> _checkpointIfDue() async {
    if (_playedMs - _lastCheckpointMs >= kSleepCheckpointInterval.inMilliseconds) {
      await _checkpoint();
    }
  }

  Future<void> _checkpoint() async {
    final activeId = _sessionId;
    final startedAt = _startedAtUtc;
    if (activeId == null || startedAt == null || !_authState.canPersistRecovery) {
      return;
    }
    final snapshot = SleepRecoverySnapshot(
      accountId: _authState.accountId!,
      sessionId: activeId,
      trackId: trackSpec.trackId,
      totalSec: totalSeconds,
      startedAtUtcIso: startedAt.toUtc().toIso8601String(),
      confirmedPlayedMs: _playedMs,
      canSaveAtStart: _canSaveAtStart,
    );
    try {
      await _store.writeString(kSleepRecoveryStorageKey, jsonEncode(snapshot.toJson()));
      _lastCheckpointMs = _playedMs;
      _lastCheckpointWriteSucceeded = true;
    } catch (_) {
      _lastCheckpointWriteSucceeded = false;
    }
  }

  Future<void> _clearPersistedSnapshot() async {
    try {
      await _store.remove(kSleepRecoveryStorageKey);
    } catch (_) {
      // Ignore cleanup failures; never interrupt silent finish or logout.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _eventSub?.cancel();
    _eventSub = null;
    super.dispose();
  }
}
