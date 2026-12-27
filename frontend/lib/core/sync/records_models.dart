import '../session/session_auth_state.dart';
import '../time/beijing_clock.dart';

/// Backend-aligned end reason for `POST /api/v1/workouts`.
enum WorkoutEndReason {
  completed('completed'),
  earlyStop('early_stop'),
  recoveredStop('recovered_stop');

  const WorkoutEndReason(this.wireValue);

  final String wireValue;

  static WorkoutEndReason fromWire(String? raw) {
    switch (raw) {
      case 'completed':
        return WorkoutEndReason.completed;
      case 'recovered_stop':
        return WorkoutEndReason.recoveredStop;
      default:
        return WorkoutEndReason.earlyStop;
    }
  }

  String get displayLabel {
    switch (this) {
      case WorkoutEndReason.completed:
        return '已完成';
      case WorkoutEndReason.earlyStop:
        return '提前结束';
      case WorkoutEndReason.recoveredStop:
        return '恢复后结束';
    }
  }
}

/// Source entry discriminator for `POST /api/v1/workouts` (A03 exception).
enum WorkoutSourceEntry {
  normal('normal'),
  a03ResultException('a03_result_exception');

  const WorkoutSourceEntry(this.wireValue);

  final String wireValue;

  static WorkoutSourceEntry fromWire(String? raw) =>
      raw == 'a03_result_exception'
          ? WorkoutSourceEntry.a03ResultException
          : WorkoutSourceEntry.normal;
}

/// Category enum aligned with `GET /api/v1/records/history?category=...`.
enum RecordHistoryCategory {
  workouts('workouts'),
  sessions('sessions'),
  journals('journals');

  const RecordHistoryCategory(this.wireValue);

  final String wireValue;
}

/// Response DTO for `POST /api/v1/workouts` and `POST /api/v1/sessions`.
class ActivityConfirmResponseModel {
  const ActivityConfirmResponseModel({
    required this.recordId,
    required this.activityDay,
    required this.seconds,
    required this.confirmedAtMs,
    required this.newlyGrantedTrophy,
    this.status = 'confirmed',
  });

  final String recordId;
  final String activityDay;
  final int seconds;
  final int confirmedAtMs;
  final bool newlyGrantedTrophy;
  final String status;

  factory ActivityConfirmResponseModel.fromJson(Map<String, dynamic> json) {
    return ActivityConfirmResponseModel(
      recordId: (json['recordId'] as String?) ?? '',
      activityDay: (json['activityDay'] as String?) ?? '',
      seconds: (json['seconds'] as num?)?.toInt() ?? 0,
      confirmedAtMs: (json['confirmedAtMs'] as num?)?.toInt() ?? 0,
      newlyGrantedTrophy: json['newlyGrantedTrophy'] == true,
      status: (json['status'] as String?) ?? 'confirmed',
    );
  }
}

/// Response DTO for `DELETE /api/v1/workouts/{id}` and `DELETE /api/v1/sessions/{id}`.
class DeleteRecordResponseModel {
  const DeleteRecordResponseModel({
    required this.recordId,
    required this.deleted,
    required this.deletedAtMs,
  });

  final String recordId;
  final bool deleted;
  final int deletedAtMs;

