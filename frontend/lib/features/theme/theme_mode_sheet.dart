import 'package:material_ui/material_ui.dart';

import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/widgets/mochi_icons.dart';

/// Opens the local-only day/night theme selector sheet (PRD §05.4, E09, E10).
Future<void> showThemeModeSheet(
  BuildContext context,
  ThemeController controller,
) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: false,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final tokens = MochiThemeTokens.of(context);
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return Container(
            decoration: BoxDecoration(
              gradient: isDark
                  ? const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[Color(0xFF1D2846), Color(0xFF11192F)],
                    )
                  : null,
              color: isDark ? null : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border(
                top: BorderSide(
                  color: isDark ? const Color(0x45ADBBEC) : const Color(0x14181821),
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0x55AFC0EC) : const Color(0x28181821),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '主题模式',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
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
                    Text(
                      '外观偏好仅保存在当前设备本地，切换不会中断计时或重置页面。',
                      style: TextStyle(fontSize: 12.5, color: tokens.textSecondary),
                    ),
                    const SizedBox(height: 14),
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
                      const SizedBox(height: 9),
                    ],
                  ],
                ),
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

  MochiIconName get _iconName {
    switch (mode) {
      case ThemePreference.auto:
        return MochiIconName.dayNight;
      case ThemePreference.light:
        return MochiIconName.sun;
      case ThemePreference.dark:
        return MochiIconName.moon;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      selected: selected,
      label: '${mode.title}，${mode.description}',
      child: Material(
        color: selected
            ? (isDark ? const Color(0x2EFFBA4C) : tokens.amberSoft)
            : (isDark ? const Color(0x8818223A) : tokens.cardMutedBackground),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: selected
                ? (isDark ? const Color(0x99FFCF76) : tokens.amber)
                : (isDark ? const Color(0x22AFC4FF) : Colors.transparent),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                MochiIcon(
                  _iconName,
                  size: 24,
                  inkColor: selected
                      ? (isDark ? const Color(0xFFFFCF76) : tokens.amberText)
                      : tokens.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mode.title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        mode.description,
                        style: TextStyle(fontSize: 12, color: tokens.textSecondary),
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
