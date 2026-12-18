import 'package:material_ui/material_ui.dart';

import '../../core/theme/mochi_theme.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../workout/workout_models.dart';
import 'home_controller.dart';
import 'home_slot_resolver.dart';

/// 02 Today Home screen (A01, A05, A06, E07).
class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.controller,
    required this.onOpenSportTab,
    required this.onOpenSleepTab,
    required this.onOpenSleepPlayer,
    required this.onOpenSleepReport,
    required this.onStartWalkWorkout,
  });

  final HomeController controller;
  final VoidCallback onOpenSportTab;
  final VoidCallback onOpenSleepTab;
  final VoidCallback onOpenSleepPlayer;
  final VoidCallback onOpenSleepReport;
  final VoidCallback onStartWalkWorkout;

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

  Future<void> _handleGuestMorningMoodTap(BuildContext context, String moodLabel) {
    return showHonestBoundaryNotice(
      context,
      title: '需要登录保存晨记',
      message: '当前为游客体验模式，暂未开通账号登录与晨记保存（你刚点了「$moodLabel」）。可先点「今天先跳过」收起晨间提问。',
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final tokens = MochiThemeTokens.of(context);
        final resolution = controller.currentResolution();
        final companion = controller.companionLook(isEvening: resolution.isEvening);

        return Scaffold(
          backgroundColor: tokens.pageBackground,
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _HomeGreetingHeader(resolution: resolution),
                  const SizedBox(height: 14),
                  _HomeHeroCard(
                    resolution: resolution,
                    companion: companion,
                    onPokeCompanion: controller.pokeCompanion,
                    onHeroAction: () => _handleHeroAction(context, resolution),
                    onSelectMood: (label) => _handleGuestMorningMoodTap(context, label),
                    onSkipMorning: controller.skipMorningPromptForToday,
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final narrow = constraints.maxWidth < 300;
                      final cards = [
                        _DailySummaryCard(
                          title: '今日运动',
                          icon: Icons.directions_run_rounded,
                          accentColor: tokens.mint,
                          softColor: tokens.mintSoft,
                          assetPath: 'assets/images/workout_run.webp',
                          footLabel: '开始第一次运动',
                          onTap: onOpenSportTab,
                        ),
                        _DailySummaryCard(
                          title: '昨晚记录',
                          icon: Icons.nightlight_round,
                          accentColor: tokens.lavender,
                          softColor: tokens.lavenderSoft,
                          assetPath: 'assets/images/ip_sleep_drowsy.webp',
                          footLabel: '记一下昨晚',
                          onTap: onOpenSleepReport,
                        ),
                      ];
                      if (narrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            cards[0],
                            const SizedBox(height: 12),
                            cards[1],
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: cards[0]),
                          const SizedBox(width: 12),
                          Expanded(child: cards[1]),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _ActionCtaButton(
                          label: '开始运动',
                          icon: Icons.directions_run_rounded,
                          backgroundColor: tokens.amber,
                          foregroundColor: const Color(0xFF1F1605),
                          onTap: onOpenSportTab,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _ActionCtaButton(
                          label: '睡前放松',
                          icon: Icons.nightlight_round,
                          backgroundColor: tokens.lavenderSoft,
                          foregroundColor: tokens.textPrimary,
                          onTap: onOpenSleepTab,
                        ),
                      ),
                    ],
                  ),
                  if (resolution.heroKind != HomeHeroKind.morningPrompt) ...[
                    const SizedBox(height: 14),
                    _RecapBannerCard(onTap: onOpenSleepReport),
                  ],
                ],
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(
              resolution.greeting,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: tokens.textPrimary,
                  ),
            ),
            Icon(
              resolution.isEvening ? Icons.nightlight_round : Icons.wb_sunny_rounded,
              size: 20,
              color: resolution.isEvening ? tokens.lavender : tokens.amber,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${resolution.dateLabel} · 周${resolution.weekdayLabel}（北京时间）',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
              ),
        ),
      ],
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
    final isEvening = resolution.isEvening;
    final gradientColors = isEvening
        ? <Color>[tokens.cardBackground, tokens.lavenderSoft]
        : <Color>[tokens.heroStart, tokens.heroEnd];

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
        border: Border.all(
          color: isEvening ? tokens.cardBorder : tokens.heroBorder,
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 290;
              final leftColumn = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    resolution.kicker,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: isEvening ? tokens.lavender : tokens.amber,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    resolution.heading,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: tokens.textPrimary,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    resolution.description,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: tokens.textSecondary,
                        ),
                  ),
                  if (resolution.actionLabel != null) ...[
                    const SizedBox(height: 12),
                    FilledButton.tonal(
                      onPressed: onHeroAction,
                      child: Text('${resolution.actionLabel!} ›'),
                    ),
                  ],
                ],
              );

              final mascotButton = Semantics(
                button: true,
                label: '摸摸煤球，${companion.bubble}',
                child: InkWell(
                  onTap: onPokeCompanion,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: tokens.cardBackground,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: tokens.cardBorder),
                          ),
                          child: Text(
                            companion.bubble,
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: tokens.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        MochiAssetImage(
                          companion.assetPath,
                          width: 92,
                          height: 92,
                        ),
                      ],
                    ),
                  ),
                ),
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    leftColumn,
                    const SizedBox(height: 12),
                    Center(child: mascotButton),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: leftColumn),
                  const SizedBox(width: 8),
                  mascotButton,
                ],
              );
            },
          ),
          if (resolution.heroKind == HomeHeroKind.morningPrompt) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.cardBackground,
                borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusMd),
                border: Border.all(color: tokens.dividerColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceEvenly,
                    children: [
                      for (final mood in const ['睡得不错', '一般', '没休息好'])
                        OutlinedButton(
                          onPressed: () => onSelectMood(mood),
                          child: Text(mood),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: onSkipMorning,
                      child: const Text('今天先跳过'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DailySummaryCard extends StatelessWidget {
  const _DailySummaryCard({
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.softColor,
    required this.assetPath,
    required this.footLabel,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Color accentColor;
  final Color softColor;
  final String assetPath;
  final String footLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return Semantics(
      button: true,
      label: '$title，$footLabel',
      child: Material(
        color: tokens.cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
          side: BorderSide(color: tokens.cardBorder),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(icon, size: 18, color: accentColor),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: tokens.textPrimary,
                            ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, size: 18, color: tokens.textTertiary),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: 68,
                  height: 68,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: softColor,
                    shape: BoxShape.circle,
                  ),
                  child: MochiAssetImage(assetPath),
                ),
                const SizedBox(height: 10),
                Text(
                  footLabel,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: accentColor,
                        fontWeight: FontWeight.w600,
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

class _ActionCtaButton extends StatelessWidget {
  const _ActionCtaButton({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 20, color: foregroundColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: foregroundColor,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              Text(
                '→',
                style: TextStyle(
                  color: foregroundColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecapBannerCard extends StatelessWidget {
  const _RecapBannerCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return Material(
      color: tokens.cardBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
        side: BorderSide(color: tokens.cardBorder),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tokens.amberSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.auto_awesome_rounded, color: tokens.amber),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '近七天晨记',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: tokens.textPrimary,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '回看或补记醒来时的感受',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: tokens.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: tokens.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared walk shortcut helper type exported cleanly for routing.
const WorkoutType kHomeQuickWalkType = WorkoutType.walk;
