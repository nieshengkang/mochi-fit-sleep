import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/journal/journal_controller.dart';
import '../../core/journal/journal_models.dart';
import '../../core/sync/records_sync_controller.dart';
import '../../core/theme/mochi_theme.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../../core/widgets/mochi_icons.dart';
import '../../core/widgets/mochi_surfaces.dart';
import '../workout/workout_models.dart';
import 'home_controller.dart';
import 'home_slot_resolver.dart';

/// 02 Today Home screen (A01, A05, A06, E07).
class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.controller,
    this.authController,
    this.syncController,
    this.journalController,
    this.clock,
    required this.onOpenSportTab,
    required this.onOpenSleepTab,
    required this.onOpenSleepPlayer,
    required this.onOpenSleepReport,
    required this.onStartWalkWorkout,
    this.onOpenLogin,
    this.onOpenLoginForJournal,
    this.onOpenRecords,
  });

  final HomeController controller;
  final AuthController? authController;
  final RecordsSyncController? syncController;
  final JournalController? journalController;
  final AppClock? clock;
  final VoidCallback onOpenSportTab;
  final VoidCallback onOpenSleepTab;
  final VoidCallback onOpenSleepPlayer;
  final VoidCallback onOpenSleepReport;
  final VoidCallback onStartWalkWorkout;
  final VoidCallback? onOpenLogin;
  final Future<bool> Function()? onOpenLoginForJournal;
  final VoidCallback? onOpenRecords;

  Future<void> _showWalkSafetyDialog(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('开始轻松走 · 10 分钟'),
          content: const Text('选开阔平坦的路线按舒服的步子走，途中感到不适请及时停下休息。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('再等等'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                onStartWalkWorkout();
              },
              child: const Text('开始轻松走 · 10 分钟'),
            ),
          ],
        );
      },
    );
  }

  void _handleHeroAction(BuildContext context, HomeSlotResolution resolution) {
    switch (resolution.heroKind) {
      case HomeHeroKind.morningPrompt:
        break;
      case HomeHeroKind.eveningRelax:
        onOpenSleepPlayer();
        break;
      case HomeHeroKind.todayWorkoutDone:
        onOpenSportTab();
        break;
      case HomeHeroKind.poorMoodGentle:
      case HomeHeroKind.daytimeWalk:
        if (resolution.actionLabel == '查看本周') {
          onOpenSportTab();
        } else {
          _showWalkSafetyDialog(context);
        }
        break;
    }
  }

  Future<void> _handleMorningMoodTap(
    BuildContext context,
    String moodLabel,
    String todayKey,
  ) async {
    final mood = switch (moodLabel) {
      '睡得不错' => JournalMood.good,
      '没休息好' => JournalMood.poor,
      _ => JournalMood.fine,
    };
    final jc = journalController;
    final auth = authController?.state;
    final isLoggedIn = auth?.isLoggedIn ?? false;

    if (!isLoggedIn) {
      if (jc != null) {
        jc.stageMood(todayKey, mood);
      }
      if (onOpenLoginForJournal != null) {
        await onOpenLoginForJournal!();
        return;
      }
      if (!context.mounted) return;
      await showHonestBoundaryNotice(
        context,
        title: '需要登录保存晨记',
        message:
            '当前为游客体验模式，暂未登录保存晨记（已临时记下「$moodLabel」）。可先点「今天先跳过」收起晨间提问。',
      );
      return;
    }

    if (jc == null) {
      onOpenSleepReport();
      return;
    }

    if (jc.pendingForDay(todayKey) != null) {
      jc.selectWakeDay(todayKey);
      onOpenSleepReport();
      return;
    }
    if (!(auth?.saveEnabled ?? false)) {
      jc.stageMood(todayKey, mood);
      onOpenSleepReport();
      return;
    }

    final outcome = await jc.saveMoodForDay(todayKey, mood);
    if (!context.mounted) return;
    if (!outcome.ok) {
      jc.selectWakeDay(todayKey);
      onOpenSleepReport();
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('已记下今天：${mood.label}')),
      );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        controller,
        ?authController,
        ?syncController,
        ?journalController,
      ]),
      builder: (context, _) {
        final tokens = MochiThemeTokens.of(context);
        final isLoggedIn = authController?.state.isLoggedIn ?? false;
        final todayKey = clock != null
            ? BeijingDateTime.fromUtc(clock!.nowUtc()).dayKey
            : (journalController?.todayDayKey ?? '');
        final summary = isLoggedIn ? syncController?.homeSummary : null;
        final pendingJournal =
            isLoggedIn ? journalController?.pendingForDay(todayKey) : null;
        final todayJournal = isLoggedIn
            ? journalController?.displayForDay(todayKey) ??
                (pendingJournal == null ? summary?.todayJournal : null)
            : null;
        final totalPending = (syncController?.totalPendingCount ?? 0) +
            (journalController?.pendingCount ?? 0);
        final todayCount = summary?.todayWorkoutCount ?? 0;
        final todayMinutes = summary?.todayWorkoutMinutes ?? 0;
        final todayPending = (isLoggedIn && syncController != null && clock != null)
            ? syncController!.pendingWorkoutsCountForDay(todayKey)
            : 0;
        final workoutFootLabel = todayPending > 0
            ? (todayCount > 0
                ? '今天 $todayMinutes 分钟 · 待同步 $todayPending'
                : '有 $todayPending 条记录待同步')
            : (todayCount > 0
                ? '今天 $todayCount 次 · $todayMinutes 分钟'
                : ((syncController?.workoutCountSummary?.count ?? 0) > 0
                    ? '今天动一动'
                    : '开始第一次运动'));
        final pendingLabel = pendingJournal?.cancelRequested == true
            ? '待核实删除'
            : '待同步';
        final journalFootLabel = pendingJournal != null
            ? '${todayJournal?.moodLabel ?? '移动中'} · $pendingLabel'
            : todayJournal != null
                ? (todayJournal.bedDurationMin != null
                    ? '${todayJournal.moodLabel} · ${formatJournalBedDurationChinese(todayJournal.bedDurationMin!)}'
                    : '${todayJournal.moodLabel} · 查看晨记')
                : '记下醒来感受';
        final resolution = controller.currentResolution(
          todayJournalMood: todayJournal?.mood,
          todayValidWorkoutCount: todayCount,
        );
        final companion = controller.companionLook(isEvening: resolution.isEvening);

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
                    _HomeGreetingHeader(resolution: resolution),
                    const SizedBox(height: 12),
                    _HomeHeroCard(
                      resolution: resolution,
                      companion: companion,
                      onPokeCompanion: controller.pokeCompanion,
                      onHeroAction: () => _handleHeroAction(context, resolution),
                      onSelectMood: (label) =>
                          _handleMorningMoodTap(context, label, resolution.dayKey),
                      onSkipMorning: controller.skipMorningPromptForToday,
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
                        final narrow = constraints.maxWidth < 290 || textScale > 1.35;
                        final leftCard = _DuoRingCard(
                          title: '今日运动',
                          iconName: MochiIconName.step,
                          ringColor: Theme.of(context).brightness == Brightness.dark
                              ? const Color(0xFF5BDFB3)
                              : tokens.mint,
                          footColor: tokens.mintText,
                          assetPath: 'assets/images/ip_sport_warmup.webp',
                          footLabel: workoutFootLabel,
                          onTap: onOpenSportTab,
                        );
                        final rightCard = _DuoRingCard(
                          title: '昨晚记录',
                          iconName: MochiIconName.moon,
                          ringColor: Theme.of(context).brightness == Brightness.dark
                              ? const Color(0xFFB295FF)
                              : tokens.lavender,
                          footColor: tokens.lavenderText,
                          assetPath: 'assets/images/ip_sleep_drowsy.webp',
                          footLabel: journalFootLabel,
                          onTap: () {
                            journalController?.selectWakeDay(todayKey);
                            onOpenSleepReport();
                          },
                        );
                        if (narrow) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              leftCard,
                              const SizedBox(height: 11),
                              rightCard,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: leftCard),
                            const SizedBox(width: 11),
                            Expanded(child: rightCard),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    _SlimActionCard(
                      icon: const MochiIcon(MochiIconName.moon, size: 24),
                      title: '睡前放松 · 听雨声',
                      subtitle: '雨声与猫呼噜 · 随时听一会儿',
                      onTap: onOpenSleepPlayer,
                    ),
                    const SizedBox(height: 12),
                    _SlimActionCard(
                      icon: const MochiIcon(MochiIconName.saved, size: 24),
                      title: isLoggedIn ? '查看我的记录' : '登录管理我的记录',
                      subtitle: isLoggedIn
                          ? (totalPending > 0
                              ? '有 $totalPending 条记录待同步确认'
                              : '查看已确认的运动、助眠与晨记')
                          : '游客可自由体验，保存记录需先登录',
                      onTap: () {
                        if (isLoggedIn) {
                          if (onOpenRecords != null) {
                            onOpenRecords!();
                          }
                          return;
                        }
                        if (onOpenLogin != null) {
                          onOpenLogin!();
                        } else {
                          showHonestBoundaryNotice(
                            context,
                            title: '暂未开通登录保存',
                            message:
                                '当前为游客体验模式，可自由体验首页、运动计时与装扮试穿；账号登录与云端记录保存将在后续版本接入。',
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HomeGreetingHeader extends StatelessWidget {
  const _HomeGreetingHeader({required this.resolution});

  final HomeSlotResolution resolution;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 7,
            children: [
              Text(
                resolution.greeting,
                style: TextStyle(
                  fontSize: 26,
                  height: 1.24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: tokens.textPrimary,
                ),
              ),
              MochiIcon(
                resolution.isEvening ? MochiIconName.moon : MochiIconName.sun,
                size: 25,
                inkColor: isDark ? const Color(0xFFFFCF76) : const Color(0xFF302C32),
                honeyColor: isDark ? const Color(0xFFFFCB62) : const Color(0xFFFFBD53),
                irisColor: isDark ? const Color(0xFFCAB7FF) : const Color(0xFFC8B7FA),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${resolution.dateLabel}  星期${resolution.weekdayLabel}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: tokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeHeroCard extends StatelessWidget {
  const _HomeHeroCard({
    required this.resolution,
    required this.companion,
    required this.onPokeCompanion,
    required this.onHeroAction,
    required this.onSelectMood,
    required this.onSkipMorning,
  });

  final HomeSlotResolution resolution;
  final MochiCompanionLook companion;
  final VoidCallback onPokeCompanion;
  final VoidCallback onHeroAction;
  final ValueChanged<String> onSelectMood;
  final VoidCallback onSkipMorning;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final kickerColor = isDark ? const Color(0xFFFFCF76) : const Color(0xFF995417);
    final bubbleBg = isDark ? const Color(0xFF493549) : const Color(0xFFFFDE8B);
    final bubbleInk = isDark ? const Color(0xFFFFE5A7) : const Color(0xFF994901);
    final bubbleBorder = isDark ? const Color(0x50E9AE5E) : Colors.transparent;

    final Widget kicker = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 3,
          decoration: BoxDecoration(
            color: tokens.amber,
            borderRadius: BorderRadius.circular(5),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            resolution.kicker,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: kickerColor,
            ),
          ),
        ),
      ],
    );

    final Widget? ctaButton = resolution.actionLabel == null
        ? null
        : MochiGoldPillButton(
            label: '${resolution.actionLabel!} ›',
            darkPillInLight: true,
            height: 39,
            fontSize: 13,
            leading: MochiIcon(
              resolution.isEvening ? MochiIconName.moon : MochiIconName.step,
              size: 16,
              inkColor: isDark ? const Color(0xFF473024) : const Color(0xFFFFCA65),
              paperColor: isDark ? const Color(0xFFFFE4AC) : const Color(0xFF272728),
              honeyColor: isDark ? const Color(0xFFEF9F2E) : const Color(0xFFFFCA65),
            ),
            onTap: onHeroAction,
          );

    final Widget bubble = Transform.rotate(
      angle: -8 * math.pi / 180,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: bubbleBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: bubbleBorder),
        ),
        child: Text(
          companion.bubble,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: bubbleInk,
          ),
        ),
      ),
    );

    return MochiWarmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 290 || textScale > 1.25;
              if (compact) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      kicker,
                      const SizedBox(height: 8),
                      Text(
                        resolution.heading,
                        style: TextStyle(
                          fontSize: 22,
                          height: 1.25,
                          fontWeight: FontWeight.w800,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        resolution.description,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: isDark ? const Color(0xFFC7CEE4) : tokens.textSecondary,
                        ),
                      ),
                      if (ctaButton != null) ...[
                        const SizedBox(height: 12),
                        ctaButton,
                      ],
                      const SizedBox(height: 10),
                      Center(
                        child: Semantics(
                          button: true,
                          label: '摸摸煤球，${companion.bubble}',
                          child: InkWell(
                            onTap: onPokeCompanion,
                            borderRadius: BorderRadius.circular(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                bubble,
                                const SizedBox(height: 4),
                                MochiGlowMascot(
                                  companion.assetPath,
                                  width: 112,
                                  height: 112,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }

              return ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 202),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 146, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          kicker,
                          const SizedBox(height: 9),
                          Text(
                            resolution.heading,
                            style: TextStyle(
                              fontSize: 23,
                              height: 1.24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: tokens.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            resolution.description,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              color: isDark ? const Color(0xFFC7CEE4) : tokens.textSecondary,
                            ),
                          ),
                          if (ctaButton != null) ...[
                            const SizedBox(height: 14),
                            ctaButton,
                          ],
                        ],
                      ),
                    ),
                    Positioned(
                      right: 2,
                      bottom: 2,
                      child: Semantics(
                        button: true,
                        label: '摸摸煤球，${companion.bubble}',
                        child: GestureDetector(
                          onTap: onPokeCompanion,
                          behavior: HitTestBehavior.opaque,
                          child: MochiGlowMascot(
                            companion.assetPath,
                            width: 152,
                            height: 154,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 14,
                      right: 42,
                      child: IgnorePointer(child: bubble),
                    ),
                  ],
                ),
              );
            },
          ),
          if (resolution.heroKind == HomeHeroKind.morningPrompt) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 12, 10, 6),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xB818223A) : const Color(0xEBFFFFFF),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: tokens.dividerColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        const moods = <(String, MochiFaceMood)>[
                          ('睡得不错', MochiFaceMood.good),
                          ('一般', MochiFaceMood.fine),
                          ('没休息好', MochiFaceMood.poor),
                        ];
                        if (constraints.maxWidth < 250 || textScale > 1.25) {
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              for (final item in moods)
                                _MorningMoodButton(
                                  label: item.$1,
                                  mood: item.$2,
                                  onTap: () => onSelectMood(item.$1),
                                ),
                            ],
                          );
                        }
                        return Row(
                          children: [
                            for (int i = 0; i < moods.length; i++) ...[
                              Expanded(
                                child: _MorningMoodButton(
                                  label: moods[i].$1,
                                  mood: moods[i].$2,
                                  onTap: () => onSelectMood(moods[i].$1),
                                ),
                              ),
                              if (i < moods.length - 1) const SizedBox(width: 8),
                            ],
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 2),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: onSkipMorning,
                        child: Text(
                          '今天先跳过',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: isDark ? const Color(0xFFFFCF76) : tokens.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MorningMoodButton extends StatelessWidget {
  const _MorningMoodButton({
    required this.label,
    required this.mood,
    required this.onTap,
  });

  final String label;
  final MochiFaceMood mood;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = MochiThemeTokens.of(context);
    return Material(
      color: isDark ? const Color(0x6B384362) : const Color(0xFFF6F7F9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: tokens.dividerColor),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MochiFacePortrait(mood, width: 32),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: tokens.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DuoRingCard extends StatelessWidget {
  const _DuoRingCard({
    required this.title,
    required this.iconName,
    required this.ringColor,
    required this.footColor,
    required this.assetPath,
    required this.footLabel,
    required this.onTap,
  });

  final String title;
  final MochiIconName iconName;
  final Color ringColor;
  final Color footColor;
  final String assetPath;
  final String footLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      button: true,
      label: '$title，$footLabel',
      child: MochiCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(11, 12, 11, 13),
        child: Column(
          children: [
            Row(
              children: [
                MochiIcon(
                  iconName,
                  size: 18,
                  inkColor: ringColor,
                  paperColor: Colors.transparent,
                  honeyColor: ringColor.withValues(alpha: 0.35),
                  irisColor: ringColor.withValues(alpha: 0.45),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 17, color: tokens.textTertiary),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 118,
              height: 118,
              child: CustomPaint(
                painter: _StaticRingPainter(
                  ringColor: ringColor,
                  sweepRatio: 0.22,
                ),
                child: Center(
                  child: Container(
                    width: 102,
                    height: 102,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark ? null : Colors.white,
                      gradient: isDark
                          ? const RadialGradient(
                              colors: <Color>[Color(0xFF29334D), Color(0xFF16213B)],
                              stops: <double>[0.0, 0.78],
                            )
                          : null,
                    ),
                    child: Center(
                      child: MochiGlowMascot(
                        assetPath,
                        width: 84,
                        height: 84,
                        haloStrength: 0.65,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              footLabel,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: footColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StaticRingPainter extends CustomPainter {
  const _StaticRingPainter({
    required this.ringColor,
    required this.sweepRatio,
  });

  final Color ringColor;
  final double sweepRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 8.0;
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = ringColor.withValues(alpha: 0.20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * sweepRatio,
      false,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _StaticRingPainter oldDelegate) =>
      oldDelegate.ringColor != ringColor || oldDelegate.sweepRatio != sweepRatio;
}

class _SlimActionCard extends StatelessWidget {
  const _SlimActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Widget icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return MochiCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 19, color: tokens.textTertiary),
        ],
      ),
    );
  }
}

/// Shared walk shortcut helper type exported cleanly for routing.
const WorkoutType kHomeQuickWalkType = WorkoutType.walk;
