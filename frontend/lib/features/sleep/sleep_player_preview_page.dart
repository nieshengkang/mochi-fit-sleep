import 'package:material_ui/material_ui.dart';

import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../../core/widgets/mochi_icons.dart';
import '../../core/widgets/mochi_surfaces.dart';
import '../theme/theme_mode_sheet.dart';

/// 07 Sleep Player guest shell route (B09 navigation target from 02, 04, 06).
/// Real audio synthesis & playback belong to APP-08.
class SleepPlayerPreviewPage extends StatefulWidget {
  const SleepPlayerPreviewPage({
    super.key,
    required this.themeController,
    required this.returnOriginLabel,
    required this.onBack,
    this.forceNightSurface = true,
  });

  final ThemeController themeController;
  final String returnOriginLabel;
  final VoidCallback onBack;
  final bool forceNightSurface;

  @override
  State<SleepPlayerPreviewPage> createState() => _SleepPlayerPreviewPageState();
}

class _SleepPlayerPreviewPageState extends State<SleepPlayerPreviewPage> {
  int _selectedMinutes = 30;

  static const List<double> _waveHeights = <double>[
    6, 12, 18, 10, 15, 22, 12, 16, 20, 14, 18,
    11, 19, 14, 8, 15, 21, 13, 10, 17, 14, 11,
    18, 12, 9, 14, 11, 7, 10, 6,
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final useNight = widget.forceNightSurface || Theme.of(context).brightness == Brightness.dark;
    final pageBg = useNight ? const Color(0xFF0D1324) : tokens.pageBackground;
    final titleInk = useNight ? Colors.white : tokens.textPrimary;
    final subInk = useNight ? const Color(0xFFB5C1DB) : tokens.textSecondary;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onBack();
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
            tooltip: '返回${widget.returnOriginLabel}',
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          ),
          title: Text(
            '助眠播放器',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: titleInk,
            ),
          ),
          actions: [
            IconButton(
              tooltip: '主题模式',
              onPressed: () => showThemeModeSheet(context, widget.themeController),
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
              height: 360,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const MochiAssetImage(
                    'assets/images/scene_sleep_pillow.webp',
                    fit: BoxFit.cover,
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
                                Color(0xFF0D1324),
                              ]
                            : <Color>[
                                const Color(0x40FFFFFF),
                                const Color(0x00FFFFFF),
                                pageBg,
                              ],
                        stops: const <double>[0.0, 0.45, 0.99],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(17, 130, 17, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MochiCard(
                      glassNight: useNight,
                      forceDark: useNight,
                      padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
                      child: Column(
                        children: [
                          Text(
                            '雨声与猫呼噜',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: titleInk,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '定时档位：$_selectedMinutes 分钟（音频播放器引擎待 APP-08 接入）',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12.5, color: subInk),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            height: 24,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                for (int i = 0; i < _waveHeights.length; i++)
                                  Expanded(
                                    child: Center(
                                      child: Container(
                                        width: 3,
                                        height: _waveHeights[i],
                                        decoration: BoxDecoration(
                                          color: i < 11
                                              ? const Color(0xFFFFCF7D)
                                              : (useNight ? const Color(0xFF59607A) : const Color(0xFFD1D5DB)),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 9,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              for (final minutes in const [15, 30, 60])
                                ChoiceChip(
                                  label: Text('$minutes 分钟'),
                                  selected: _selectedMinutes == minutes,
                                  selectedColor: useNight
                                      ? const Color(0x38FFCF76)
                                      : tokens.amberSoft,
                                  backgroundColor: useNight
                                      ? const Color(0x50253050)
                                      : tokens.cardMutedBackground,
                                  labelStyle: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: _selectedMinutes == minutes
                                        ? (useNight ? const Color(0xFFFFCF76) : tokens.amberText)
                                        : subInk,
                                  ),
                                  side: BorderSide(
                                    color: _selectedMinutes == minutes
                                        ? const Color(0xFFFFBE51)
                                        : (useNight ? const Color(0x28AFC0EC) : tokens.dividerColor),
                                  ),
                                  onSelected: (_) => setState(() => _selectedMinutes = minutes),
                                ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          GestureDetector(
                            onTap: () => showHonestBoundaryNotice(
                              context,
                              title: '真实音频引擎待接入',
                              message:
                                  '当前为 APP-07 路由与界面占位，真实音频起播、末 15 秒渐弱与锁屏验证将在 APP-08 实现。',
                            ),
                            child: Container(
                              width: 72,
                              height: 72,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: <Color>[Color(0xFFFFE5A6), Color(0xFFFFAE28)],
                                ),
                                boxShadow: <BoxShadow>[
                                  BoxShadow(color: Color(0x66FFAB25), blurRadius: 22),
                                ],
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                size: 40,
                                color: Color(0xFF593314),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '试播（待接入音频）',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: useNight ? const Color(0xFFFFCF76) : tokens.amberText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    MochiGoldPillButton(
                      label: '返回${widget.returnOriginLabel}',
                      expand: true,
                      height: 46,
                      outlined: true,
                      onTap: widget.onBack,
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
