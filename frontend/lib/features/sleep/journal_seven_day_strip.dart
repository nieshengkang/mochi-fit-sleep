import 'package:material_ui/material_ui.dart';

import '../../core/journal/journal_models.dart';
import '../../core/theme/mochi_theme.dart';

/// Shared 7-day wake-mood ladder strip (`[today - 6d .. today]`, APP-14 D4):
/// - Gold = good (`睡得不错`), top rung
/// - Blue = fine (`一般`), middle rung
/// - Purple = poor (`没休息好`), bottom rung
/// - Missing days are rendered as DISCONNECTED gaps (never interpolated or filled).
class JournalSevenDayStrip extends StatelessWidget {
  const JournalSevenDayStrip({
    super.key,
    required this.points,
    required this.useNight,
    this.selectedDayKey,
    this.pendingDays = const <String>{},
    this.onSelectDay,
  });

  final List<JournalSevenDayPoint> points;
  final bool useNight;
  final String? selectedDayKey;
  final Set<String> pendingDays;
  final ValueChanged<String>? onSelectDay;

  static Color colorForMood(JournalMood mood, {required bool useNight}) {
    switch (mood) {
      case JournalMood.good:
        return useNight ? const Color(0xFFFFCF73) : const Color(0xFFE69600);
      case JournalMood.fine:
        return useNight ? const Color(0xFF6FA8FF) : const Color(0xFF3B82F6);
      case JournalMood.poor:
        return useNight ? const Color(0xFFB497FF) : const Color(0xFF7C3AED);
    }
  }

  static double rungYFraction(JournalMood mood) {
    switch (mood) {
      case JournalMood.good:
        return 0.18;
      case JournalMood.fine:
        return 0.50;
      case JournalMood.poor:
        return 0.82;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final pendingLabels = [
      for (final point in points)
        if (pendingDays.contains(point.dayKey))
          point.isToday ? '今天' : '周${point.weekdayLabel}',
    ];
    final labelInk = useNight ? const Color(0xFFC3CCE3) : tokens.textSecondary;
    final todayInk = useNight ? const Color(0xFFFFCE7B) : tokens.amberText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 54,
          child: CustomPaint(
            painter: _MoodLadderPainter(
              points: points,
              useNight: useNight,
              selectedDayKey: selectedDayKey,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final point in points)
              Expanded(
                child: Semantics(
                  button: onSelectDay != null,
                  selected: selectedDayKey == point.dayKey,
                  label: point.mood != null
                      ? '${point.isToday ? '今天' : '周${point.weekdayLabel}'}，${point.mood!.label}'
                      : '${point.isToday ? '今天' : '周${point.weekdayLabel}'}，无记录',
                  child: InkWell(
                    onTap: onSelectDay != null ? () => onSelectDay!(point.dayKey) : null,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: selectedDayKey == point.dayKey
                            ? (useNight
                                ? const Color(0x33FFCE7B)
                                : tokens.amberSoft)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        point.shortLabel,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: (point.isToday || selectedDayKey == point.dayKey)
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: (point.isToday || selectedDayKey == point.dayKey)
                              ? todayInk
                              : labelInk,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (pendingLabels.isNotEmpty)
          Text(
            '${pendingLabels.join('、')}晨记待同步',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: todayInk),
          ),
      ],
    );
  }
}

class _MoodLadderPainter extends CustomPainter {
  const _MoodLadderPainter({
    required this.points,
    required this.useNight,
    required this.selectedDayKey,
  });

  final List<JournalSevenDayPoint> points;
  final bool useNight;
  final String? selectedDayKey;

  @override
  void paint(Canvas canvas, Size size) {
    final guidePaint = Paint()
      ..color = useNight ? const Color(0x22B5C1DB) : const Color(0x22151829)
      ..strokeWidth = 1.0;

    for (final frac in const <double>[0.18, 0.50, 0.82]) {
      final y = size.height * frac;
      canvas.drawLine(Offset(6, y), Offset(size.width - 6, y), guidePaint);
    }

    if (points.isEmpty) {
      return;
    }

    final count = points.length;
    Offset centerFor(int index, JournalMood mood) {
      final x = size.width * (index + 0.5) / count;
      final y = size.height * JournalSevenDayStrip.rungYFraction(mood);
      return Offset(x, y);
    }

    // Draw line segments ONLY between strictly ADJACENT recorded days.
    // Missing days stay disconnected gaps (never interpolated/filled).
    for (int i = 0; i < count - 1; i++) {
      final a = points[i].mood;
      final b = points[i + 1].mood;
      if (a == null || b == null) {
        continue;
      }
      final pa = centerFor(i, a);
      final pb = centerFor(i + 1, b);
      final segmentPaint = Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            JournalSevenDayStrip.colorForMood(a, useNight: useNight)
                .withValues(alpha: 0.72),
            JournalSevenDayStrip.colorForMood(b, useNight: useNight)
                .withValues(alpha: 0.72),
          ],
        ).createShader(Rect.fromPoints(pa, pb))
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(pa, pb, segmentPaint);
    }

    // Draw dots for recorded days and subtle hollow ticks for missing days.
    for (int i = 0; i < count; i++) {
      final point = points[i];
      final x = size.width * (i + 0.5) / count;
      final isSelected = selectedDayKey == point.dayKey;
      final mood = point.mood;
      if (mood == null) {
        canvas.drawCircle(
          Offset(x, size.height * 0.50),
          2.2,
          Paint()
            ..color = useNight ? const Color(0x448E9EC2) : const Color(0x4464748B)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
        continue;
      }
      final pos = centerFor(i, mood);
      final color = JournalSevenDayStrip.colorForMood(mood, useNight: useNight);
      if (isSelected || point.isToday) {
        canvas.drawCircle(
          pos,
          isSelected ? 8.5 : 7.0,
          Paint()..color = color.withValues(alpha: 0.25),
        );
      }
      canvas.drawCircle(pos, isSelected ? 5.2 : 4.4, Paint()..color = color);
      canvas.drawCircle(
        pos,
        isSelected ? 2.2 : 1.7,
        Paint()..color = useNight ? const Color(0xFF0D1324) : Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MoodLadderPainter oldDelegate) =>
      oldDelegate.useNight != useNight ||
      oldDelegate.selectedDayKey != selectedDayKey ||
      oldDelegate.points != points;
}
