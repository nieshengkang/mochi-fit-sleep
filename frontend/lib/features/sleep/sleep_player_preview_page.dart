import 'package:material_ui/material_ui.dart';

import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../theme/theme_mode_sheet.dart';

/// 07 Sleep Player guest shell route (B09 navigation target from 02, 04, 06).
/// Real audio synthesis & lockscreen playback belong to APP-08.
class SleepPlayerPreviewPage extends StatefulWidget {
  const SleepPlayerPreviewPage({
    super.key,
    required this.themeController,
    required this.returnOriginLabel,
    required this.onBack,
  });

  final ThemeController themeController;
  final String returnOriginLabel;
  final VoidCallback onBack;

  @override
  State<SleepPlayerPreviewPage> createState() => _SleepPlayerPreviewPageState();
}

class _SleepPlayerPreviewPageState extends State<SleepPlayerPreviewPage> {
  int _selectedMinutes = 30;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onBack();
      },
      child: Scaffold(
        backgroundColor: tokens.pageBackground,
        appBar: AppBar(
          backgroundColor: tokens.pageBackground,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            tooltip: '返回${widget.returnOriginLabel}',
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
          ),
          title: Text(
            '助眠播放器',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
          ),
          actions: [
            IconButton(
              tooltip: '主题模式',
              onPressed: () => showThemeModeSheet(context, widget.themeController),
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
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      const MochiAssetImage(
                        'assets/images/scene_sleep_pillow.webp',
                        height: 170,
                        fit: BoxFit.cover,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Text(
                              '雨声与猫呼噜',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: tokens.textPrimary,
                                  ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '定时档位：$_selectedMinutes 分钟（音频播放器引擎待 APP-08 接入）',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: tokens.textSecondary,
                                  ),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                for (final minutes in const [15, 30, 60])
                                  ChoiceChip(
                                    label: Text('$minutes 分钟'),
                                    selected: _selectedMinutes == minutes,
                                    onSelected: (_) {
                                      setState(() => _selectedMinutes = minutes);
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: () => showHonestBoundaryNotice(
                                context,
                                title: '真实音频引擎待接入',
                                message:
                                    '当前为 APP-07 路由与界面占位，真实音频起播、末 15 秒渐弱与锁屏验证将在 APP-08 实现。',
                              ),
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: const Text('试播（待接入音频）'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton(
                  onPressed: widget.onBack,
                  child: Text('返回${widget.returnOriginLabel}'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
