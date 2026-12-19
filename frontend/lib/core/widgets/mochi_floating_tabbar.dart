import 'package:material_ui/material_ui.dart';

import 'mochi_icons.dart';

/// Floating 4-tab rounded dock matching the day, midnight, and sleep-glass spec.
class MochiFloatingTabbar extends StatelessWidget {
  const MochiFloatingTabbar({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    this.useNightStyle = false,
    this.useSleepGlass = false,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final bool useNightStyle;
  final bool useSleepGlass;

  static const List<String> _labels = <String>['今日', '运动', '助眠', '我的'];

  @override
  Widget build(BuildContext context) {
    final isDark = useNightStyle || useSleepGlass || Theme.of(context).brightness == Brightness.dark;
    final activeText = isDark ? const Color(0xFFFFCF76) : const Color(0xFF282432);
    final inactiveText = isDark ? const Color(0xFFB3C1DE) : const Color(0xFF676976);
    final indicator = isDark ? const Color(0xFFFFCF76) : const Color(0xFFFFAF1C);

    final BoxDecoration decoration = useSleepGlass
        ? BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment(-0.85, -0.8),
              end: Alignment(0.95, 0.9),
              colors: <Color>[Color(0xEF222B48), Color(0xEF101930)],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0x2EBCCBFF)),
            boxShadow: const <BoxShadow>[
              BoxShadow(color: Color(0x55080C1F), blurRadius: 22, offset: Offset(0, 10)),
            ],
          )
        : isDark
            ? BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment(-0.8, -0.9),
                  end: Alignment(0.9, 0.9),
                  colors: <Color>[Color(0xFF202B46), Color(0xFF151D34)],
                  stops: <double>[0.0, 0.75],
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0x359CAEE6)),
                boxShadow: const <BoxShadow>[
                  BoxShadow(color: Color(0x55050919), blurRadius: 24, offset: Offset(0, 10)),
                ],
              )
            : BoxDecoration(
                color: const Color(0xF7FFFFFF),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0x10181821)),
                boxShadow: const <BoxShadow>[
                  BoxShadow(color: Color(0x14121A29), blurRadius: 21, offset: Offset(0, 8)),
                ],
              );

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 0, 15, 14),
        child: Container(
          height: 70,
          decoration: decoration,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Material(
            type: MaterialType.transparency,
            child: Row(
              children: [
                for (int i = 0; i < 4; i++)
                  Expanded(
                    child: _FloatingTabItem(
                      index: i,
                      label: _labels[i],
                      active: selectedIndex == i,
                      isDark: isDark,
                      activeText: activeText,
                      inactiveText: inactiveText,
                      indicatorColor: indicator,
                      onTap: () => onSelect(i),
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

class _FloatingTabItem extends StatelessWidget {
  const _FloatingTabItem({
    required this.index,
    required this.label,
    required this.active,
    required this.isDark,
    required this.activeText,
    required this.inactiveText,
    required this.indicatorColor,
    required this.onTap,
  });

  final int index;
  final String label;
  final bool active;
  final bool isDark;
  final Color activeText;
  final Color inactiveText;
  final Color indicatorColor;
  final VoidCallback onTap;

  Widget _buildIcon() {
    if (index == 3) {
      final face = MochiFacePortrait(
        MochiFaceMood.fine,
        width: 29,
        dimmed: !isDark && !active,
      );
      if (!isDark) {
        return face;
      }
      return DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: active ? const Color(0x66FFCE78) : const Color(0x36D9DDFF),
              blurRadius: active ? 6 : 3,
              spreadRadius: active ? 0.5 : 0,
            ),
          ],
        ),
        child: Opacity(opacity: active ? 1.0 : 0.86, child: face),
      );
    }

    final iconName = index == 0
        ? MochiIconName.home
        : index == 1
            ? MochiIconName.step
            : MochiIconName.moon;
    if (active) {
      return MochiIcon(
        iconName,
        size: 26,
        inkColor: isDark ? const Color(0xFFFFCF76) : const Color(0xFF30282A),
        paperColor: isDark ? const Color(0xFF3C3341) : const Color(0xFFFFFDF8),
        honeyColor: isDark ? const Color(0xFFFFBC50) : const Color(0xFFFFB445),
        irisColor: isDark ? const Color(0xFFCAB7FF) : const Color(0xFFC8B7FA),
      );
    }
    return MochiIcon(
      iconName,
      size: 26,
      inkColor: isDark ? const Color(0xFFB3C1DE) : const Color(0xFF888995),
      paperColor: Colors.transparent,
      honeyColor: Colors.transparent,
      irisColor: Colors.transparent,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: InkWell(
        onTap: onTap,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        highlightColor: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 58,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 27,
                child: Center(child: _buildIcon()),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.05,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active ? activeText : inactiveText,
                ),
              ),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: active ? 12 : 4,
                height: 3,
                decoration: BoxDecoration(
                  color: active ? indicatorColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: active && isDark
                      ? const <BoxShadow>[
                          BoxShadow(color: Color(0x88FFBF53), blurRadius: 8),
                        ]
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
