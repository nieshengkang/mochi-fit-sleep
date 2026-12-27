import '../../core/time/beijing_clock.dart';

/// Canonical default track slot aligned with GC contract `sleep_sessions.track_id`.
const String kDefaultSleepTrackId = 'rain_purr_v1';
const String kDefaultSleepTrackTitle = '雨声与猫呼噜';

/// Supported sleep timer tiers in minutes (PRD §07.1, OpenAPI totalSec).
const List<int> kSleepTimerOptionsMinutes = <int>[15, 30, 60];
const int kDefaultSleepTimerMinutes = 30;

/// Minimum actual playback seconds required to qualify for nightly recap (PRD §07.3).
const int kMinValidSleepSeconds = 300;

/// Smooth fade-out duration at the end of a sleep timer session (PRD §07.3).
const int kSleepFadeOutSeconds = 15;

/// Authorized crash-recovery checkpoint interval while playing (PRD §07.3, C08).
const Duration kSleepCheckpointInterval = Duration(seconds: 5);

/// Local storage key for authorized sleep playback crash recovery.
const String kSleepRecoveryStorageKey = 'mochi_sleep_recovery_v1';

/// Fail-closed promise flag until Q01 real-device lockscreen matrix passes.
const bool kBackgroundPlaybackPromiseEnabled = false;

bool isValidSleepTimerMinutes(int minutes) =>
    kSleepTimerOptionsMinutes.contains(minutes);

bool isValidSleepTotalSeconds(int totalSeconds) =>
    totalSeconds == 900 || totalSeconds == 1800 || totalSeconds == 3600;

enum SleepTrackSourceKind {
  synthesizedTest,
  bundledAsset,
  remoteUri,
}

/// Extensible descriptor allowing drop-in replacement once licensed audio arrives.
class SleepTrackSpec {
  const SleepTrackSpec({
    required this.trackId,
    required this.title,
    required this.sourceKind,
    required this.isTestPlaceholder,
    this.assetPath,
    this.remoteUri,
  });

  final String trackId;
  final String title;
  final SleepTrackSourceKind sourceKind;
  final bool isTestPlaceholder;
  final String? assetPath;
  final String? remoteUri;

  static const SleepTrackSpec defaultTestTrack = SleepTrackSpec(
    trackId: kDefaultSleepTrackId,
    title: kDefaultSleepTrackTitle,
    sourceKind: SleepTrackSourceKind.synthesizedTest,
    isTestPlaceholder: true,
  );
}

/// Playback lifecycle states defined in PRD §07.1 and SSOT.
enum SleepPlaybackState {
  idle,
  loading,
  playing,
  paused,
  failed,
  ended,
}

/// Reason why playback transitioned into [SleepPlaybackState.paused].
enum SleepPauseReason {
  user,
  interrupted,
  routeChanged,
}

/// Categorized playback error kinds per PRD §07.1.
enum SleepFailureKind {
  asset,
  network,
  device,
  unknown;

  static SleepFailureKind fromWire(String? raw) {
    switch (raw) {
      case 'asset':
        return SleepFailureKind.asset;
      case 'network':
        return SleepFailureKind.network;
      case 'device':
        return SleepFailureKind.device;
      default:
        return SleepFailureKind.unknown;
    }
  }
}

/// End reason values aligned 1:1 with OpenAPI `SleepSessionCreateRequest.endReason`.
enum SleepEndReason {
  timerEnded('timer_ended'),
  manualStop('manual_stop'),
  interrupted('interrupted');

  const SleepEndReason(this.wireValue);

  final String wireValue;
}

/// Honest outcome of a finished playback session in APP-08 (no fake cloud saves).
enum SleepSaveOutcome {
  notQualified,
  ineligibleGuestOrRevoked,
  pendingLocalIntegration,
}

/// Settlement record aligned with `SleepSessionCreateRequest` (no upload yet).
class SleepSessionResult {
  const SleepSessionResult({
    required this.sessionId,
    required this.trackId,
    required this.startAtUtc,
    required this.endedAtUtc,
    required this.totalSec,
    required this.seconds,
    required this.interrupted,
    required this.endReason,
    required this.saveEligible,
    required this.saveOutcome,
    required this.isTestAudio,
  });

  final String sessionId;
  final String trackId;
  final DateTime startAtUtc;
  final DateTime endedAtUtc;
  final int totalSec;
  final int seconds;
  final bool interrupted;
  final SleepEndReason endReason;
  final bool saveEligible;
  final SleepSaveOutcome saveOutcome;
  final bool isTestAudio;

