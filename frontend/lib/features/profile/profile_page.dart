import 'package:material_ui/material_ui.dart';

import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../theme/theme_mode_sheet.dart';

/// 05 Profile guest screen: guest identity, 0-record stats, outfit entry, and
/// local-only theme preference entry (PRD §05, A01, E09, E10).
class ProfilePage extends StatelessWidget {
  const ProfilePage({
    super.key,
    required this.clock,
    required this.themeController,
    required this.onOpenWardrobe,
    required this.onOpenSportTab,
    required this.onOpenSleepTab,
  });

  final AppClock clock;
  final ThemeController themeController;
  final VoidCallback onOpenWardrobe;
  final VoidCallback onOpenSportTab;
  final VoidCallback onOpenSleepTab;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: themeController,
      builder: (context, _) {
        final tokens = MochiThemeTokens.of(context);
        final bjt = BeijingDateTime.fromUtc(clock.nowUtc());

        return Scaffold(
          backgroundColor: tokens.pageBackground,
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${bjt.dateLabel} · 周${bjt.weekdayLabel}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: tokens.cardBackground,
                      borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
                      border: Border.all(color: tokens.cardBorder),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: tokens.amberSoft,
                                shape: BoxShape.circle,
                              ),
                              child: const MochiAssetImage(
                                'assets/images/ip_mood_greet.webp',
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '游客模式',
                                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: tokens.textPrimary,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '登录保存记录（后续接入正式登录）',
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: tokens.textSecondary,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _ProfileStatItem(
                                label: '累计运动',
                                value: '0 次',
                                onTap: onOpenSportTab,
                              ),
                            ),
                            Expanded(
                              child: _ProfileStatItem(
                                label: '近七天晨记',
                                value: '0 晚',
                                onTap: onOpenSleepTab,
                              ),
                            ),
                            Expanded(
                              child: _ProfileStatItem(
                                label: '已解锁装扮',
                                value: '5 / 6',
                                onTap: onOpenWardrobe,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Material(
                    color: tokens.cardBackground,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
                      side: BorderSide(color: tokens.cardBorder),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(Icons.checkroom_rounded, color: tokens.amber),
                          title: const Text('煤球装扮'),
                          subtitle: const Text('单选试穿 6 件装扮'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: onOpenWardrobe,
                        ),
                        Divider(height: 1, color: tokens.dividerColor),
                        ListTile(
                          leading: Icon(Icons.brightness_6_outlined, color: tokens.lavender),
                          title: const Text('主题模式'),
                          subtitle: Text('当前：${themeController.preference.title}'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => showThemeModeSheet(context, themeController),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ProfileStatItem extends StatelessWidget {
  const _ProfileStatItem({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: tokens.textPrimary,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
