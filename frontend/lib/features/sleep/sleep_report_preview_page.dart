import 'package:material_ui/material_ui.dart';

import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../theme/theme_mode_sheet.dart';

/// 08 Morning Journal guest preview route (no sleep score or fabricated data).
class SleepReportPreviewPage extends StatelessWidget {
  const SleepReportPreviewPage({
    super.key,
    required this.clock,
    required this.themeController,
    required this.onBack,
  });

  final AppClock clock;
  final ThemeController themeController;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final bjt = BeijingDateTime.fromUtc(clock.nowUtc());

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBack();
      },
      child: Scaffold(
        backgroundColor: tokens.pageBackground,
        appBar: AppBar(
          backgroundColor: tokens.pageBackground,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            tooltip: '返回',
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
          ),
          title: Text(
            '昨晚记录',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
          ),
          actions: [
            IconButton(
              tooltip: '主题模式',
              onPressed: () => showThemeModeSheet(context, themeController),
              icon: const Icon(Icons.brightness_6_outlined),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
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
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      const MochiAssetImage(
                        'assets/images/ip_sleep_drowsy.webp',
                        width: 96,
                        height: 96,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${bjt.dateLabel} · 周${bjt.weekdayLabel}',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: tokens.textPrimary,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '游客模式暂无已保存的晨记或夜间活动记录。完整七日感受、卧床时间补记与回顾联动将在后续任务接入。',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: tokens.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton(
                  onPressed: onBack,
                  child: const Text('返回'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
