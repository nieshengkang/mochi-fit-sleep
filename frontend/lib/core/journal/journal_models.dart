import '../sync/records_models.dart';
import '../time/beijing_clock.dart';

/// Allowed future skew tolerance aligned with APP-13 backend (5 minutes).
const int kJournalMaxFutureClockSkewMs = 300000;

/// Q04 non-blocking gentle reminder threshold (16 hours = 960 minutes).
const int kJournalLongBedDurationReminderMinutes = 16 * 60;

/// Morning journal mood enum matching OpenAPI (`good | fine | poor`).
enum JournalMood {
  good('good', '睡得不错'),
  fine('fine', '一般'),
  poor('poor', '没休息好');

  const JournalMood(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static JournalMood fromWire(String? raw) {
    switch (raw) {
      case 'good':
        return JournalMood.good;
      case 'poor':
        return JournalMood.poor;
      default:
        return JournalMood.fine;
    }
  }

  static JournalMood? tryFromWire(String? raw) {
    switch (raw) {
      case 'good':
        return JournalMood.good;
      case 'fine':
        return JournalMood.fine;
      case 'poor':
        return JournalMood.poor;
      default:
        return null;
    }
  }
}

/// Converts UTC epoch ms to Asia/Shanghai YYYY-MM-DD.
String journalBeijingDayFromMs(int epochMs) => BeijingDateTime.fromUtc(
      DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true),
    ).dayKey;

/// Returns `[today - 6d, ..., today]` ordered oldest → newest (7 entries).
List<String> journalRecentSevenDayKeys(String todayDayKey) =>
    List<String>.generate(
      7,
      (index) => BeijingDateTime.shiftDayKey(todayDayKey, index - 6),
      growable: false,
    );

/// Checks inclusive Beijing calendar range `[today - 6d, today]`.
bool isJournalDayWithinRecent7Days(String dayKey, String todayDayKey) {
  final earliest = BeijingDateTime.shiftDayKey(todayDayKey, -6);
  return dayKey.compareTo(earliest) >= 0 && dayKey.compareTo(todayDayKey) <= 0;
}

/// Computes `floor((wakeAtMs - bedAtMs) / 60000)` or `null` if either is missing/invalid.
int? journalBedDurationMinutes(int? bedAtMs, int? wakeAtMs) {
  if (bedAtMs == null || wakeAtMs == null) {
    return null;
  }
  return (wakeAtMs - bedAtMs) ~/ 60000;
}

/// Floored mean over non-null bed durations ONLY (missing times never treated as 0).
int? journalAverageBedDurationMinutes(Iterable<int?> durations) {
  var sum = 0;
  var count = 0;
  for (final d in durations) {
    if (d != null) {
      sum += d;
      count += 1;
    }
  }
  if (count == 0) {
    return null;
  }
  return sum ~/ count;
}

/// Q04: returns true when duration strictly exceeds 16 hours (non-blocking reminder).
bool isJournalBedDurationOver16Hours(int? bedAtMs, int? wakeAtMs) {
  final mins = journalBedDurationMinutes(bedAtMs, wakeAtMs);
  return mins != null && mins > kJournalLongBedDurationReminderMinutes;
}

/// Formats bed duration minutes cleanly in Chinese (e.g. `7 小时 30 分`).
String formatJournalBedDurationChinese(int minutes) {
  final clamped = minutes < 0 ? 0 : minutes;
  final h = clamped ~/ 60;
  final m = clamped % 60;
  if (h == 0) {
    return '$m 分钟';
  }
  if (m == 0) {
    return '$h 小时';
  }
  return '$h 小时 $m 分';
}

/// Formats UTC epoch ms as Beijing `HH:mm`.
String formatJournalBeijingHm(int epochMs) {
  final bjt = BeijingDateTime.fromUtc(
    DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true),
  );
  return '${bjt.hour.toString().padLeft(2, '0')}:${bjt.minute.toString().padLeft(2, '0')}';
}

/// Formats UTC epoch ms as Beijing `M月D日 HH:mm`.
String formatJournalBeijingDateHm(int epochMs) {
  final bjt = BeijingDateTime.fromUtc(
    DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true),
  );
  return '${bjt.dateLabel} ${bjt.hour.toString().padLeft(2, '0')}:${bjt.minute.toString().padLeft(2, '0')}';
}

/// Local unsaved draft isolated from server-confirmed snapshots.
/// `wakeDay` stays locked for the lifetime of editing even across midnight.
class JournalDraft {
  const JournalDraft({
    required this.wakeDay,
    required this.mood,
    this.bedAtMs,
    this.wakeAtMs,
    this.clearTimes = false,
    this.timesEdited = false,
    this.targetJournalId,
    this.baseVersion = 0,
    required this.updatedAtMs,
  });

  final String wakeDay;
  final JournalMood mood;
  final int? bedAtMs;
  final int? wakeAtMs;

