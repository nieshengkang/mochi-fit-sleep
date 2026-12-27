import '../../core/sync/records_models.dart';
import '../../core/time/beijing_clock.dart';

/// Six V1 workout items (PRD §03.1).
enum WorkoutType {
  walk('walk'),
  stretch('stretch'),
  run('run'),
  rope('rope'),
  strength('strength'),
  kettlebell('kettlebell');

  const WorkoutType(this.id);

  final String id;

  static WorkoutType? fromId(String? raw) {
    for (final item in WorkoutType.values) {
      if (item.id == raw) {
        return item;
      }
    }
    return null;
  }
}

/// Entry origin for back-navigation from 06 Sport Timer (PRD §00.2, §06.2, B01, B09).
enum WorkoutOrigin {
  home('今日', '返回今日'),
  sport('运动', '返回运动'),
  sleep('助眠', '返回助眠');

  const WorkoutOrigin(this.tabLabel, this.backButtonLabel);

  final String tabLabel;
  final String backButtonLabel;
}

class WorkoutSpec {
  const WorkoutSpec({
    required this.type,
    required this.name,
    required this.plannedMinutes,
    required this.openingDesc,
    required this.cardAssetPath,
    required this.timerAssetPath,
    required this.usesBounceAnimation,
  });

  final WorkoutType type;
  final String name;
  final int plannedMinutes;
  final String openingDesc;
  final String cardAssetPath;
  final String timerAssetPath;
  final bool usesBounceAnimation;

  int get plannedSeconds => plannedMinutes * 60;
}

/// Minimum accumulated active seconds required for check-in/save eligibility.
const int kMinValidWorkoutSeconds = 300;

/// Required continuous hold duration to end an active workout via button (B03).
const Duration kHoldToEndDuration = Duration(milliseconds: 1500);

/// Periodic checkpoint interval for authorized crash recovery (PRD §06.3).
const Duration kWorkoutCheckpointInterval = Duration(seconds: 5);

/// Ordered 2x3 quick-workout catalog matching PRD §03.1 & B10.
const List<WorkoutSpec> kQuickWorkouts = <WorkoutSpec>[
  WorkoutSpec(
    type: WorkoutType.walk,
    name: '轻松走',
    plannedMinutes: 10,
    openingDesc: '选一段平坦的路，按舒服的步子走',
    cardAssetPath: 'assets/images/ip_sport_warmup.webp',
    timerAssetPath: 'assets/images/ip_sport_warmup.webp',
    usesBounceAnimation: false,
  ),
  WorkoutSpec(
    type: WorkoutType.stretch,
    name: '睡前拉伸',
    plannedMinutes: 10,
    openingDesc: '放松肩颈，缓慢伸展',
    cardAssetPath: 'assets/images/workout_stretch.webp',
    timerAssetPath: 'assets/images/workout_stretch.webp',
    usesBounceAnimation: false,
  ),
  WorkoutSpec(
    type: WorkoutType.run,
    name: '户外慢跑',
    plannedMinutes: 20,
    openingDesc: '选安全开阔的路线，保持舒适的配速',
    cardAssetPath: 'assets/images/workout_run.webp',
    timerAssetPath: 'assets/images/workout_run.webp',
    usesBounceAnimation: true,
  ),
  WorkoutSpec(
    type: WorkoutType.rope,
    name: '跳绳',
    plannedMinutes: 15,
    openingDesc: '在平整空地上轻轻落地',
    cardAssetPath: 'assets/images/workout_rope.webp',
    timerAssetPath: 'assets/images/ip_sport_rope.webp',
    usesBounceAnimation: true,
  ),
  WorkoutSpec(
    type: WorkoutType.strength,
    name: '力量训练',
    plannedMinutes: 20,
    openingDesc: '选合适的重量，慢慢发力',
    cardAssetPath: 'assets/images/ip_sport_strength.webp',
    timerAssetPath: 'assets/images/ip_sport_strength.webp',
    usesBounceAnimation: false,
  ),
  WorkoutSpec(
    type: WorkoutType.kettlebell,
    name: '壶铃训练',
    plannedMinutes: 10,
    openingDesc: '双手握稳壶铃，保持动作平稳',
    cardAssetPath: 'assets/images/ip_sport_kettlebell.webp',
    timerAssetPath: 'assets/images/ip_sport_kettlebell.webp',
    usesBounceAnimation: false,
  ),
];

WorkoutSpec specForWorkout(WorkoutType type) {
  for (final spec in kQuickWorkouts) {
    if (spec.type == type) {
      return spec;
    }
  }
  return kQuickWorkouts.first;
}

class ActiveWorkoutSession {
  const ActiveWorkoutSession({
    required this.sessionId,
    required this.spec,
    required this.origin,
    required this.startedAtUtc,
    required this.accumulatedMs,
    required this.running,
    this.saveEligibleAtStart = false,
    this.wasRecovered = false,
  });

