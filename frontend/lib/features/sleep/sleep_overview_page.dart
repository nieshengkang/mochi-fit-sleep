import 'package:material_ui/material_ui.dart';

import '../../core/theme/mochi_theme.dart';
import '../../core/widgets/mochi_asset_image.dart';

/// 04 Sleep Overview guest shell (A01, B09): allows starting 10-min stretch and
/// inspecting sleep player / morning journal preview without login.
class SleepOverviewPage extends StatelessWidget {
  const SleepOverviewPage({
    super.key,
    required this.onOpenSleepPlayer,
    required this.onStartStretchWorkout,
    required this.onOpenSleepReport,
  });

  final VoidCallback onOpenSleepPlayer;
  final VoidCallback onStartStretchWorkout;
  final VoidCallback onOpenSleepReport;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.pageBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: tokens.cardBackground,
                  borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
                  border: Border.all(color: tokens.cardBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const MochiAssetImage(
                      'assets/images/scene_sleep_pillow.webp',
                      height: 156,
                      fit: BoxFit.cover,
                      semanticLabel: '煤球抱着月亮的助眠星空场景',
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '安心好眠',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: tokens.textPrimary,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '睡前放慢呼吸，可先拉伸再听一会儿雨声。',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: tokens.textSecondary,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Material(
                color: tokens.cardBackground,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
                  side: BorderSide(color: tokens.cardBorder),
                ),
                child: InkWell(
                  onTap: onOpenSleepPlayer,
                  borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: tokens.lavenderSoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.music_note_rounded, color: tokens.lavender),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '雨声与猫呼噜',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: tokens.textPrimary,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '三档定时 · 点击进入播放器视图',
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
              ),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: onStartStretchWorkout,
                child: const Text('先拉伸 10 分钟'),
              ),
              const SizedBox(height: 14),
              Material(
                color: tokens.cardBackground,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
                  side: BorderSide(color: tokens.cardBorder),
                ),
                child: InkWell(
                  onTap: onOpenSleepReport,
                  borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '昨晚休息得怎么样？',
                                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: tokens.textPrimary,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '暂无保存记录 · 选个感受记下这一晚',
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}