  int get startAtMs => startAtUtc.toUtc().millisecondsSinceEpoch;
  int get endedAtMs => endedAtUtc.toUtc().millisecondsSinceEpoch;
  bool get isQualified => seconds >= kMinValidSleepSeconds;

  String get startDayKeyBeijing => BeijingDateTime.fromUtc(startAtUtc).dayKey;

  String get endHeadline {
    switch (endReason) {
      case SleepEndReason.timerEnded:
        return '定时结束，晚安';
      case SleepEndReason.manualStop:
        return '已停止播放';
      case SleepEndReason.interrupted:
        return '上次播放已中断';
    }
  }

  String get feedbackText {
    switch (saveOutcome) {
      case SleepSaveOutcome.notQualified:
        return '未满 5 分钟，这段不计入回顾';
      case SleepSaveOutcome.ineligibleGuestOrRevoked:
        return '这段播放未保存';
      case SleepSaveOutcome.pendingLocalIntegration:
        return '听雨时长已达标，正在同步保存';
    }
  }
}

/// Persisted crash-recovery snapshot (written only when authorized).
class SleepRecoverySnapshot {
  const SleepRecoverySnapshot({
    required this.accountId,
    required this.sessionId,
    required this.trackId,
    required this.totalSec,
    required this.startedAtUtcIso,
    required this.confirmedPlayedMs,
    required this.canSaveAtStart,
    this.consentVersion,
  });

  final String accountId;
  final String sessionId;
  final String trackId;
  final int totalSec;
  final String startedAtUtcIso;
  final int confirmedPlayedMs;
  final bool canSaveAtStart;
  // Legacy APP-08 snapshots predate versioned account consent.
  final int? consentVersion;

  Map<String, Object?> toJson() => <String, Object?>{
        'accountId': accountId,
        'sessionId': sessionId,
        'trackId': trackId,
        'totalSec': totalSec,
        'startedAtUtcIso': startedAtUtcIso,
        'confirmedPlayedMs': confirmedPlayedMs,
        'canSaveAtStart': canSaveAtStart,
        if (consentVersion != null) 'consentVersion': consentVersion,
      };

  static SleepRecoverySnapshot? tryParse(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final accountId = raw['accountId'];
    final sessionId = raw['sessionId'];
    final trackId = raw['trackId'];
    final totalSec = raw['totalSec'];
    final startedAtUtcIso = raw['startedAtUtcIso'];
    final confirmedPlayedMs = raw['confirmedPlayedMs'];
    final canSaveAtStart = raw['canSaveAtStart'];
    final consentVersion = raw['consentVersion'];

    if (accountId is! String ||
        accountId.isEmpty ||
        sessionId is! String ||
        !RegExp(r'^[A-Za-z0-9._:-]{1,64}$').hasMatch(sessionId) ||
        trackId is! String ||
        trackId.isEmpty ||
        totalSec is! int ||
        !isValidSleepTotalSeconds(totalSec) ||
        startedAtUtcIso is! String ||
        DateTime.tryParse(startedAtUtcIso) == null ||
        confirmedPlayedMs is! int ||
        confirmedPlayedMs < 0 ||
        confirmedPlayedMs > totalSec * 1000 ||
        (raw.containsKey('consentVersion') &&
            (consentVersion is! int || consentVersion < 1)) ||
        canSaveAtStart is! bool) {
      return null;
    }

    return SleepRecoverySnapshot(
      accountId: accountId,
      sessionId: sessionId,
      trackId: trackId,
      totalSec: totalSec,
      startedAtUtcIso: startedAtUtcIso,
      confirmedPlayedMs: confirmedPlayedMs,
      canSaveAtStart: canSaveAtStart,
      consentVersion: consentVersion as int?,
    );
  }
}

/// Capabilities reported by the underlying native audio engine.
class SleepEngineCapabilities {
  const SleepEngineCapabilities({
    required this.supported,
    required this.supportsBackgroundAttempt,
    required this.notificationsDenied,
    this.platformName = 'unknown',
  });

  final bool supported;
  final bool supportsBackgroundAttempt;
  final bool notificationsDenied;
  final String platformName;

  static const SleepEngineCapabilities unavailable = SleepEngineCapabilities(
    supported: false,
    supportsBackgroundAttempt: false,
    notificationsDenied: false,
    platformName: 'unavailable',
  );
}

class SleepEngineStartAck {
  const SleepEngineStartAck({
    required this.accepted,
    required this.playedMs,
    this.failureKind,
    this.message,
  });

  final bool accepted;
  final int playedMs;
  final SleepFailureKind? failureKind;
  final String? message;
}
