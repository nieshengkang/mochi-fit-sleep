import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import 'sleep_audio_models.dart';

enum SleepEngineEventType {
  started,
  progress,
  bufferingChanged,
  paused,
  interrupted,
  completed,
  failed,
  notificationPermissionStatus,
  remoteCommand,
}

/// Typed events emitted from the native audio engine back to Dart.
class SleepAudioEngineEvent {
  const SleepAudioEngineEvent({
    required this.type,
    required this.generation,
    this.playedMs,
    this.buffering,
    this.pauseReason,
    this.failureKind,
    this.message,
    this.notificationsDenied,
    this.remoteCommand,
  });

  final SleepEngineEventType type;
  final int generation;
  final int? playedMs;
  final bool? buffering;
  final SleepPauseReason? pauseReason;
  final SleepFailureKind? failureKind;
  final String? message;
  final bool? notificationsDenied;
  final String? remoteCommand;

  static SleepAudioEngineEvent? tryFromMap(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final typeRaw = raw['type'];
    final genRaw = raw['generation'];
    final generation = genRaw is int ? genRaw : 0;
    final playedMsRaw = raw['playedMs'];
    final playedMs = playedMsRaw is int ? playedMsRaw : null;
    final buffering = raw['buffering'] is bool ? raw['buffering'] as bool : null;
    final reasonRaw = raw['reason'];
    final message = raw['message'] is String ? raw['message'] as String : null;
    final notificationsDenied = raw['notificationsDenied'] is bool
        ? raw['notificationsDenied'] as bool
        : null;
    final remoteCommand = raw['command'] is String ? raw['command'] as String : null;

    SleepPauseReason? pauseReason;
    if (reasonRaw == 'routeChanged') {
      pauseReason = SleepPauseReason.routeChanged;
    } else if (reasonRaw == 'call' || reasonRaw == 'audioFocus' || reasonRaw == 'interrupted') {
      pauseReason = SleepPauseReason.interrupted;
    } else if (reasonRaw == 'user') {
      pauseReason = SleepPauseReason.user;
    }

    switch (typeRaw) {
      case 'started':
        return SleepAudioEngineEvent(
          type: SleepEngineEventType.started,
          generation: generation,
          playedMs: playedMs,
        );
      case 'progress':
        return SleepAudioEngineEvent(
          type: SleepEngineEventType.progress,
          generation: generation,
          playedMs: playedMs,
          buffering: buffering,
        );
      case 'bufferingChanged':
        return SleepAudioEngineEvent(
          type: SleepEngineEventType.bufferingChanged,
          generation: generation,
          buffering: buffering,
        );
      case 'paused':
        return SleepAudioEngineEvent(
          type: SleepEngineEventType.paused,
          generation: generation,
          playedMs: playedMs,
          pauseReason: pauseReason ?? SleepPauseReason.user,
        );
      case 'interrupted':
        return SleepAudioEngineEvent(
          type: SleepEngineEventType.interrupted,
          generation: generation,
          playedMs: playedMs,
          pauseReason: pauseReason ?? SleepPauseReason.interrupted,
          message: message,
        );
      case 'completed':
        return SleepAudioEngineEvent(
          type: SleepEngineEventType.completed,
          generation: generation,
          playedMs: playedMs,
        );
      case 'failed':
        return SleepAudioEngineEvent(
          type: SleepEngineEventType.failed,
          generation: generation,
          playedMs: playedMs,
          failureKind: SleepFailureKind.fromWire(raw['kind'] as String?),
          message: message,
        );
      case 'notificationPermissionStatus':
        return SleepAudioEngineEvent(
          type: SleepEngineEventType.notificationPermissionStatus,
          generation: generation,
          notificationsDenied: notificationsDenied ?? false,
        );
      case 'remoteCommand':
        return SleepAudioEngineEvent(
          type: SleepEngineEventType.remoteCommand,
          generation: generation,
          remoteCommand: remoteCommand,
        );
      default:
        return null;
    }
  }
}

