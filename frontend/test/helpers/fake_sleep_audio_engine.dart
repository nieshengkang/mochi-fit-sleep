import 'dart:async';

import 'package:mochi_fit_sleep/core/audio/sleep_audio_engine.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_models.dart';

/// Deterministic fake engine for unit and widget tests (no platform channel).
class FakeSleepAudioEngine implements SleepAudioEngine {
  FakeSleepAudioEngine({
    this.capabilities = const SleepEngineCapabilities(
      supported: true,
      supportsBackgroundAttempt: true,
      notificationsDenied: false,
      platformName: 'fake',
    ),
    this.autoAcceptStart = true,
  });

  final StreamController<SleepAudioEngineEvent> _events =
      StreamController<SleepAudioEngineEvent>.broadcast();

  SleepEngineCapabilities capabilities;
  bool autoAcceptStart;
  SleepEngineStartAck? nextStartAck;
  Completer<SleepEngineStartAck>? pendingStartCompleter;
  int? reportedPlayedMs;

  int startCallCount = 0;
  int pauseCallCount = 0;
  int stopCallCount = 0;
  int? lastStartGeneration;
  int? lastStartOffsetMs;
  int? lastStartTotalMs;
  bool? lastStartIsResume;
  int? lastStopGeneration;

  @override
  Stream<SleepAudioEngineEvent> get events => _events.stream;

  @override
  Future<SleepEngineCapabilities> queryCapabilities() async => capabilities;

  @override
  Future<SleepEngineStartAck> startOrResume({
    required int generation,
    required String sessionId,
    required SleepTrackSpec track,
    required int offsetMs,
    required int totalMs,
    required bool isResume,
  }) async {
    startCallCount += 1;
    lastStartGeneration = generation;
    lastStartOffsetMs = offsetMs;
    lastStartTotalMs = totalMs;
    lastStartIsResume = isResume;

    if (pendingStartCompleter != null) {
      return pendingStartCompleter!.future;
    }
    if (nextStartAck != null) {
      final ack = nextStartAck!;
      nextStartAck = null;
      return ack;
    }
    if (!autoAcceptStart) {
      return SleepEngineStartAck(
        accepted: false,
        playedMs: offsetMs,
        failureKind: SleepFailureKind.asset,
        message: '音频资源暂不可用，点播放重试',
      );
    }
    return SleepEngineStartAck(accepted: true, playedMs: offsetMs);
  }

  @override
  Future<void> pause({required int generation}) async {
    pauseCallCount += 1;
  }

  @override
  Future<void> stop({required int generation}) async {
    stopCallCount += 1;
    lastStopGeneration = generation;
  }

  @override
  Future<int?> currentPlayedMs() async => reportedPlayedMs;

  void emit(SleepAudioEngineEvent event) {
    if (!_events.isClosed) {
      _events.add(event);
    }
  }

  @override
  Future<void> dispose() async {
    await _events.close();
  }
}
