import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../../core/widgets/mochi_icons.dart';
import '../../core/widgets/mochi_surfaces.dart';
import '../theme/theme_mode_sheet.dart';

/// 08 Morning Journal guest preview route (no sleep score or fabricated data).
class SleepReportPreviewPage extends StatelessWidget {
  const SleepReportPreviewPage({
    super.key,
    required this.clock,
    required this.themeController,
    required this.onBack,
    this.authController,
    this.onRequestLogin,
    this.forceNightSurface = true,
  });

  final AppClock clock;
  final ThemeController themeController;
  final VoidCallback onBack;
  final AuthController? authController;
  final VoidCallback? onRequestLogin;
  final bool forceNightSurface;

  Future<void> _onGuestMoodTap(BuildContext context, String label) {
    final isLoggedIn = authController?.state.isLoggedIn ?? false;
    if (!isLoggedIn && onRequestLogin != null) {
      onRequestLogin!();
      return Future<void>.value();
    }
    return showHonestBoundaryNotice(
      context,
      title: isLoggedIn ? '晨记编辑将在 APP-14 接入' : '需要登录保存晨记',
      message: isLoggedIn
          ? '当前已登录，七日晨记编辑与趋势联动将在 APP-14 接入；不会伪造保存「$label」感受。'
          : '当前为游客体验模式，暂不支持保存「$label」感受；完整七日晨记与夜间回顾联动将在后续任务接入。',
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final useNight = forceNightSurface || Theme.of(context).brightness == Brightness.dark;
    final bjt = BeijingDateTime.fromUtc(clock.nowUtc());
    final pageBg = useNight ? const Color(0xFF0D1324) : tokens.pageBackground;
    final titleInk = useNight ? Colors.white : tokens.textPrimary;
    final subInk = useNight ? const Color(0xFFB5C1DB) : tokens.textSecondary;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBack();
      },
      child: Scaffold(
        backgroundColor: pageBg,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          foregroundColor: titleInk,
          leading: IconButton(
            tooltip: '返回',
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          ),
          title: Text(
            '昨晚记录',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: titleInk,
            ),
          ),
          actions: [
            IconButton(
              tooltip: '主题模式',
              onPressed: () => showThemeModeSheet(context, themeController),
              icon: MochiIcon(MochiIconName.dayNight, size: 21, inkColor: titleInk),
            ),
          ],
        ),
        body: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 320,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const MochiAssetImage(
                    'assets/images/scene_sleep_deep.webp',
                    fit: BoxFit.cover,
                    alignment: Alignment.bottomCenter,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: useNight
                            ? const <Color>[
                                Color(0x6605071F),
                                Color(0x00080E22),
                                Color(0x000D1324),
                                Color(0xFF0D1324),
                              ]
                            : <Color>[
                                const Color(0x38FFFFFF),
                                const Color(0x00FFFFFF),
                                pageBg.withValues(alpha: 0.7),
                                pageBg,
                              ],
                        stops: const <double>[0.0, 0.36, 0.66, 0.97],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(17, 108, 17, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${bjt.dateLabel} · 周${bjt.weekdayLabel}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: titleInk,
                              shadows: useNight
                                  ? const <Shadow>[Shadow(color: Colors.black, blurRadius: 8)]
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '游客模式 · 仅预览界面',
                            style: TextStyle(
                              fontSize: 12,
                              color: useNight ? const Color(0xFFE0E5FA) : subInk,
                              shadows: useNight
                                  ? const <Shadow>[Shadow(color: Colors.black, blurRadius: 6)]
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    MochiCard(
                      glassNight: useNight,
                      forceDark: useNight,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '今天醒来感觉怎么样？',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: titleInk,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              for (final item in const <(String, MochiFaceMood)>[
                                ('睡得不错', MochiFaceMood.good),
                                ('一般', MochiFaceMood.fine),
                                ('没休息好', MochiFaceMood.poor),
                              ]) ...[
                                Expanded(
                                  child: Material(
                                    color: useNight
                                        ? const Color(0x6B384362)
                                        : const Color(0xFFF6F7F9),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      side: BorderSide(
                                        color: useNight
                                            ? const Color(0x28AFC0EC)
                                            : tokens.dividerColor,
                                      ),
                                    ),
                                    child: InkWell(
                                      onTap: () => _onGuestMoodTap(context, item.$1),
                                      borderRadius: BorderRadius.circular(16),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                                        child: Column(
                                          children: [
                                            MochiFacePortrait(item.$2, width: 34),
                                            const SizedBox(height: 5),
                                            Text(
                                              item.$1,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: useNight
                                                    ? const Color(0xFFC8D1E9)
                                                    : tokens.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                if (item.$1 != '没休息好') const SizedBox(width: 9),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    MochiCard(
                      glassNight: useNight,
                      forceDark: useNight,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '近七天醒来感受',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: titleInk,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              for (final d in const ['六', '日', '一', '二', '三', '四', '今'])
                                Column(
                                  children: [
                                    Container(
                                      width: 22,
                                      height: 4,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(4),
                                        gradient: LinearGradient(
                                          colors: d == '今'
                                              ? const <Color>[Color(0xFFFFCD73), Color(0x788861E6)]
                                              : const <Color>[Color(0xFFB497FF), Color(0x556C51D0)],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      d,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: d == '今'
                                            ? const Color(0xFFFFCE7B)
                                            : subInk,
                                        fontWeight: d == '今' ? FontWeight.w700 : FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '游客模式暂无已保存的晨记或夜间活动记录。完整七日感受、卧床时间补记与回顾联动将在后续任务接入。',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, height: 1.5, color: subInk),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                      decoration: BoxDecoration(
                        gradient: useNight
                            ? const LinearGradient(
                                colors: <Color>[Color(0xFF332939), Color(0xFF161C33)],
                              )
                            : const LinearGradient(
                                colors: <Color>[Color(0xFFFFF8E8), Color(0xFFF3ECFF)],
                              ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: useNight ? const Color(0x72FFD280) : const Color(0x55F4C66C),
                        ),
                      ),
                      child: Row(
                        children: [
                          MochiIcon(
                            MochiIconName.stars,
                            size: 24,
                            inkColor: useNight ? const Color(0xFFFFCD6A) : const Color(0xFF9C5306),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '煤球晚安小记',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: useNight ? const Color(0xFFFFCD6A) : const Color(0xFF9C5306),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '睡前放慢节奏，不必给自己打分。',
                                  style: TextStyle(fontSize: 12, color: subInk),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    MochiGoldPillButton(
                      label: '返回',
                      expand: true,
                      height: 46,
                      outlined: true,
                      onTap: onBack,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