/// Abstract audio engine interface decoupled from Flutter UI for unit testing.
abstract class SleepAudioEngine {
  Stream<SleepAudioEngineEvent> get events;

  Future<SleepEngineCapabilities> queryCapabilities();

  Future<SleepEngineStartAck> startOrResume({
    required int generation,
    required String sessionId,
    required SleepTrackSpec track,
    required int offsetMs,
    required int totalMs,
    required bool isResume,
  });

  Future<void> pause({required int generation});

  Future<void> stop({required int generation});

  Future<int?> currentPlayedMs();

  Future<void> dispose();
}

/// Platform-channel bridge backed by iOS AVFoundation and Android AudioTrack service.
class MethodChannelSleepAudioEngine implements SleepAudioEngine {
  MethodChannelSleepAudioEngine({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
    bool? isSupportedHost,
  })  : _methodChannel =
            methodChannel ?? const MethodChannel('com.mochi.fitsleep/sleep_audio'),
        _eventChannel = eventChannel ??
            const EventChannel('com.mochi.fitsleep/sleep_audio/events'),
        _isSupportedHost = isSupportedHost ?? (Platform.isAndroid || Platform.isIOS);

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;
  final bool _isSupportedHost;
  final StreamController<SleepAudioEngineEvent> _controller =
      StreamController<SleepAudioEngineEvent>.broadcast();
  final Set<Timer> _pendingTimers = <Timer>{};
  StreamSubscription<dynamic>? _subscription;
  bool _listening = false;
  bool _disposed = false;

