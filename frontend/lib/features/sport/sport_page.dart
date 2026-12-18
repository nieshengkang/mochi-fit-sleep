import 'package:material_ui/material_ui.dart';

import '../../core/theme/mochi_theme.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../workout/workout_models.dart';

/// 03 Sport screen: Beijing week calendar, weekly card, 2x3 quick workouts (B10),
/// and weekly duration bar chart (PRD §03).
class SportPage extends StatelessWidget {
  const SportPage({
    super.key,
    required this.clock,
    required this.onStartWorkout,
  });

  final AppClock clock;
  final ValueChanged<WorkoutType> onStartWorkout;

  Future<void> _showDayDetailsSheet(
    BuildContext context, {
    required String dayKey,
    required bool isToday,
  }) {
    final weekday = BeijingDateTime.weekdayLabelFromDayKey(dayKey);
    final dateLabel = BeijingDateTime.dateLabelFromDayKey(dayKey);
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) {
        final tokens = MochiThemeTokens.of(sheetContext);
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$dateLabel · 周$weekday',
                        style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: tokens.textPrimary,
                            ),
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭明细',
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Center(
                  child: MochiAssetImage(
                    'assets/images/ip_state_empty.webp',
                    width: 88,
                    height: 88,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isToday ? '今天还没有保存运动记录' : '这天没有运动记录',
                  textAlign: TextAlign.center,
                  style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                        color: tokens.textSecondary,
                      ),
                ),
                if (isToday) ...[
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      onStartWorkout(WorkoutType.walk);
                    },
                    child: const Text('轻松走 10 分钟'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final bjt = BeijingDateTime.fromUtc(clock.nowUtc());
    final todayKey = bjt.dayKey;
    final weekKeys = BeijingDateTime.weekDayKeys(todayKey);

    return Scaffold(
      backgroundColor: tokens.pageBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '运动打卡',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: tokens.textPrimary,
                    ),
              ),
              const SizedBox(height: 12),
              _WeekDotsStrip(
                weekKeys: weekKeys,
                todayKey: todayKey,
                onTapDay: (dayKey, isToday) => _showDayDetailsSheet(
                  context,
                  dayKey: dayKey,
                  isToday: isToday,
                ),
              ),
              const SizedBox(height: 14),
              _WeeklyGoalCard(onStartWalk: () => onStartWorkout(WorkoutType.walk)),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    '快捷运动',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                        ),
                  ),
                  Text(
                    '选开阔场地，感到不适就停下',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _QuickWorkoutsGrid(onStartWorkout: onStartWorkout),
              const SizedBox(height: 16),
              _WeeklyDurationCard(
                weekKeys: weekKeys,
                todayKey: todayKey,
                onTapDay: (dayKey, isToday) => _showDayDetailsSheet(
                  context,
                  dayKey: dayKey,
                  isToday: isToday,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeekDotsStrip extends StatelessWidget {
  const _WeekDotsStrip({
    required this.weekKeys,
    required this.todayKey,
    required this.onTapDay,
  });

  final List<String> weekKeys;
  final String todayKey;
  final void Function(String dayKey, bool isToday) onTapDay;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return Row(
      children: [
        for (final key in weekKeys)
          Expanded(
            child: _WeekDotCell(
              dayKey: key,
              isToday: key == todayKey,
              isFuture: key.compareTo(todayKey) > 0,
              tokens: tokens,
              onTap: () => onTapDay(key, key == todayKey),
            ),
          ),
      ],
    );
  }
}

class _WeekDotCell extends StatelessWidget {
  const _WeekDotCell({
    required this.dayKey,
    required this.isToday,
    required this.isFuture,
    required this.tokens,
    required this.onTap,
  });

  final String dayKey;
  final bool isToday;
  final bool isFuture;
  final MochiThemeTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final weekday = BeijingDateTime.weekdayLabelFromDayKey(dayKey);
    final dayNum = BeijingDateTime.dayNumberFromDayKey(dayKey);
    final statusDesc = isFuture ? '未到' : '0 次运动';
    return Semantics(
      button: !isFuture,
      enabled: !isFuture,
      label: '${BeijingDateTime.dateLabelFromDayKey(dayKey)}，周$weekday，$statusDesc',
      child: InkWell(
        onTap: isFuture ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                weekday,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: isToday ? tokens.amber : tokens.textSecondary,
                      fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                    ),
              ),
              const SizedBox(height: 6),
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isToday ? tokens.amberSoft : Colors.transparent,
                  border: Border.all(
                    color: isToday
                        ? tokens.amber
                        : isFuture
                            ? tokens.dividerColor
                            : tokens.cardBorder,
                  ),
                ),
                child: Text(
                  '$dayNum',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: isFuture
                            ? tokens.textTertiary
                            : isToday
                                ? tokens.amber
                                : tokens.textPrimary,
                        fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeeklyGoalCard extends StatelessWidget {
  const _WeeklyGoalCard({required this.onStartWalk});

  final VoidCallback onStartWalk;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return Container(
      decoration: BoxDecoration(
        color: tokens.cardBackground,
        borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
        border: Border.all(color: tokens.cardBorder),
      ),
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 290;
          final left = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '本周打卡',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: tokens.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '0',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: tokens.textPrimary,
                        ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '天',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: tokens.textSecondary,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '每次满 5 分钟就能打卡',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: tokens.textSecondary,
                    ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: onStartWalk,
                child: const Text('轻松走 10 分钟 →'),
              ),
            ],
          );

          const mascot = MochiAssetImage(
            'assets/images/ip_sport_warmup.webp',
            width: 88,
            height: 88,
            semanticLabel: '煤球戴上发带准备运动',
          );

          if (narrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                left,
                const SizedBox(height: 10),
                const Center(child: mascot),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: left),
              const SizedBox(width: 12),
              mascot,
            ],
          );
        },
      ),
    );
  }
}

