import 'package:material_ui/material_ui.dart';

import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';

/// Opens the local-only day/night theme selector sheet (PRD §05.4, E09, E10).
Future<void> showThemeModeSheet(
  BuildContext context,
  ThemeController controller,
) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      return AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final tokens = MochiThemeTokens.of(context);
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
                          '主题模式',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                              ),
                        ),
                      ),
                      IconButton(
                        tooltip: '关闭',
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '外观偏好仅保存在当前设备本地，切换不会中断计时或重置页面。',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                        ),
                  ),
                  const SizedBox(height: 12),
                  for (final mode in ThemePreference.values) ...[
                    _ThemeOptionTile(
                      mode: mode,
                      selected: controller.preference == mode,
                      onTap: () async {
                        final saved = await controller.setPreference(mode);
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                        if (!saved && messenger != null) {
                          messenger
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              const SnackBar(
                                content: Text('本次已切换，未能保存主题偏好'),
                              ),
                            );
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

class _ThemeOptionTile extends StatelessWidget {
  const _ThemeOptionTile({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final ThemePreference mode;
  final bool selected;
  final VoidCallback onTap;

  IconData get _icon {
    switch (mode) {
      case ThemePreference.auto:
        return Icons.brightness_auto_rounded;
      case ThemePreference.light:
        return Icons.wb_sunny_rounded;
      case ThemePreference.dark:
        return Icons.nightlight_round;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '${mode.title}，${mode.description}',
      child: Material(
        color: selected ? tokens.amberSoft : tokens.cardMutedBackground,
        borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusMd),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusMd),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  _icon,
                  color: selected ? tokens.amber : tokens.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mode.title,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: tokens.textPrimary,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        mode.description,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: tokens.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Icon(
                    Icons.check_circle_rounded,
                    color: tokens.amber,
                    semanticLabel: '已选中',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