  Future<T?> _invokeMapWithTimeout<T>(
    String method,
    Duration timeout, {
    Map<String, Object?>? arguments,
  }) {
    final completer = Completer<T?>();
    final timer = Timer(timeout, () {
      if (!completer.isCompleted) {
        completer.completeError(TimeoutException('Channel timeout on $method', timeout));
      }
    });
    _pendingTimers.add(timer);
    _methodChannel.invokeMapMethod<String, dynamic>(method, arguments).then(
      (value) {
        timer.cancel();
        _pendingTimers.remove(timer);
        if (!completer.isCompleted) {
          completer.complete(value as T?);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        timer.cancel();
        _pendingTimers.remove(timer);
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      },
    );
    return completer.future;
  }

  void _ensureListening() {
    if (_listening || _disposed || !_isSupportedHost) {
      return;
    }
    _listening = true;
    try {
      _subscription = _eventChannel.receiveBroadcastStream().listen(
        (dynamic raw) {
          final parsed = SleepAudioEngineEvent.tryFromMap(raw);
          if (parsed != null && !_disposed) {
            _controller.add(parsed);
          }
        },
        onError: (Object _) {
          // Channel errors are surfaced through method failures instead of crashing.
        },
      );
    } on MissingPluginException {
      // Unsupported desktop/test host; capabilities() reports unavailable.
    } on PlatformException {
      // Ignore event stream setup errors on unsupported hosts.
    }
  }

  @override
  Stream<SleepAudioEngineEvent> get events {
    _ensureListening();
    return _controller.stream;
  }

  @override
  Future<SleepEngineCapabilities> queryCapabilities() async {
    if (!_isSupportedHost || _disposed) {
      return SleepEngineCapabilities.unavailable;
    }
    _ensureListening();
    try {
      final res = await _invokeMapWithTimeout<Map<String, dynamic>>(
        'queryCapabilities',
        const Duration(seconds: 3),
      );
      if (res == null) {
        return SleepEngineCapabilities.unavailable;
      }
      return SleepEngineCapabilities(
        supported: res['supported'] == true,
        supportsBackgroundAttempt: res['supportsBackgroundAttempt'] == true,
        notificationsDenied: res['notificationsDenied'] == true,
        platformName: (res['platform'] as String?) ?? 'unknown',
      );
    } on MissingPluginException {
      return SleepEngineCapabilities.unavailable;
    } on TimeoutException {
      return SleepEngineCapabilities.unavailable;
    } on PlatformException {
      return SleepEngineCapabilities.unavailable;
    }
  }

  @override
  Future<SleepEngineStartAck> startOrResume({
    required int generation,
    required String sessionId,
    required SleepTrackSpec track,
    required int offsetMs,
    required int totalMs,
    required bool isResume,
  }) async {
    if (!_isSupportedHost || _disposed) {
      return SleepEngineStartAck(
        accepted: false,
        playedMs: offsetMs,
        failureKind: SleepFailureKind.device,
        message: '当前环境暂不支持音频播放',
      );
    }
    _ensureListening();
    try {
      final res = await _invokeMapWithTimeout<Map<String, dynamic>>(
        'startOrResume',
        const Duration(seconds: 6),
        arguments: <String, Object?>{
          'generation': generation,
          'sessionId': sessionId,
          'trackId': track.trackId,
          'title': track.title,
          'sourceKind': track.sourceKind.name,
          'assetPath': track.assetPath,
          'remoteUri': track.remoteUri,
          'offsetMs': offsetMs,
          'totalMs': totalMs,
          'fadeOutMs': kSleepFadeOutSeconds * 1000,
          'isResume': isResume,
        },
      );
      if (res == null) {
        return SleepEngineStartAck(
          accepted: false,
          playedMs: offsetMs,
          failureKind: SleepFailureKind.device,
          message: '音频未能播放，点播放重试',
        );
      }
      final accepted = res['accepted'] == true;
      final playedMs = res['playedMs'] is int ? res['playedMs'] as int : offsetMs;
      return SleepEngineStartAck(
        accepted: accepted,
        playedMs: playedMs,
        failureKind: accepted ? null : SleepFailureKind.fromWire(res['kind'] as String?),
        message: res['message'] as String?,
      );
    } on MissingPluginException {
      return SleepEngineStartAck(
        accepted: false,
        playedMs: offsetMs,
        failureKind: SleepFailureKind.device,
        message: '当前环境暂不支持音频播放',
      );
    } on TimeoutException {
      // The platform may still be binding its service. Cancel that exact start
      // before reporting failure, otherwise it could begin playing much later.
      unawaited(stop(generation: generation));
      return SleepEngineStartAck(
        accepted: false,
        playedMs: offsetMs,
        failureKind: SleepFailureKind.device,
        message: '音频准备超时，点播放重试',
      );
    } on PlatformException catch (exc) {
      return SleepEngineStartAck(
        accepted: false,
        playedMs: offsetMs,
        failureKind: SleepFailureKind.fromWire(exc.code),
        message: exc.message ?? '音频未能播放，点播放重试',
      );
    }
  }

  @override
  Future<void> pause({required int generation}) async {
    if (!_isSupportedHost || _disposed) {
      return;
    }
    try {
      await _methodChannel.invokeMethod<void>(
        'pause',
        <String, Object?>{'generation': generation},
      );
    } on MissingPluginException {
      // No-op on unsupported hosts.
    } on PlatformException {
      // Ignore native teardown races; controller reconciles state cleanly.
    }
  }

  @override
  Future<void> stop({required int generation}) async {
    if (!_isSupportedHost || _disposed) {
      return;
    }
    try {
      await _methodChannel.invokeMethod<void>(
        'stop',
        <String, Object?>{'generation': generation},
      );
    } on MissingPluginException {
      // No-op on unsupported hosts.
    } on PlatformException {
      // Ignore native teardown races.
    }
  }

  @override
  Future<int?> currentPlayedMs() async {
    if (!_isSupportedHost || _disposed) {
      return null;
    }
    try {
      // Manual stop must not wait indefinitely for a missing hardware reading.
      return await _methodChannel
          .invokeMethod<int>('currentPlayedMs')
          .timeout(const Duration(milliseconds: 250), onTimeout: () => null);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    for (final timer in _pendingTimers) {
      timer.cancel();
    }
    _pendingTimers.clear();
    await _subscription?.cancel();
    _subscription = null;
    await _controller.close();
  }
}