  final String sessionId;
  final WorkoutSpec spec;
  final WorkoutOrigin origin;
  final DateTime startedAtUtc;
  final int accumulatedMs;
  final bool running;
  final bool saveEligibleAtStart;
  final bool wasRecovered;

  int get plannedSeconds => spec.plannedSeconds;
  int get totalMs => plannedSeconds * 1000;
  String get startDayKeyBeijing => BeijingDateTime.fromUtc(startedAtUtc).dayKey;

  ActiveWorkoutSession copyWith({
    WorkoutOrigin? origin,
    int? accumulatedMs,
    bool? running,
    bool? saveEligibleAtStart,
    bool? wasRecovered,
  }) {
    return ActiveWorkoutSession(
      sessionId: sessionId,
      spec: spec,
      origin: origin ?? this.origin,
      startedAtUtc: startedAtUtc,
      accumulatedMs: accumulatedMs ?? this.accumulatedMs,
      running: running ?? this.running,
      saveEligibleAtStart: saveEligibleAtStart ?? this.saveEligibleAtStart,
      wasRecovered: wasRecovered ?? this.wasRecovered,
    );
  }
}

class WorkoutResult {
  const WorkoutResult({
    required this.sessionId,
    required this.spec,
    required this.origin,
    required this.startedAtUtc,
    required this.elapsedSeconds,
    DateTime? endedAtUtc,
    this.endReason = WorkoutEndReason.earlyStop,
    this.saveEligibleAtStart = false,
  }) : endedAtUtc = endedAtUtc ?? startedAtUtc;

  final String sessionId;
  final WorkoutSpec spec;
  final WorkoutOrigin origin;
  final DateTime startedAtUtc;
  final DateTime endedAtUtc;
  final int elapsedSeconds;
  final WorkoutEndReason endReason;
  final bool saveEligibleAtStart;

  int get plannedSeconds => spec.plannedSeconds;
  bool get isCompleted => elapsedSeconds >= plannedSeconds;
  bool get isQualified => elapsedSeconds >= kMinValidWorkoutSeconds;

  String get title {
    if (isCompleted) {
      return '完成本次计划！';
    }
    if (isQualified) {
      return '提前结束，也很棒！';
    }
    return '歇一歇也很好';
  }

  String get statusLabel =>
      isQualified ? '游客体验结果 · 离开后不保留' : '不足 5 分钟，本次不计入打卡';

  String get rainButtonLabel =>
      spec.type == WorkoutType.stretch ? '听一会儿雨声' : '睡前放松 · 听雨声';
}

class WorkoutRecoverySnapshot {
  const WorkoutRecoverySnapshot({
    required this.sessionId,
    required this.typeId,
    required this.plannedSeconds,
    required this.startedAtUtcIso,
    required this.accumulatedMs,
    required this.accountId,
    this.consentVersion,
  });

  final String sessionId;
  final String typeId;
  final int plannedSeconds;
  final String startedAtUtcIso;
  final int accumulatedMs;
  final String accountId;
  // Legacy snapshots have no evidence of uninterrupted consent.
  final int? consentVersion;

  Map<String, Object?> toJson() => <String, Object?>{
        'sessionId': sessionId,
        'typeId': typeId,
        'plannedSeconds': plannedSeconds,
        'startedAtUtcIso': startedAtUtcIso,
        'accumulatedMs': accumulatedMs,
        'accountId': accountId,
        if (consentVersion != null) 'consentVersion': consentVersion,
      };

  static WorkoutRecoverySnapshot? tryParse(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final sessionId = raw['sessionId'];
    final typeId = raw['typeId'];
    final plannedSeconds = raw['plannedSeconds'];
    final startedAtUtcIso = raw['startedAtUtcIso'];
    final accumulatedMs = raw['accumulatedMs'];
    final accountId = raw['accountId'];
    final version = raw['consentVersion'];
    if (sessionId is! String ||
        !RegExp(r'^[A-Za-z0-9._:-]{1,64}$').hasMatch(sessionId) ||
        typeId is! String ||
        plannedSeconds is! int ||
        startedAtUtcIso is! String ||
        accumulatedMs is! int ||
        (raw.containsKey('consentVersion') && (version is! int || version < 1)) ||
        accountId is! String ||
        accountId.isEmpty) {
      return null;
    }
    return WorkoutRecoverySnapshot(
      sessionId: sessionId,
      typeId: typeId,
      plannedSeconds: plannedSeconds,
      startedAtUtcIso: startedAtUtcIso,
      accumulatedMs: accumulatedMs,
      accountId: accountId,
      consentVersion: version as int?,
    );
  }
}