  factory DeleteRecordResponseModel.fromJson(Map<String, dynamic> json) {
    return DeleteRecordResponseModel(
      recordId: (json['recordId'] as String?) ?? '',
      deleted: json['deleted'] == true,
      deletedAtMs: (json['deletedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Confirmed journal record summary (read-only in APP-12; editing belongs to APP-14).
class JournalSummaryModel {
  const JournalSummaryModel({
    required this.journalId,
    required this.wakeDay,
    required this.mood,
    required this.version,
    required this.updatedAtMs,
    this.bedAtMs,
    this.wakeAtMs,
    this.bedDurationMin,
  });

  final String journalId;
  final String wakeDay;
  final String mood;
  final int? bedAtMs;
  final int? wakeAtMs;
  final int? bedDurationMin;
  final int version;
  final int updatedAtMs;

  String get moodLabel {
    switch (mood) {
      case 'good':
        return '睡得不错';
      case 'fine':
        return '一般';
      case 'poor':
        return '没休息好';
      default:
        return mood;
    }
  }

  factory JournalSummaryModel.fromJson(Map<String, dynamic> json) {
    return JournalSummaryModel(
      journalId: (json['journalId'] as String?) ?? (json['recordId'] as String?) ?? '',
      wakeDay: (json['wakeDay'] as String?) ?? '',
      mood: (json['mood'] as String?) ?? 'fine',
      bedAtMs: (json['bedAtMs'] as num?)?.toInt(),
      wakeAtMs: (json['wakeAtMs'] as num?)?.toInt(),
      bedDurationMin: (json['bedDurationMin'] as num?)?.toInt(),
      version: (json['version'] as num?)?.toInt() ?? 1,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'journalId': journalId,
        'wakeDay': wakeDay,
        'mood': mood,
        'bedAtMs': bedAtMs,
        'wakeAtMs': wakeAtMs,
        'bedDurationMin': bedDurationMin,
        'version': version,
        'updatedAtMs': updatedAtMs,
      };
}

/// Response DTO for `GET /api/v1/home/summary?day=YYYY-MM-DD`.
class HomeSummaryModel {
  const HomeSummaryModel({
    required this.day,
    required this.nightStretchSeconds,
    required this.nightSleepSeconds,
    required this.todayWorkoutCount,
    required this.todayWorkoutSeconds,
    this.todayJournal,
  });

  final String day;
  final int nightStretchSeconds;
  final int nightSleepSeconds;
  final int todayWorkoutCount;
  final int todayWorkoutSeconds;
  final JournalSummaryModel? todayJournal;

  /// Total minutes strictly floored AFTER summing seconds.
  int get todayWorkoutMinutes => todayWorkoutSeconds ~/ 60;
  int get nightStretchMinutes => nightStretchSeconds ~/ 60;
  int get nightSleepMinutes => nightSleepSeconds ~/ 60;

  factory HomeSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawJournal = json['todayJournal'];
    return HomeSummaryModel(
      day: (json['day'] as String?) ?? '',
      nightStretchSeconds: (json['nightStretchSeconds'] as num?)?.toInt() ?? 0,
      nightSleepSeconds: (json['nightSleepSeconds'] as num?)?.toInt() ?? 0,
      todayWorkoutCount: (json['todayWorkoutCount'] as num?)?.toInt() ?? 0,
      todayWorkoutSeconds: (json['todayWorkoutSeconds'] as num?)?.toInt() ?? 0,
      todayJournal: rawJournal is Map
          ? JournalSummaryModel.fromJson(Map<String, dynamic>.from(rawJournal))
          : null,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'day': day,
        'nightStretchSeconds': nightStretchSeconds,
        'nightSleepSeconds': nightSleepSeconds,
        'todayWorkoutCount': todayWorkoutCount,
        'todayWorkoutSeconds': todayWorkoutSeconds,
        'todayJournal': todayJournal?.toJson(),
      };
}

/// Single confirmed workout item inside `WeeklyWorkoutsResponse.days[i].items`.
class WeeklyWorkoutItemModel {
  const WeeklyWorkoutItemModel({
    required this.workoutId,
    required this.type,
    required this.startAtMs,
    required this.totalSec,
    required this.seconds,
    required this.endReason,
  });

  final String workoutId;
  final String type;
  final int startAtMs;
  final int totalSec;
  final int seconds;
  final String endReason;

  factory WeeklyWorkoutItemModel.fromJson(Map<String, dynamic> json) {
    return WeeklyWorkoutItemModel(
      workoutId: (json['workoutId'] as String?) ?? '',
      type: (json['type'] as String?) ?? 'walk',
      startAtMs: (json['startAtMs'] as num?)?.toInt() ?? 0,
      totalSec: (json['totalSec'] as num?)?.toInt() ?? 600,
      seconds: (json['seconds'] as num?)?.toInt() ?? 0,
      endReason: (json['endReason'] as String?) ?? 'early_stop',
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'workoutId': workoutId,
        'type': type,
        'startAtMs': startAtMs,
        'totalSec': totalSec,
        'seconds': seconds,
        'endReason': endReason,
      };
}

/// Single day bucket inside `WeeklyWorkoutsResponse.days`.
class WeeklyDayBucketModel {
  const WeeklyDayBucketModel({
    required this.day,
    required this.totalSeconds,
    required this.items,
  });

  final String day;
  final int totalSeconds;
  final List<WeeklyWorkoutItemModel> items;

  int get totalMinutes => totalSeconds ~/ 60;

  factory WeeklyDayBucketModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = <WeeklyWorkoutItemModel>[];
    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is Map) {
          items.add(
            WeeklyWorkoutItemModel.fromJson(Map<String, dynamic>.from(raw)),
          );
        }
      }
    }
    return WeeklyDayBucketModel(
      day: (json['day'] as String?) ?? '',
      totalSeconds: (json['totalSeconds'] as num?)?.toInt() ?? 0,
      items: items,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'day': day,
        'totalSeconds': totalSeconds,
        'items': items.map((e) => e.toJson()).toList(growable: false),
      };
}

/// Response DTO for `GET /api/v1/workouts/weekly?weekStart=YYYY-MM-DD`.
class WeeklyWorkoutsModel {
  const WeeklyWorkoutsModel({
    required this.weekStart,
    required this.totalSeconds,
    required this.checkedDays,
    required this.days,
  });

  final String weekStart;
  final int totalSeconds;
  final int checkedDays;
  final List<WeeklyDayBucketModel> days;

  /// Sum seconds first, then floor to minutes (SSOT / PRD §03).
  int get totalMinutes => totalSeconds ~/ 60;

  WeeklyDayBucketModel? bucketForDay(String dayKey) {
    for (final bucket in days) {
      if (bucket.day == dayKey) {
        return bucket;
      }
    }
    return null;
  }

  factory WeeklyWorkoutsModel.fromJson(Map<String, dynamic> json) {
    final rawDays = json['days'];
    final days = <WeeklyDayBucketModel>[];
    if (rawDays is List) {
      for (final raw in rawDays) {
        if (raw is Map) {
          days.add(
            WeeklyDayBucketModel.fromJson(Map<String, dynamic>.from(raw)),
          );
        }
      }
    }
    return WeeklyWorkoutsModel(
      weekStart: (json['weekStart'] as String?) ?? '',
      totalSeconds: (json['totalSeconds'] as num?)?.toInt() ?? 0,
      checkedDays: (json['checkedDays'] as num?)?.toInt() ?? 0,
      days: days,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'weekStart': weekStart,
        'totalSeconds': totalSeconds,
        'checkedDays': checkedDays,
        'days': days.map((e) => e.toJson()).toList(growable: false),
      };
}

/// Confirmed workout history record from `GET /api/v1/records/history?category=workouts`.
class WorkoutHistoryItemModel {
  const WorkoutHistoryItemModel({
    required this.workoutId,
    required this.type,
    required this.activityDay,
    required this.startAtMs,
    required this.endedAtMs,
    required this.totalSec,
    required this.seconds,
    required this.endReason,
    required this.sourceEntry,
    required this.confirmedAtMs,
  });

  final String workoutId;
  final String type;
  final String activityDay;
  final int startAtMs;
  final int endedAtMs;
  final int totalSec;
  final int seconds;
  final String endReason;
  final String sourceEntry;
  final int confirmedAtMs;

  String get displayTitle => workoutTypeDisplayName(type);

  factory WorkoutHistoryItemModel.fromJson(Map<String, dynamic> json) {
    return WorkoutHistoryItemModel(
      workoutId: (json['workoutId'] as String?) ?? (json['recordId'] as String?) ?? '',
      type: (json['type'] as String?) ?? 'walk',
      activityDay: (json['activityDay'] as String?) ?? '',
      startAtMs: (json['startAtMs'] as num?)?.toInt() ?? 0,
      endedAtMs: (json['endedAtMs'] as num?)?.toInt() ?? 0,
      totalSec: (json['totalSec'] as num?)?.toInt() ?? 600,
      seconds: (json['seconds'] as num?)?.toInt() ?? 0,
      endReason: (json['endReason'] as String?) ?? 'early_stop',
      sourceEntry: (json['sourceEntry'] as String?) ?? 'normal',
      confirmedAtMs: (json['confirmedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'workoutId': workoutId,
        'type': type,
        'activityDay': activityDay,
        'startAtMs': startAtMs,
        'endedAtMs': endedAtMs,
        'totalSec': totalSec,
        'seconds': seconds,
        'endReason': endReason,
        'sourceEntry': sourceEntry,
        'confirmedAtMs': confirmedAtMs,
      };
}

/// Confirmed sleep audio history record from `GET /api/v1/records/history?category=sessions`.
class SleepHistoryItemModel {
  const SleepHistoryItemModel({
    required this.sessionId,
    required this.trackId,
    required this.activityDay,
    required this.startAtMs,
    required this.endedAtMs,
    required this.totalSec,
    required this.seconds,
    required this.interrupted,
    required this.endReason,
    required this.confirmedAtMs,
  });

  final String sessionId;
  final String trackId;
  final String activityDay;
  final int startAtMs;
  final int endedAtMs;
  final int totalSec;
  final int seconds;
  final bool interrupted;
  final String endReason;
  final int confirmedAtMs;

  String get displayEndReason {
    switch (endReason) {
      case 'timer_ended':
        return '定时结束';
      case 'interrupted':
        return '中断结束';
      default:
        return '手动停止';
    }
  }

  factory SleepHistoryItemModel.fromJson(Map<String, dynamic> json) {
    return SleepHistoryItemModel(
      sessionId: (json['sessionId'] as String?) ?? (json['recordId'] as String?) ?? '',
      trackId: (json['trackId'] as String?) ?? 'rain_purr_v1',
      activityDay: (json['activityDay'] as String?) ?? '',
      startAtMs: (json['startAtMs'] as num?)?.toInt() ?? 0,
      endedAtMs: (json['endedAtMs'] as num?)?.toInt() ?? 0,
      totalSec: (json['totalSec'] as num?)?.toInt() ?? 1800,
      seconds: (json['seconds'] as num?)?.toInt() ?? 0,
      interrupted: json['interrupted'] == true,
      endReason: (json['endReason'] as String?) ?? 'manual_stop',
      confirmedAtMs: (json['confirmedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'sessionId': sessionId,
        'trackId': trackId,
        'activityDay': activityDay,
        'startAtMs': startAtMs,
        'endedAtMs': endedAtMs,
        'totalSec': totalSec,
        'seconds': seconds,
        'interrupted': interrupted,
        'endReason': endReason,
        'confirmedAtMs': confirmedAtMs,
      };
}

/// Cursor-paginated response DTO for `GET /api/v1/records/history`.
class RecordHistoryPageModel {
  const RecordHistoryPageModel({
    required this.category,
    required this.items,
    required this.hasMore,
    this.nextCursor,
  });

  final RecordHistoryCategory category;
  final List<Map<String, dynamic>> items;
  final String? nextCursor;
  final bool hasMore;

  factory RecordHistoryPageModel.fromJson(Map<String, dynamic> json) {
    final rawCat = (json['category'] as String?) ?? 'workouts';
    final category = RecordHistoryCategory.values.firstWhere(
      (c) => c.wireValue == rawCat,
      orElse: () => RecordHistoryCategory.workouts,
    );
    final rawItems = json['items'];
    final items = <Map<String, dynamic>>[];
    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is Map) {
          items.add(Map<String, dynamic>.from(raw));
        }
      }
    }
    return RecordHistoryPageModel(
      category: category,
      items: items,
      nextCursor: json['nextCursor'] as String?,
      hasMore: json['hasMore'] == true,
    );
  }
}

/// Pending workout record waiting for server confirmation (strictly separate
/// from confirmed history, weekly stats, and trophy unlocks).
class PendingWorkoutSyncItem {
  const PendingWorkoutSyncItem({
    required this.requestId,
    required this.workoutId,
    required this.type,
    required this.startAtMs,
    required this.endedAtMs,
    required this.totalSec,
    required this.seconds,
    required this.endReason,
    required this.consentVersion,
    required this.sourceEntry,
    required this.enqueuedAtMs,
    this.attemptCount = 0,
    this.lastErrorCode,
    this.lastErrorMessage,
    this.blockedPermanent = false,
    this.cancelRequestId,
  });

  final String requestId;
  final String workoutId;
  final String type;
  final int startAtMs;
  final int endedAtMs;
  final int totalSec;
  final int seconds;
  final String endReason;
  final int consentVersion;
  final String sourceEntry;
  final int enqueuedAtMs;
  final int attemptCount;
  final String? lastErrorCode;
  final String? lastErrorMessage;
  final bool blockedPermanent;

  // Once set, this operation may only verify deletion, including after restart.
  final String? cancelRequestId;
  bool get cancelRequested => cancelRequestId != null;

  String get activityDay =>
      BeijingDateTime.fromUtc(DateTime.fromMillisecondsSinceEpoch(startAtMs, isUtc: true))
          .dayKey;

  String get displayTitle => workoutTypeDisplayName(type);

  PendingWorkoutSyncItem copyWith({
    int? attemptCount,
    String? lastErrorCode,
    String? lastErrorMessage,
    bool clearError = false,
    bool? blockedPermanent,
    String? cancelRequestId,
  }) {
    return PendingWorkoutSyncItem(
      requestId: requestId,
      workoutId: workoutId,
      type: type,
      startAtMs: startAtMs,
      endedAtMs: endedAtMs,
      totalSec: totalSec,
      seconds: seconds,
      endReason: endReason,
      consentVersion: consentVersion,
      sourceEntry: sourceEntry,
      enqueuedAtMs: enqueuedAtMs,
      attemptCount: attemptCount ?? this.attemptCount,
      lastErrorCode: clearError ? null : (lastErrorCode ?? this.lastErrorCode),
      lastErrorMessage:
          clearError ? null : (lastErrorMessage ?? this.lastErrorMessage),
      blockedPermanent: blockedPermanent ?? this.blockedPermanent,
      cancelRequestId: cancelRequestId ?? this.cancelRequestId,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'requestId': requestId,
        'workoutId': workoutId,
        'type': type,
        'startAtMs': startAtMs,
        'endedAtMs': endedAtMs,
        'totalSec': totalSec,
        'seconds': seconds,
        'endReason': endReason,
        'consentVersion': consentVersion,
        'sourceEntry': sourceEntry,
        'enqueuedAtMs': enqueuedAtMs,
        'attemptCount': attemptCount,
        'lastErrorCode': lastErrorCode,
        'lastErrorMessage': lastErrorMessage,
        'blockedPermanent': blockedPermanent,
        if (cancelRequested) 'cancelRequestId': cancelRequestId,
      };

  static PendingWorkoutSyncItem? tryFromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final requestId = raw['requestId'];
    final cancelId = raw['cancelRequestId'];
    if (raw.containsKey('cancelRequestId') &&
        (cancelId is! String || cancelId.trim().isEmpty || cancelId == requestId)) {
      return null;
    }
    final workoutId = raw['workoutId'];
    final type = raw['type'];
    final startAtMs = raw['startAtMs'];
    final endedAtMs = raw['endedAtMs'];
    final totalSec = raw['totalSec'];
    final seconds = raw['seconds'];
    final endReason = raw['endReason'];
    final consentVersion = raw['consentVersion'];
    final sourceEntry = raw['sourceEntry'];
    final enqueuedAtMs = raw['enqueuedAtMs'];
    if (requestId is! String ||
        workoutId is! String ||
        type is! String ||
        startAtMs is! num ||
        endedAtMs is! num ||
        totalSec is! num ||
        seconds is! num ||
        endReason is! String ||
        consentVersion is! num ||
        sourceEntry is! String ||
        enqueuedAtMs is! num) {
      return null;
    }
    return PendingWorkoutSyncItem(
      requestId: requestId,
      workoutId: workoutId,
      type: type,
      startAtMs: startAtMs.toInt(),
      endedAtMs: endedAtMs.toInt(),
      totalSec: totalSec.toInt(),
      seconds: seconds.toInt(),
      endReason: endReason,
      consentVersion: consentVersion.toInt(),
      sourceEntry: sourceEntry,
      enqueuedAtMs: enqueuedAtMs.toInt(),
      attemptCount: (raw['attemptCount'] as num?)?.toInt() ?? 0,
      lastErrorCode: raw['lastErrorCode'] as String?,
      lastErrorMessage: raw['lastErrorMessage'] as String?,
      blockedPermanent: raw['blockedPermanent'] == true,
      cancelRequestId: cancelId as String?,
    );
  }
}

/// Pending sleep audio session waiting for server confirmation (no A03 exception).
class PendingSleepSyncItem {
  const PendingSleepSyncItem({
    required this.requestId,
    required this.sessionId,
    required this.trackId,
    required this.startAtMs,
    required this.endedAtMs,
    required this.totalSec,
    required this.seconds,
    required this.interrupted,
    required this.endReason,
    required this.consentVersion,
    required this.enqueuedAtMs,
    this.attemptCount = 0,
    this.lastErrorCode,
    this.lastErrorMessage,
    this.blockedPermanent = false,
    this.cancelRequestId,
  });

  final String requestId;
  final String sessionId;
  final String trackId;
  final int startAtMs;
  final int endedAtMs;
  final int totalSec;
  final int seconds;
  final bool interrupted;
  final String endReason;
  final int consentVersion;
  final int enqueuedAtMs;
  final int attemptCount;
  final String? lastErrorCode;
  final String? lastErrorMessage;
  final bool blockedPermanent;

  // Once set, this operation may only verify deletion, including after restart.
  final String? cancelRequestId;
  bool get cancelRequested => cancelRequestId != null;

  String get activityDay =>
      BeijingDateTime.fromUtc(DateTime.fromMillisecondsSinceEpoch(startAtMs, isUtc: true))
          .dayKey;

  PendingSleepSyncItem copyWith({
    int? attemptCount,
    String? lastErrorCode,
    String? lastErrorMessage,
    bool clearError = false,
    bool? blockedPermanent,
    String? cancelRequestId,
  }) {
    return PendingSleepSyncItem(
      requestId: requestId,
      sessionId: sessionId,
      trackId: trackId,
      startAtMs: startAtMs,
      endedAtMs: endedAtMs,
      totalSec: totalSec,
      seconds: seconds,
      interrupted: interrupted,
      endReason: endReason,
      consentVersion: consentVersion,
      enqueuedAtMs: enqueuedAtMs,
      attemptCount: attemptCount ?? this.attemptCount,
      lastErrorCode: clearError ? null : (lastErrorCode ?? this.lastErrorCode),
      lastErrorMessage:
          clearError ? null : (lastErrorMessage ?? this.lastErrorMessage),
      blockedPermanent: blockedPermanent ?? this.blockedPermanent,
      cancelRequestId: cancelRequestId ?? this.cancelRequestId,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'requestId': requestId,
        'sessionId': sessionId,
        'trackId': trackId,
        'startAtMs': startAtMs,
        'endedAtMs': endedAtMs,
        'totalSec': totalSec,
        'seconds': seconds,
        'interrupted': interrupted,
        'endReason': endReason,
        'consentVersion': consentVersion,
        'enqueuedAtMs': enqueuedAtMs,
        'attemptCount': attemptCount,
        'lastErrorCode': lastErrorCode,
        'lastErrorMessage': lastErrorMessage,
        'blockedPermanent': blockedPermanent,
        if (cancelRequested) 'cancelRequestId': cancelRequestId,
      };

  static PendingSleepSyncItem? tryFromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final requestId = raw['requestId'];
    final cancelId = raw['cancelRequestId'];
    if (raw.containsKey('cancelRequestId') &&
        (cancelId is! String || cancelId.trim().isEmpty || cancelId == requestId)) {
      return null;
    }
    final sessionId = raw['sessionId'];
    final trackId = raw['trackId'];
    final startAtMs = raw['startAtMs'];
    final endedAtMs = raw['endedAtMs'];
    final totalSec = raw['totalSec'];
    final seconds = raw['seconds'];
    final interrupted = raw['interrupted'];
    final endReason = raw['endReason'];
    final consentVersion = raw['consentVersion'];
    final enqueuedAtMs = raw['enqueuedAtMs'];
    if (requestId is! String ||
        sessionId is! String ||
        trackId is! String ||
        startAtMs is! num ||
        endedAtMs is! num ||
        totalSec is! num ||
        seconds is! num ||
        interrupted is! bool ||
        endReason is! String ||
        consentVersion is! num ||
        enqueuedAtMs is! num) {
      return null;
    }
    return PendingSleepSyncItem(
      requestId: requestId,
      sessionId: sessionId,
      trackId: trackId,
      startAtMs: startAtMs.toInt(),
      endedAtMs: endedAtMs.toInt(),
      totalSec: totalSec.toInt(),
      seconds: seconds.toInt(),
      interrupted: interrupted,
      endReason: endReason,
      consentVersion: consentVersion.toInt(),
      enqueuedAtMs: enqueuedAtMs.toInt(),
      attemptCount: (raw['attemptCount'] as num?)?.toInt() ?? 0,
      lastErrorCode: raw['lastErrorCode'] as String?,
      lastErrorMessage: raw['lastErrorMessage'] as String?,
      blockedPermanent: raw['blockedPermanent'] == true,
      cancelRequestId: cancelId as String?,
    );
  }
}

/// D5: Zero-contract-change total workout count derived from `records/history?limit=50`.
class WorkoutCountSummary {
  const WorkoutCountSummary({
    required this.count,
    required this.hasMore,
  });

  final int count;
  final bool hasMore;

  String get displayNumber => hasMore ? '$count+' : '$count';

  Map<String, Object?> toJson() => <String, Object?>{
        'count': count,
        'hasMore': hasMore,
      };

  static WorkoutCountSummary? tryFromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final count = raw['count'];
    final hasMore = raw['hasMore'];
    if (count is! num || hasMore is! bool) {
      return null;
    }
    return WorkoutCountSummary(count: count.toInt(), hasMore: hasMore);
  }
}

enum RecordSyncStatus {
  confirmed,
  pending,
  failed,
  rejected,
  notSaved,
}

class SyncActionOutcome {
  const SyncActionOutcome.success({
    this.message,
    this.status = RecordSyncStatus.confirmed,
    this.newlyGrantedTrophy = false,
    this.wardrobe,
  })  : ok = true,
        errorCode = null,
        a03LimitExceeded = false;

  const SyncActionOutcome.pending({
    required this.message,
    this.errorCode,
  })  : ok = false,
        status = RecordSyncStatus.pending,
        newlyGrantedTrophy = false,
        wardrobe = null,
        a03LimitExceeded = false;

  const SyncActionOutcome.failure(
    this.message, {
    this.errorCode,
    this.status = RecordSyncStatus.failed,
    this.a03LimitExceeded = false,
  })  : ok = false,
        newlyGrantedTrophy = false,
        wardrobe = null;

  final bool ok;
  final String? message;
  final String? errorCode;
  final RecordSyncStatus status;
  final bool newlyGrantedTrophy;
  final bool a03LimitExceeded;
  final WardrobeSummaryModel? wardrobe;
}

String workoutTypeDisplayName(String typeId) {
  switch (typeId) {
    case 'walk':
      return '轻松走';
    case 'stretch':
      return '睡前拉伸';
    case 'run':
      return '户外慢跑';
    case 'rope':
      return '跳绳';
    case 'strength':
      return '力量训练';
    case 'kettlebell':
      return '壶铃训练';
    default:
      return '运动记录';
  }
}

String outfitDisplayName(String outfitId) {
  switch (outfitId) {
    case 'moon_collar':
      return '发光弯月项圈';
    case 'amber_headband':
      return '活力橙运动发带';
    case 'moon_pillow':
      return '发光弯月抱枕';
    case 'cloud_cap':
      return '云朵睡帽';
    case 'aurora_phones':
      return '猫耳耳机';
    case 'star_trophy':
      return '冠军星光奖杯';
    default:
      return outfitId;
  }
}
