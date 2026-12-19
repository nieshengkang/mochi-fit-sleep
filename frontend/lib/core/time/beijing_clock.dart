/// Beijing time (UTC+8, Asia/Shanghai) clock abstractions and date helpers.
abstract class AppClock {
  DateTime nowUtc();
  Duration monotonicElapsed();
}

/// Production clock backed by UTC wall time and a monotonic stopwatch.
class SystemAppClock implements AppClock {
  SystemAppClock() : _stopwatch = Stopwatch()..start();

  final Stopwatch _stopwatch;

  @override
  DateTime nowUtc() => DateTime.now().toUtc();

  @override
  Duration monotonicElapsed() => _stopwatch.elapsed;
}

/// Calendar and wall-clock representation normalized to Asia/Shanghai (UTC+8).
class BeijingDateTime {
  const BeijingDateTime._(this._wallUtc);

  factory BeijingDateTime.fromUtc(DateTime utc) {
    final normalized = utc.isUtc ? utc : utc.toUtc();
    return BeijingDateTime._(normalized.add(beijingOffset));
  }

  factory BeijingDateTime.fromDate(int year, int month, int day,
      [int hour = 0, int minute = 0, int second = 0]) {
    return BeijingDateTime._(
      DateTime.utc(year, month, day, hour, minute, second),
    );
  }

  static const Duration beijingOffset = Duration(hours: 8);
  static const List<int> _slotBoundaries = <int>[0, 4, 6, 12, 14, 18];
  static const List<String> _weekdayLabels = <String>[
    '一',
    '二',
    '三',
    '四',
    '五',
    '六',
    '日',
  ];

  final DateTime _wallUtc;

  int get year => _wallUtc.year;
  int get month => _wallUtc.month;
  int get day => _wallUtc.day;
  int get hour => _wallUtc.hour;
  int get minute => _wallUtc.minute;
  int get second => _wallUtc.second;

  /// ISO weekday: 1 = Monday .. 7 = Sunday.
  int get weekday => _wallUtc.weekday;

  /// YYYY-MM-DD in Asia/Shanghai.
  String get dayKey =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  String get dateLabel => '$month月$day日';

  String get weekdayLabel => _weekdayLabels[weekday - 1];

  bool get isNightThemeHour => hour < 6 || hour >= 18;

  bool get isEveningSlot => hour < 4 || hour >= 18;

  bool get isMorningPromptSlot => hour >= 4 && hour < 12;

  DateTime toUtc() => _wallUtc.subtract(beijingOffset);

  static DateTime parseDayKey(String dayKey) {
    final parts = dayKey.split('-');
    if (parts.length != 3) {
      throw FormatException('Invalid dayKey: $dayKey');
    }
    return DateTime.utc(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  static String formatDayKey(DateTime wallDate) {
    return '${wallDate.year.toString().padLeft(4, '0')}-'
        '${wallDate.month.toString().padLeft(2, '0')}-'
        '${wallDate.day.toString().padLeft(2, '0')}';
  }

  static String dateLabelFromDayKey(String dayKey) {
    final date = parseDayKey(dayKey);
    return '${date.month}月${date.day}日';
  }

  static String weekdayLabelFromDayKey(String dayKey) {
    final date = parseDayKey(dayKey);
    return _weekdayLabels[date.weekday - 1];
  }

  static int dayNumberFromDayKey(String dayKey) => parseDayKey(dayKey).day;

  static String shiftDayKey(String dayKey, int deltaDays) {
    final date = parseDayKey(dayKey);
    final shifted = DateTime.utc(date.year, date.month, date.day + deltaDays);
    return formatDayKey(shifted);
  }

  /// Returns Monday YYYY-MM-DD of the natural week (Mon..Sun) for [dayKey].
  static String mondayOfWeek(String dayKey) {
    final date = parseDayKey(dayKey);
    return shiftDayKey(dayKey, -(date.weekday - DateTime.monday));
  }

  /// Returns the 7 dayKeys (Mon..Sun) of the natural week containing [todayDayKey].
  static List<String> weekDayKeys(String todayDayKey) {
    final monday = mondayOfWeek(todayDayKey);
    return List<String>.generate(
      7,
      (index) => shiftDayKey(monday, index),
      growable: false,
    );
  }

  /// Duration until the next Beijing theme/greeting boundary + 100ms cushion.
  static Duration durationUntilNextBoundary(DateTime nowUtc) {
    final bjt = BeijingDateTime.fromUtc(nowUtc);
    int? nextHour;
    for (final boundary in _slotBoundaries) {
      if (boundary > bjt.hour) {
        nextHour = boundary;
        break;
      }
    }
    final nextWallUtc = nextHour != null
        ? DateTime.utc(bjt.year, bjt.month, bjt.day, nextHour)
        : DateTime.utc(bjt.year, bjt.month, bjt.day + 1, 0);
    final nextUtc = nextWallUtc.subtract(beijingOffset);
    final normalizedNow = nowUtc.isUtc ? nowUtc : nowUtc.toUtc();
    final diff = nextUtc.difference(normalizedNow) + const Duration(milliseconds: 100);
    return diff.isNegative ? const Duration(milliseconds: 100) : diff;
  }

  static String formatMmSs(int totalSeconds) {
    final clamped = totalSeconds < 0 ? 0 : totalSeconds;
    final mins = clamped ~/ 60;
    final secs = clamped % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  static String formatDurationChinese(int totalSeconds) {
    final clamped = totalSeconds < 0 ? 0 : totalSeconds;
    final mins = clamped ~/ 60;
    final secs = clamped % 60;
    if (mins == 0) {
      return '$secs 秒';
    }
    if (secs == 0) {
      return '$mins 分钟';
    }
    return '$mins 分钟 $secs 秒';
  }
}
