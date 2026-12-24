import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/sync/records_models.dart';
import '../../core/sync/records_sync_controller.dart';
import '../../core/theme/mochi_theme.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../../core/widgets/mochi_surfaces.dart';
import '../workout/workout_models.dart';

/// 03 Sport screen: Beijing week calendar, weekly card, 2x3 quick workouts (B10),
/// and weekly duration bar chart (PRD §03).
class SportPage extends StatelessWidget {
  const SportPage({
    super.key,
    required this.clock,
    this.authController,
    this.syncController,
    required this.onStartWorkout,
  });

  final AppClock clock;
  final AuthController? authController;
  final RecordsSyncController? syncController;
  final ValueChanged<WorkoutType> onStartWorkout;

  Future<void> _confirmDeleteWorkout(
    BuildContext context,
    BuildContext sheetContext,
    WeeklyWorkoutItemModel item,
    String dayKey,
  ) async {
    final sync = syncController;
    if (sync == null) return;
    final confirmed = await showDialog<bool>(
      context: sheetContext,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除这条运动记录？'),
        content: Text(
          '${BeijingDateTime.dateLabelFromDayKey(dayKey)} · ${workoutTypeDisplayName(item.type)}（${BeijingDateTime.formatDurationChinese(item.seconds)}）\n'
          '删除后将重新计算当日与本周统计，最后一条被删才会熄灭当天打卡；已获得的「冠军星光奖杯」不会被收回。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('保留记录'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final outcome = await sync.deleteConfirmedWorkout(item.workoutId);
    if (!sheetContext.mounted) return;
    if (outcome.ok && context.mounted) {
      Navigator.of(sheetContext).pop();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(outcome.message ?? '已删除运动记录')),
        );
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(outcome.message ?? '删除失败，统计未改变，请重试')),
        );
    }
  }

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
        final isLoggedIn = authController?.state.isLoggedIn ?? false;
        final bucket = isLoggedIn
            ? syncController?.weeklyWorkouts?.bucketForDay(dayKey)
            : null;
        final confirmedItems = List<WeeklyWorkoutItemModel>.from(
          bucket?.items ?? const <WeeklyWorkoutItemModel>[],
        )..sort((a, b) => b.startAtMs.compareTo(a.startAtMs));
        final pendingItems = (isLoggedIn && syncController != null)
            ? syncController!.pendingWorkoutsForDay(dayKey)
            : const <PendingWorkoutSyncItem>[];
        final isEmpty = confirmedItems.isEmpty && pendingItems.isEmpty;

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
                if (confirmedItems.isNotEmpty) ...[
                  Text(
                    '已确认 ${confirmedItems.length} 次 · 共 ${BeijingDateTime.formatMmSs(bucket?.totalSeconds ?? 0)}',
                    style: TextStyle(fontSize: 12.5, color: tokens.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  for (final item in confirmedItems) ...[
                    MochiCard(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${workoutTypeDisplayName(item.type)} · ${BeijingDateTime.formatMmSs(item.seconds)}',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${WorkoutEndReason.fromWire(item.endReason).displayLabel} · 已确认',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: tokens.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => _confirmDeleteWorkout(
                              context,
                              sheetContext,
                              item,
                              dayKey,
                            ),
                            child: const Text('删除'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
                if (pendingItems.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  for (final p in pendingItems) ...[
                    MochiCard(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Text(
                        '待同步 · ${p.displayTitle} · ${BeijingDateTime.formatMmSs(p.seconds)}（暂不计入打卡）',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: tokens.amberText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
                if (isEmpty) ...[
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
                    style: TextStyle(color: tokens.textSecondary, fontSize: 13.5),
                  ),
                ],
                if (isToday) ...[
                  const SizedBox(height: 16),
                  MochiGoldPillButton(
                    label: '轻松走 10 分钟',
                    expand: true,
                    height: 46,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      onStartWorkout(WorkoutType.walk);
                    },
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
    final listenables = <Listenable>[
      ?authController,
      ?syncController,
    ];
    if (listenables.isEmpty) {
      return _buildBody(context);
    }
    return AnimatedBuilder(
      animation: Listenable.merge(listenables),
      builder: (context, _) => _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final bjt = BeijingDateTime.fromUtc(clock.nowUtc());
    final todayKey = bjt.dayKey;
    final weekKeys = BeijingDateTime.weekDayKeys(todayKey);
    final isLoggedIn = authController?.state.isLoggedIn ?? false;
    final weekly = isLoggedIn ? syncController?.weeklyWorkouts : null;
    final hasPending = isLoggedIn && (syncController?.hasPendingWorkouts ?? false);
    final checkedDays = weekly?.checkedDays ?? 0;
    final totalMinutes = weekly?.totalMinutes ?? 0;
    final maxDaySeconds = (weekly?.days ?? const <WeeklyDayBucketModel>[])
        .fold<int>(0, (prev, d) => d.totalSeconds > prev ? d.totalSeconds : prev);

    return Scaffold(
      backgroundColor: tokens.pageBackground,
      body: MochiPageBackdrop(
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(17, 10, 17, 104),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                  child: Text(
                    '运动打卡',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _WeekDotsStrip(
                  weekKeys: weekKeys,
                  todayKey: todayKey,
                  weekly: weekly,
                  onTapDay: (dayKey, isToday) => _showDayDetailsSheet(
                    context,
                    dayKey: dayKey,
                    isToday: isToday,
                  ),
                ),
                const SizedBox(height: 14),
                _WeeklyGoalCard(
                  checkedDays: checkedDays,
                  hasPending: hasPending,
                  onStartWalk: () => onStartWorkout(WorkoutType.walk),
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      '快捷运动',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: tokens.textPrimary,
                      ),
                    ),
                    Text(
                      '选开阔场地，感到不适就停下',
                      style: TextStyle(
                        fontSize: 12,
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
                  weekly: weekly,
                  totalMinutes: totalMinutes,
                  maxDaySeconds: maxDaySeconds,
                  hasPending: hasPending,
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
      ),
    );
  }
}

class _WeekDotsStrip extends StatelessWidget {
  const _WeekDotsStrip({
    required this.weekKeys,
    required this.todayKey,
    this.weekly,
    required this.onTapDay,
  });

  final List<String> weekKeys;
  final String todayKey;
  final WeeklyWorkoutsModel? weekly;
  final void Function(String dayKey, bool isToday) onTapDay;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          for (final key in weekKeys)
            Expanded(
              child: _WeekDotCell(
                dayKey: key,
                isToday: key == todayKey,
                isFuture: key.compareTo(todayKey) > 0,
                confirmedCount: weekly?.bucketForDay(key)?.items.length ?? 0,
                tokens: tokens,
                onTap: () => onTapDay(key, key == todayKey),
              ),
            ),
        ],
      ),
    );
  }
}

class _WeekDotCell extends StatelessWidget {
  const _WeekDotCell({
    required this.dayKey,
    required this.isToday,
    required this.isFuture,
    required this.confirmedCount,
    required this.tokens,
    required this.onTap,
  });

  final String dayKey;
  final bool isToday;
  final bool isFuture;
  final int confirmedCount;
  final MochiThemeTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final weekday = BeijingDateTime.weekdayLabelFromDayKey(dayKey);
    final dayNum = BeijingDateTime.dayNumberFromDayKey(dayKey);
    final statusDesc = isFuture ? '未到' : '$confirmedCount 次运动';
    final isChecked = !isFuture && confirmedCount > 0;
    final todayFill = isDark ? const Color(0xFFFFCF76) : const Color(0xFFF99B0A);
    final checkedFill = isDark ? const Color(0x3632DDA6) : const Color(0xFFDBF7ED);
    final todayInk = isDark ? const Color(0xFF281B08) : Colors.white;
    final todayHalo = isDark ? const Color(0x95FFC669) : const Color(0xFFFFBB5A);
    final idleBorder = isDark ? const Color(0xFF7989AA) : const Color(0xFFCACDD5);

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
                style: TextStyle(
                  fontSize: 12,
                  color: isToday ? (isDark ? const Color(0xFFFFCF76) : tokens.amberText) : tokens.textSecondary,
                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: 28,
                height: 28,
                padding: isToday ? const EdgeInsets.all(2) : EdgeInsets.zero,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: isToday ? Border.all(color: todayHalo, width: 1.2) : null,
                ),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isToday
                        ? todayFill
                        : (isChecked ? checkedFill : Colors.transparent),
                    border: (isToday || isChecked)
                        ? null
                        : Border.all(
                            color: isFuture
                                ? idleBorder.withValues(alpha: 0.45)
                                : idleBorder,
                          ),
                  ),
                  child: Text(
                    '$dayNum',
                    style: TextStyle(
                      fontSize: 11,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isToday
                          ? todayInk
                          : isFuture
                              ? tokens.textTertiary
                              : tokens.textSecondary,
                      fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                    ),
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
  const _WeeklyGoalCard({
    required this.checkedDays,
    required this.hasPending,
    required this.onStartWalk,
  });

  final int checkedDays;
  final bool hasPending;
  final VoidCallback onStartWalk;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final countColor = isDark ? const Color(0xFFFFCF76) : const Color(0xFFF18A05);

    return MochiWarmCard(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 290 || textScale > 1.25;
          final left = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '本周打卡',
                style: TextStyle(
                  fontSize: 13,
                  color: tokens.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '$checkedDays',
                    style: TextStyle(
                      fontSize: 36,
                      height: 1.12,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: countColor,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '天',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                hasPending ? '有记录待同步 · 确认后点亮打卡' : '每次满 5 分钟就能打卡',
                style: TextStyle(
                  fontSize: 12,
                  color: hasPending
                      ? (isDark ? const Color(0xFFFFCB80) : const Color(0xFFA1500A))
                      : (isDark ? const Color(0xFFC7CEE4) : tokens.textSecondary),
                ),
              ),
              const SizedBox(height: 11),
              MochiGoldPillButton(
                label: '轻松走 10 分钟 →',
                height: 37,
                fontSize: 12.5,
                onTap: onStartWalk,
              ),
            ],
          );

          const mascot = MochiGlowMascot(
            'assets/images/ip_sport_warmup.webp',
            width: 136,
            height: 134,
            semanticLabel: '煤球戴上发带准备运动',
          );

          if (narrow) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  left,
                  const SizedBox(height: 10),
                  const Center(child: mascot),
                ],
              ),
            );
          }

          return ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 152),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 138, 16),
                  child: left,
                ),
                const Positioned(
                  right: 6,
                  bottom: 0,
                  child: mascot,
                ),
              ],
            ),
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
              const SizedBox(width: 9),
              Expanded(
                child: _QuickWorkoutCard(
                  spec: kQuickWorkouts[row + 1],
                  onTap: () => onStartWorkout(kQuickWorkouts[row + 1].type),
                ),
              ),
            ],
          ),
          if (row + 2 < kQuickWorkouts.length) const SizedBox(height: 9),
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
      child: MochiCard(
        radius: 17,
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(6, 7, 8, 7),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Row(
            children: [
              MochiGlowMascot(
                spec.cardAssetPath,
                width: 48,
                height: 48,
                haloStrength: 0.65,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      spec.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${spec.plannedMinutes} 分钟',
                      style: TextStyle(
                        fontSize: 12,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 17, color: tokens.textTertiary),
            ],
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
    this.weekly,
    required this.totalMinutes,
    required this.maxDaySeconds,
    required this.hasPending,
    required this.onTapDay,
  });

  final List<String> weekKeys;
  final String todayKey;
  final WeeklyWorkoutsModel? weekly;
  final int totalMinutes;
  final int maxDaySeconds;
  final bool hasPending;
  final void Function(String dayKey, bool isToday) onTapDay;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subText = hasPending
        ? '有记录待同步（暂不计入周总）'
        : ((weekly?.totalSeconds ?? 0) > 0 ? '按开始日统计已确认运动' : '本周还没有运动记录');
    return MochiCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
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
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subText,
                      style: TextStyle(
                        fontSize: 12,
                        color: hasPending
                            ? (isDark ? const Color(0xFFFFCB80) : const Color(0xFFA1500A))
                            : tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '$totalMinutes 分钟 ›',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: isDark ? const Color(0xFFFFCF76) : tokens.amberText,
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
                    daySeconds: weekly?.bucketForDay(weekKeys[i])?.totalSeconds ?? 0,
                    maxDaySeconds: maxDaySeconds,
                    isMint: i.isOdd,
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
    required this.daySeconds,
    required this.maxDaySeconds,
    required this.isMint,
    required this.tokens,
    required this.onTap,
  });

  final String dayKey;
  final bool isToday;
  final bool isFuture;
  final int daySeconds;
  final int maxDaySeconds;
  final bool isMint;
  final MochiThemeTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final weekday = BeijingDateTime.weekdayLabelFromDayKey(dayKey);
    final dayMinutes = daySeconds ~/ 60;
    final barHeight = isFuture
        ? 0.0
        : (maxDaySeconds > 0 && daySeconds > 0
            ? (46.0 * (daySeconds / maxDaySeconds)).clamp(8.0, 46.0)
            : 4.0);
    final colors = isMint
        ? (isDark
            ? const <Color>[Color(0xFF70E8C6), Color(0x853DAEA6)]
            : const <Color>[Color(0xFF27CD94), Color(0xFF97E8C8)])
        : (isDark
            ? const <Color>[Color(0xFFFFCF74), Color(0x82E68340)]
            : const <Color>[Color(0xFFFF9818), Color(0xFFFFBF5B)]);
    return InkWell(
      onTap: isFuture ? null : onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isFuture ? '' : '$dayMinutes',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: isDark ? const Color(0xFFDFE9FF) : tokens.textTertiary,
              ),
            ),
            const SizedBox(height: 5),
            Container(
              height: 46,
              alignment: Alignment.bottomCenter,
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: tokens.dividerColor),
                ),
              ),
              child: Container(
                width: 18,
                height: barHeight,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: colors,
                  ),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                    bottom: Radius.circular(2),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isToday ? '今' : weekday,
              style: TextStyle(
                fontSize: 11.5,
                color: isToday
                    ? (isDark ? const Color(0xFFFFCF76) : const Color(0xFFBB5D06))
                    : tokens.textSecondary,
                fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