  /// Sent as `clearTimes=true` ONLY when user explicitly clears existing times.
  final bool clearTimes;

  /// Tracks whether the user touched time fields during this draft.
  /// When false (and `clearTimes == false`), `bedAtMs`/`wakeAtMs` are omitted
  /// so the server preserves existing times when only mood changes.
  final bool timesEdited;
  final String? targetJournalId;
  final int baseVersion;
  final int updatedAtMs;

  bool get hasTimePair => bedAtMs != null && wakeAtMs != null;

  bool get hasPartialTime =>
      (bedAtMs == null) != (wakeAtMs == null);

  JournalDraft copyWith({
    JournalMood? mood,
    int? bedAtMs,
    int? wakeAtMs,
    bool nullOutTimes = false,
    bool? clearTimes,
    bool? timesEdited,
    String? targetJournalId,
    bool clearTargetJournalId = false,
    int? baseVersion,
    int? updatedAtMs,
  }) {
    return JournalDraft(
      wakeDay: wakeDay,
      mood: mood ?? this.mood,
      bedAtMs: nullOutTimes ? null : (bedAtMs ?? this.bedAtMs),
      wakeAtMs: nullOutTimes ? null : (wakeAtMs ?? this.wakeAtMs),
      clearTimes: clearTimes ?? this.clearTimes,
      timesEdited: timesEdited ?? this.timesEdited,
      targetJournalId:
          clearTargetJournalId ? null : (targetJournalId ?? this.targetJournalId),
      baseVersion: baseVersion ?? this.baseVersion,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'wakeDay': wakeDay,
        'mood': mood.wireValue,
        'bedAtMs': bedAtMs,
        'wakeAtMs': wakeAtMs,
        'clearTimes': clearTimes,
        'timesEdited': timesEdited,
        'targetJournalId': targetJournalId,
        'baseVersion': baseVersion,
        'updatedAtMs': updatedAtMs,
      };

  static JournalDraft? tryFromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final wakeDay = raw['wakeDay'];
    final moodRaw = raw['mood'];
    final updatedAtMs = raw['updatedAtMs'];
    if (wakeDay is! String ||
        wakeDay.isEmpty ||
        moodRaw is! String ||
        updatedAtMs is! num) {
      return null;
    }
    return JournalDraft(
      wakeDay: wakeDay,
      mood: JournalMood.fromWire(moodRaw),
      bedAtMs: (raw['bedAtMs'] as num?)?.toInt(),
      wakeAtMs: (raw['wakeAtMs'] as num?)?.toInt(),
      clearTimes: raw['clearTimes'] == true,
      timesEdited: raw['timesEdited'] == true,
      targetJournalId: raw['targetJournalId'] as String?,
      baseVersion: (raw['baseVersion'] as num?)?.toInt() ?? 0,
      updatedAtMs: updatedAtMs.toInt(),
    );
  }
}

enum JournalConflictKind {
  versionConflict,
  targetDayOccupied,
  recordDeleted,
}

/// Preserved server conflict context displayed cleanly without overwriting drafts.
class JournalConflictState {
  const JournalConflictState({
    this.deleting = false,
    required this.kind,
    required this.wakeDay,
    required this.message,
    this.targetWakeDay,
    this.currentServerRecord,
    this.targetServerRecord,
  });

  final JournalConflictKind kind;
  final bool deleting;
  final String wakeDay;
  final String message;
  final String? targetWakeDay;
  final JournalSummaryModel? currentServerRecord;
  final JournalSummaryModel? targetServerRecord;
}

class JournalActionOutcome {
  const JournalActionOutcome.success({
    this.message,
    this.savedRecord,
  })  : ok = true,
        errorCode = null,
        conflict = null,
        requiresLogin = false,
        requiresConsent = false;

  const JournalActionOutcome.failure(
    this.message, {
    this.errorCode,
    this.conflict,
    this.requiresLogin = false,
    this.requiresConsent = false,
  })  : ok = false,
        savedRecord = null;

  final bool ok;
  final String? message;
  final String? errorCode;
  final JournalSummaryModel? savedRecord;
  final JournalConflictState? conflict;
  final bool requiresLogin;
  final bool requiresConsent;
}

/// Single day slot in the `[today - 6d .. today]` 7-day journal strip.
class JournalSevenDayPoint {
  const JournalSevenDayPoint({
    required this.dayKey,
    required this.weekdayLabel,
    required this.isToday,
    this.record,
  });

  final String dayKey;
  final String weekdayLabel;
  final bool isToday;
  final JournalSummaryModel? record;

  String get shortLabel => isToday ? '今' : weekdayLabel;
  JournalMood? get mood =>
      record != null ? JournalMood.tryFromWire(record!.mood) : null;
  int? get bedDurationMin => record?.bedDurationMin;
}