class _QuickWorkoutsGrid extends StatelessWidget {
  const _QuickWorkoutsGrid({required this.onStartWorkout});

  final ValueChanged<WorkoutType> onStartWorkout;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (int row = 0; row < kQuickWorkouts.length; row += 2) ...[
          Row(
            children: [
              Expanded(
                child: _QuickWorkoutCard(
                  spec: kQuickWorkouts[row],
                  onTap: () => onStartWorkout(kQuickWorkouts[row].type),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickWorkoutCard(
                  spec: kQuickWorkouts[row + 1],
                  onTap: () => onStartWorkout(kQuickWorkouts[row + 1].type),
                ),
              ),
            ],
          ),
          if (row + 2 < kQuickWorkouts.length) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _QuickWorkoutCard extends StatelessWidget {
  const _QuickWorkoutCard({
    required this.spec,
    required this.onTap,
  });

  final WorkoutSpec spec;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return Semantics(
      button: true,
      label: '${spec.name}，${spec.plannedMinutes} 分钟',
      child: Material(
        color: tokens.cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusMd),
          side: BorderSide(color: tokens.cardBorder),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusMd),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Row(
              children: [
                MochiAssetImage(
                  spec.cardAssetPath,
                  width: 44,
                  height: 44,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        spec.name,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: tokens.textPrimary,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${spec.plannedMinutes} 分钟',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: tokens.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: tokens.textTertiary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeeklyDurationCard extends StatelessWidget {
  const _WeeklyDurationCard({
    required this.weekKeys,
    required this.todayKey,
    required this.onTapDay,
  });

  final List<String> weekKeys;
  final String todayKey;
  final void Function(String dayKey, bool isToday) onTapDay;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return Container(
      decoration: BoxDecoration(
        color: tokens.cardBackground,
        borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
        border: Border.all(color: tokens.cardBorder),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '本周运动时长',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: tokens.textPrimary,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '本周还没有运动记录',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: tokens.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
              Text(
                '0 分钟',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: tokens.textPrimary,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (int i = 0; i < weekKeys.length; i++)
                Expanded(
                  child: _WeeklyBarColumn(
                    dayKey: weekKeys[i],
                    isToday: weekKeys[i] == todayKey,
                    isFuture: weekKeys[i].compareTo(todayKey) > 0,
                    barColor: i.isOdd ? tokens.mint : tokens.amber,
                    tokens: tokens,
                    onTap: () => onTapDay(weekKeys[i], weekKeys[i] == todayKey),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeeklyBarColumn extends StatelessWidget {
  const _WeeklyBarColumn({
    required this.dayKey,
    required this.isToday,
    required this.isFuture,
    required this.barColor,
    required this.tokens,
    required this.onTap,
  });

  final String dayKey;
  final bool isToday;
  final bool isFuture;
  final Color barColor;
  final MochiThemeTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final weekday = BeijingDateTime.weekdayLabelFromDayKey(dayKey);
    return InkWell(
      onTap: isFuture ? null : onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isFuture ? '' : '0',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: tokens.textTertiary,
                  ),
            ),
            const SizedBox(height: 4),
            Container(
              height: 48,
              alignment: Alignment.bottomCenter,
              child: Container(
                width: 14,
                height: isFuture ? 0 : 3,
                decoration: BoxDecoration(
                  color: barColor.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isToday ? '今' : weekday,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: isToday ? tokens.amber : tokens.textSecondary,
                    fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
