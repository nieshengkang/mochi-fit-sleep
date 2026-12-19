import 'package:material_ui/material_ui.dart';

import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../../core/widgets/mochi_icons.dart';
import '../../core/widgets/mochi_surfaces.dart';
import '../theme/theme_mode_sheet.dart';

/// 05 Profile guest screen aligned 1:1 with concept Plate 04 (`screens.js:185-198`):
/// header with security link, guest card, 3-col stat grid, flush-right list,
/// and compact warm trophy banner.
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
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final bjt = BeijingDateTime.fromUtc(clock.nowUtc());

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
                      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '我的',
                                  style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                    color: tokens.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${bjt.dateLabel}  星期${bjt.weekdayLabel}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: tokens.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: TextButton(
                              onPressed: () => showHonestBoundaryNotice(
                                context,
                                title: '账号与安全',
                                message: '当前为游客体验模式，账号绑定与安全设置将在后续版本接入。',
                              ),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 32),
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                '账号与安全',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? const Color(0xFFFFCF76) : tokens.amberText,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    MochiCard(
                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                      child: Row(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: isDark
                                  ? const RadialGradient(
                                      center: Alignment(-0.08, 0.24),
                                      colors: <Color>[Color(0xFF84502D), Color(0xFF332742)],
                                    )
                                  : const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: <Color>[Color(0xFFFFF5D5), Color(0xFFFFBF50)],
                                    ),
                              border: Border.all(
                                color: isDark ? const Color(0xFFE7B36F) : const Color(0xFFFFEABD),
                                width: isDark ? 2.0 : 3.0,
                              ),
                              boxShadow: isDark
                                  ? const <BoxShadow>[
                                      BoxShadow(color: Color(0x3DFAB354), blurRadius: 13),
                                    ]
                                  : null,
                            ),
                            child: const ClipOval(
                              child: Padding(
                                padding: EdgeInsets.all(2),
                                child: MochiAssetImage(
                                  'assets/images/ip_mood_greet.webp',
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '游客模式',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: tokens.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '登录保存记录',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: tokens.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: isDark ? const Color(0x20FFBF54) : const Color(0xFFFFF2DA),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99),
                              side: BorderSide(
                                color: isDark ? const Color(0x33FFCC76) : Colors.transparent,
                              ),
                            ),
                            child: InkWell(
                              onTap: onOpenWardrobe,
                              borderRadius: BorderRadius.circular(99),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    MochiIcon(
                                      MochiIconName.hanger,
                                      size: 16,
                                      inkColor: isDark ? const Color(0xFFFFCF76) : const Color(0xFF9C5306),
                                      hangerStarColor: isDark ? const Color(0xFFFFCF76) : const Color(0xFFDF850D),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '煤球装扮',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? const Color(0xFFFFCF76) : const Color(0xFF9C5306),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    MochiCard(
                      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: _ProfileStatItem(
                              icon: const MochiIcon(MochiIconName.step, size: 30),
                              label: '累计运动',
                              valueNumber: '0',
                              valueUnit: ' 次',
                              numberColor: isDark ? const Color(0xFFFFCF76) : tokens.textPrimary,
                              onTap: onOpenSportTab,
                            ),
                          ),
                          Container(width: 1, height: 54, color: tokens.dividerColor),
                          Expanded(
                            child: _ProfileStatItem(
                              icon: const MochiIcon(MochiIconName.morning, size: 30),
                              label: '近七天晨记',
                              valueNumber: '0',
                              valueUnit: ' 晚',
                              numberColor: isDark ? const Color(0xFFC7B2FF) : tokens.textPrimary,
                              onTap: onOpenSleepTab,
                            ),
                          ),
                          Container(width: 1, height: 54, color: tokens.dividerColor),
                          Expanded(
                            child: _ProfileStatItem(
                              icon: const MochiIcon(MochiIconName.tee, size: 30),
                              label: '已解锁装扮',
                              valueNumber: '5',
                              valueUnit: ' / 6',
                              numberColor: isDark ? const Color(0xFF7AE4BE) : tokens.textPrimary,
                              onTap: onOpenWardrobe,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    MochiCard(
                      child: Column(
                        children: [
                          _SettingsRow(
                            icon: const MochiIcon(MochiIconName.book, size: 24),
                            title: '我的记录',
                            trailingText: '运动 · 助眠 · 晨记',
                            onTap: () => showHonestBoundaryNotice(
                              context,
                              title: '我的记录',
                              message: '登录并开启「记录保存」授权后，可查看已确认的运动、助眠与晨记历史。',
                            ),
                          ),
                          Divider(height: 1, indent: 16, endIndent: 16, color: tokens.dividerColor),
                          _SettingsRow(
                            icon: const MochiIcon(MochiIconName.shield, size: 24),
                            title: '数据与隐私',
                            trailingText: '管理权限',
                            onTap: () => showHonestBoundaryNotice(
                              context,
                              title: '数据与隐私',
                              message:
                                  '本应用将「账号登录」「记录保存」「装扮保存」三层授权彼此独立校验，新账号记录保存默认关闭。当前版本未登录。',
                            ),
                          ),
                          Divider(height: 1, indent: 16, endIndent: 16, color: tokens.dividerColor),
                          _SettingsRow(
                            icon: const MochiIcon(MochiIconName.dayNight, size: 24),
                            title: '主题模式',
                            trailingText: themeController.preference.title,
                            onTap: () => showThemeModeSheet(context, themeController),
                          ),
                          Divider(height: 1, indent: 16, endIndent: 16, color: tokens.dividerColor),
                          _SettingsRow(
                            icon: const MochiIcon(MochiIconName.terms, size: 24),
                            title: '用户协议与隐私政策',
                            onTap: () => showHonestBoundaryNotice(
                              context,
                              title: '用户协议与隐私政策',
                              message: '正式协议文档将于上线前接入。当前游客体验不上传任何个人身份或健康数据。',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    MochiWarmCard(
                      minHeight: 74,
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          onTap: onOpenWardrobe,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                            child: Row(
                              children: [
                                const MochiGlowMascot(
                                  'assets/images/ip_sport_win.webp',
                                  width: 62,
                                  height: 64,
                                  haloStrength: 0.9,
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        '冠军星光奖杯',
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          color: tokens.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '未解锁 · 首次有效打卡后解锁',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: isDark ? const Color(0xFFC7CEE4) : tokens.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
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

class _ProfileStatItem extends StatelessWidget {
  const _ProfileStatItem({
    required this.icon,
    required this.label,
    required this.valueNumber,
    required this.valueUnit,
    required this.numberColor,
    required this.onTap,
  });

  final Widget icon;
  final String label;
  final String valueNumber;
  final String valueUnit;
  final Color numberColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: tokens.textSecondary,
              ),
            ),
            const SizedBox(height: 3),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: valueNumber,
                    style: TextStyle(
                      fontSize: 23,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: numberColor,
                    ),
                  ),
                  TextSpan(
                    text: valueUnit,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailingText,
  });

  final Widget icon;
  final String title;
  final String? trailingText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                icon,
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (trailingText != null) ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(
                      trailingText!,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                Icon(Icons.chevron_right_rounded, size: 18, color: tokens.textTertiary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
