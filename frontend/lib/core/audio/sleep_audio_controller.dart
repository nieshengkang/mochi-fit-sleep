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
    this.readAuthState,
    this.trackSpec = SleepTrackSpec.defaultTestTrack,
    this.onSessionSettled,
  }) {
    _eventSub = _engine.events.listen(_handleEngineEvent);
    _refreshCapabilities();
  }

  final void Function(SleepSessionResult result)? onSessionSettled;

  /// AuthController can change before its asynchronous transition hooks finish.
  final SessionAuthState Function()? readAuthState;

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
  int _consentEpoch = 0;
  Future<void>? _pauseConfirmation;
  Future<void> _snapshotQueue = Future<void>.value();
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
  bool get saveEligible => _saveEligible && _hasLiveConsent;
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

  bool _sessionExpired(SessionAuthState auth) =>
      auth.isSessionExpiredAt(_clock.nowUtc().millisecondsSinceEpoch);

  bool get _hasLiveConsent {
    final live = readAuthState?.call() ?? _authState;
    return _authState.canPersistRecovery &&
        live.canPersistRecovery &&
        live.accountId == _authState.accountId &&
        live.consentVersion == _authState.consentVersion &&
        !_sessionExpired(_authState) &&
        !_sessionExpired(live);
  }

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
    if (_sessionId != null) {
      return saveEligible
          ? '当前会话满 5 分钟后将同步至云端（失败保留在待同步队列）'
          : '仅本次体验，不保存播放记录';
    }
    if (!_hasLiveConsent) {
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
    if (_disposed || isLoading || !isValidSleepTimerMinutes(minutes)) {
      return null;
    }
    SleepSessionResult? settled;
    final activeId = _sessionId;
    if (activeId != null) {
      settled = await stop();
      // The timer can finish while stop() is asking for the final position.
      // Honor the change only if this exact segment has just ended.
      if (_disposed || !isEnded || _lastResult?.sessionId != activeId) {
        return settled;
      }
      settled ??= _lastResult;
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
    final pending = _pauseConfirmation;
    if (isPaused && pending != null) {
      final activeGen = _generation;
      await pending;
      if (_disposed || activeGen != _generation || !isPaused) {
        return false;
      }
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
    final startEpoch = _consentEpoch;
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
        : _hasLiveConsent;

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
        // Both native engines ignore stops for an older generation.
        unawaited(_engine.stop(generation: requestGen));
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
      _saveEligible = startEligibleSnapshot &&
          startEpoch == _consentEpoch &&
          _hasLiveConsent;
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
    if (_disposed || requestGen != _generation) {
      return false;
    }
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
    _pauseReason = SleepPauseReason.user;
    _state = SleepPlaybackState.paused;
    // Rapid stop/resume commands must use the frame confirmed at pause, not
    // the earlier periodic progress sample (which may be just below 300 s).
    final confirmation = _confirmPausePosition(activeGen);
    _pauseConfirmation = confirmation;
    try {
      await confirmation;
    } finally {
      if (identical(_pauseConfirmation, confirmation)) {
        _pauseConfirmation = null;
      }
    }
    if (_disposed || activeGen != _generation || !isPaused) {
      return;
    }
    _buffering = false;
    await _checkpoint();
    if (!_disposed && activeGen == _generation) {
      notifyListeners();
    }
  }

  Future<void> _confirmPausePosition(int activeGen) async {
    await _engine.pause(generation: activeGen);
    if (_disposed || activeGen != _generation || _buffering) {
      return;
    }
    final confirmed = await _engine.currentPlayedMs();
    if (_disposed || activeGen != _generation || !isPaused) {
      return;
    }
    if (confirmed != null) {
      _playedMs = confirmed.clamp(_playedMs, totalMs);
    }
    if (_playedMs == totalMs) {
      await _settleSession(
        endReason: SleepEndReason.timerEnded,
        settledMs: totalMs,
      );
    }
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
    if (isPlaying && !_buffering) {
      final activeGen = _generation;
      final confirmed = await _engine.currentPlayedMs();
      if (_disposed || activeGen != _generation) {
        return null;
      }
      if (confirmed != null && isPlaying && !_buffering) {
        _playedMs = confirmed.clamp(_playedMs, totalMs);
      }
    }
    final pending = _pauseConfirmation;
    if (isPaused && pending != null) {
      final activeGen = _generation;
      await pending;
      if (_disposed || activeGen != _generation || !isPaused) {
        return null;
      }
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
    if (_disposed) {
      return;
    }
    final prev = _authState;
    _authState = next;

    final switchedOrLoggedOut = (prev.isLoggedIn && !next.isLoggedIn) ||
        (prev.isLoggedIn && next.isLoggedIn && prev.accountId != next.accountId);

    // A new login cannot restore uninterrupted eligibility to an old segment,
    // even when the account and consent version are unchanged.
    final lostConsent = !next.canPersistRecovery ||
        _sessionExpired(next) ||
        (prev.canPersistRecovery &&
            (_sessionExpired(prev) || prev.consentVersion != next.consentVersion));
    if (switchedOrLoggedOut || lostConsent) {
      ++_consentEpoch;
      _saveEligible = false;
    }
    if (switchedOrLoggedOut) {
      final nextGen = ++_generation;
      _pauseConfirmation = null;
      // Drop account-scoped state before yielding to the platform or storage.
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
      final stopping = _engine.stop(generation: nextGen);
      final clearing = _clearPersistedSnapshot();
      notifyListeners();
      await stopping;
      await clearing;
      return;
    }

    // Revoking save consent mid-playback keeps audio running, but permanently
    // disqualifies this segment from saving (C06).
    if (lostConsent) {
      final clearing = _clearPersistedSnapshot();
      notifyListeners();
      await clearing;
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
          final activeGen = _generation;
          final reported = await _engine.currentPlayedMs();
          if (reported != null && !_buffering && !_disposed &&
              activeGen == _generation && isPlaying) {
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
              if (!_disposed && activeGen == _generation) {
                notifyListeners();
              }
            }
          }
        }
        break;
    }
  }

  /// Restores last confirmed playback progress after unexpected exit by settling
  /// directly to `ended(interrupted)` without auto-playing sound (C08).
  Future<bool> restoreFromStorageIfAuthorized() async {
    if (_disposed || _state != SleepPlaybackState.idle) {
      return false;
    }
    final raw = _store.readString(kSleepRecoveryStorageKey);
    if (raw == null || raw.trim().isEmpty) {
      return false;
    }
    if (!_hasLiveConsent) {
      await _clearPersistedSnapshot();
      return false;
    }
    SleepRecoverySnapshot? snapshot;
    try {
      snapshot = SleepRecoverySnapshot.tryParse(jsonDecode(raw));
    } catch (_) {
      snapshot = null;
    }
    if (snapshot == null ||
        _settledSessionIds.contains(snapshot.sessionId) ||
        snapshot.accountId != _authState.accountId ||
        snapshot.trackId != trackSpec.trackId ||
        !snapshot.canSaveAtStart ||
        (snapshot.consentVersion != null &&
            snapshot.consentVersion != _authState.consentVersion)) {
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
            Duration(seconds: snapshot.confirmedPlayedMs ~/ 1000)) {
      await _clearPersistedSnapshot();
      return false;
    }

    _selectedMinutes = snapshot.totalSec ~/ 60;
    _sessionId = snapshot.sessionId;
    _startedAtUtc = startedAt;
    _playedMs = snapshot.confirmedPlayedMs.clamp(0, snapshot.totalSec * 1000);
    _canSaveAtStart = snapshot.canSaveAtStart;
    // A legacy snapshot can show confirmed seconds locally, but has no
    // evidence that this consent remained valid across the interruption.
    _saveEligible = snapshot.consentVersion == _authState.consentVersion;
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
    // Includes lock-screen commands queued before a pause, stop or account switch.
    if (event.generation != _generation) {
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
          if (_sessionId != null || isLoading) {
            unawaited(stop());
          }
          break;
      }
      return;
    }

    // Native pause events and the position query use separate channels.
    // Preserve the last confirmed frame if the query times out. Only the
    // in-flight pause may accept it, never a later callback while paused.
    if (isPaused &&
        _pauseConfirmation != null &&
        !_buffering &&
        event.playedMs != null &&
        (event.type == SleepEngineEventType.paused ||
            event.type == SleepEngineEventType.interrupted ||
            event.type == SleepEngineEventType.completed ||
            event.type == SleepEngineEventType.failed)) {
      _playedMs = event.playedMs!.clamp(_playedMs, totalMs);
      return;
    }

    // A route change or a system pause can arrive before the completion
    // callback even though the final frame has already played.
    if (isPlaying &&
        !_buffering &&
        (event.type == SleepEngineEventType.paused ||
            event.type == SleepEngineEventType.interrupted) &&
        (event.playedMs ?? 0) >= totalMs) {
      unawaited(_settleSession(
        endReason: SleepEndReason.timerEnded,
        settledMs: totalMs,
      ));
      return;
    }

    switch (event.type) {
      case SleepEngineEventType.started:
        if (isPlaying && !_buffering && event.playedMs != null) {
          _playedMs = event.playedMs!.clamp(_playedMs, totalMs);
          notifyListeners();
        }
        break;
      case SleepEngineEventType.bufferingChanged:
        final nextBuffering = event.buffering ?? false;
        if (isPlaying && _buffering != nextBuffering) {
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
          if (isPlaying && event.playedMs != null && !_buffering) {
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
        if (isPlaying && !_buffering && event.playedMs != null) {
          unawaited(
            _settleSession(
              endReason: SleepEndReason.timerEnded,
              settledMs: event.playedMs!.clamp(_playedMs, totalMs),
            ),
          );
        }
        break;
      case SleepEngineEventType.failed:
        if (_state == SleepPlaybackState.playing || _state == SleepPlaybackState.loading) {
          if (isPlaying && event.playedMs != null && !_buffering) {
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
    final settleEpoch = _consentEpoch;
    final eligible = saveEligible;
    final targetSeconds = totalSeconds;

    // The first native acknowledgement can arrive after playback starts.
    // Keep the wall interval consistent with the confirmed whole seconds.
    final now = _clock.nowUtc();
    final earliestEnd = startedAt.add(Duration(seconds: seconds));
    SleepSessionResult resultFor(bool canSave) {
      final SleepSaveOutcome outcome;
      if (seconds < kMinValidSleepSeconds) {
        outcome = SleepSaveOutcome.notQualified;
      } else if (!canSave) {
        outcome = SleepSaveOutcome.ineligibleGuestOrRevoked;
      } else {
        outcome = SleepSaveOutcome.pendingLocalIntegration;
      }
      return SleepSessionResult(
        sessionId: activeId,
        trackId: trackSpec.trackId,
        startAtUtc: startedAt,
        endedAtUtc: now.isBefore(earliestEnd) ? earliestEnd : now,
        totalSec: targetSeconds,
        seconds: seconds,
        interrupted: endReason == SleepEndReason.interrupted,
        endReason: endReason,
        saveEligible: canSave,
        saveOutcome: outcome,
        isTestAudio: trackSpec.isTestPlaceholder,
      );
    }
    final result = resultFor(eligible);

    _playedMs = clampedMs;
    _buffering = false;
    _loadingIsResume = false;
    _pauseReason = null;
    _failureKind = null;
    _failureMessage = null;
    _isRecoveryFailure = false;
    _lastResult = result;
    _state = SleepPlaybackState.ended;
    _sessionId = null;
    _startedAtUtc = null;

    // Stop immediately, even when a checkpoint is still flushing to disk.
    final clearing = _clearPersistedSnapshot();
    if (!alreadyClearedEngine) {
      await _engine.stop(generation: nextGen);
    }
    await clearing;
    // Sync reads the current token. Never hand a previous account's eligible
    // result to a new session after asynchronous stop/cleanup.
    if (eligible && (_disposed || settleEpoch != _consentEpoch || !_hasLiveConsent)) {
      final unsaved = resultFor(false);
      if (!_disposed && identical(_lastResult, result)) {
        _lastResult = unsaved;
        _saveEligible = false;
        notifyListeners();
      }
      return unsaved;
    }
    if (!_disposed && settleEpoch == _consentEpoch) {
      onSessionSettled?.call(result);
    }
    if (!_disposed) {
      notifyListeners();
    }
    return result;
  }

  String _nextSessionId() {
    final nowMs = _clock.nowUtc().millisecondsSinceEpoch;
    String id;
    do {
      _sessionCounter += 1;
      id = 'sleep-$nowMs-$_sessionCounter';
    } while (_settledSessionIds.contains(id));
    return id;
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
    if (activeId == null || startedAt == null || !_saveEligible || !_hasLiveConsent) {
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
      consentVersion: _authState.consentVersion,
    );
    // Ensure a slow write cannot resurrect a revoked or settled snapshot.
    _snapshotQueue = _snapshotQueue.then((_) async {
      if (_disposed || _sessionId != activeId || !_saveEligible || !_hasLiveConsent) {
        return;
      }
      try {
        await _store.writeString(kSleepRecoveryStorageKey, jsonEncode(snapshot.toJson()));
        if (_sessionId == activeId) {
          _lastCheckpointMs = snapshot.confirmedPlayedMs;
          _lastCheckpointWriteSucceeded = true;
        }
      } catch (_) {
        _lastCheckpointWriteSucceeded = false;
      }
    });
    await _snapshotQueue;
  }

  Future<void> _clearPersistedSnapshot() {
    _snapshotQueue = _snapshotQueue.then((_) async {
      try {
        await _store.remove(kSleepRecoveryStorageKey);
      } catch (_) {
        // Never interrupt silent finish or logout.
        _lastCheckpointWriteSucceeded = false;
      }
    });
    return _snapshotQueue;
  }

  @override
  void dispose() {
    _disposed = true;
    _eventSub?.cancel();
    _eventSub = null;
    super.dispose();
  }
}
