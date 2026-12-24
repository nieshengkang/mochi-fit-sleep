import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../../core/widgets/mochi_icons.dart';
import '../../core/widgets/mochi_surfaces.dart';
import '../theme/theme_mode_sheet.dart';

class _OutfitPreviewItem {
  const _OutfitPreviewItem({
    required this.id,
    required this.name,
    required this.thumbAsset,
    required this.stageAsset,
    required this.description,
    this.requiresTrophy = false,
  });

  final String id;
  final String name;
  final String thumbAsset;
  final String stageAsset;
  final String description;
  final bool requiresTrophy;
}

const List<_OutfitPreviewItem> _kOutfitItems = <_OutfitPreviewItem>[
  _OutfitPreviewItem(
    id: 'moon_collar',
    name: '发光弯月项圈',
    thumbAsset: 'assets/images/outfit_moon_collar.webp',
    stageAsset: 'assets/images/ip_master.webp',
    description: '煤球专属暖琥珀夜光项圈，夜间助眠时发出温柔微光。',
  ),
  _OutfitPreviewItem(
    id: 'amber_headband',
    name: '活力橙运动发带',
    thumbAsset: 'assets/images/outfit_amber_headband.webp',
    stageAsset: 'assets/images/ip_sport_warmup.webp',
    description: '柔雾植绒吸汗运动发带，轻快动起来。',
  ),
  _OutfitPreviewItem(
    id: 'moon_pillow',
    name: '发光弯月抱枕',
    thumbAsset: 'assets/images/outfit_moon_pillow.webp',
    stageAsset: 'assets/images/scene_sleep_pillow.webp',
    description: '软绵绵的暖光弯月抱枕，陪煤球一起准备休息。',
  ),
  _OutfitPreviewItem(
    id: 'cloud_cap',
    name: '云朵睡帽',
    thumbAsset: 'assets/images/outfit_cloud_cap_unlocked.webp',
    stageAsset: 'assets/images/ip_cloud_cap_unlocked.webp',
    description: '绒绒的云朵帽檐，给煤球一个晚安。',
  ),
  _OutfitPreviewItem(
    id: 'aurora_phones',
    name: '猫耳耳机',
    thumbAsset: 'assets/images/outfit_aurora_phones_unlocked.webp',
    stageAsset: 'assets/images/ip_aurora_phones_unlocked.webp',
    description: '戴上猫耳耳机，和煤球一起听雨。',
  ),
  _OutfitPreviewItem(
    id: 'star_trophy',
    name: '冠军星光奖杯',
    thumbAsset: 'assets/images/outfit_star_trophy.webp',
    stageAsset: 'assets/images/ip_sport_win.webp',
    description: '首次确认保存满 300 秒的有效运动或助眠记录后解锁。',
    requiresTrophy: true,
  ),
];

/// 09 Wardrobe guest try-on preview (A01, single-select only).
class WardrobePreviewPage extends StatefulWidget {
  const WardrobePreviewPage({
    super.key,
    required this.themeController,
    required this.onBack,
    this.authController,
    this.onRequestLogin,
  });

  final ThemeController themeController;
  final VoidCallback onBack;
  final AuthController? authController;
  final VoidCallback? onRequestLogin;

  @override
  State<WardrobePreviewPage> createState() => _WardrobePreviewPageState();
}

class _WardrobePreviewPageState extends State<WardrobePreviewPage> {
  String _selectedId = _kOutfitItems.first.id;

  _OutfitPreviewItem get _selected =>
      _kOutfitItems.firstWhere((e) => e.id == _selectedId);

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final current = _selected;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onBack();
      },
      child: Scaffold(
        backgroundColor: tokens.pageBackground,
        appBar: AppBar(
          backgroundColor: isDark ? const Color(0xFF121C36) : tokens.pageBackground,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            tooltip: '返回',
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          ),
          title: Text(
            '煤球装扮 · 5 / 6',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
            ),
          ),
          actions: [
            IconButton(
              tooltip: '主题模式',
              onPressed: () => showThemeModeSheet(context, widget.themeController),
              icon: MochiIcon(MochiIconName.dayNight, size: 21, inkColor: tokens.textPrimary),
            ),
          ],
        ),
        body: MochiPageBackdrop(
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(17, 10, 17, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MochiWarmCard(
                    padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                    child: Column(
                      children: [
                        Container(
                          width: 158,
                          height: 158,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: isDark
                                  ? const <Color>[
                                      Color(0x55FFE7A3),
                                      Color(0x28DFA557),
                                      Color(0x00A78784),
                                    ]
                                  : const <Color>[
                                      Color(0xAAFFDB89),
                                      Color(0x55FFE8AC),
                                      Color(0x00FFE8AC),
                                    ],
                              stops: const <double>[0.0, 0.56, 1.0],
                            ),
                          ),
                          child: MochiGlowMascot(
                            current.stageAsset,
                            width: 144,
                            height: 144,
                            semanticLabel: current.name,
                            haloStrength: 0.9,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              current.name,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: tokens.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: current.requiresTrophy
                                    ? (isDark ? const Color(0x22FBA747) : const Color(0xFFFFF0D7))
                                    : (isDark ? const Color(0x2132DDA6) : const Color(0xFFDBF7ED)),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                current.requiresTrophy ? '待解锁' : '已解锁',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: current.requiresTrophy
                                      ? (isDark ? const Color(0xFFFFCB80) : const Color(0xFFA1500A))
                                      : (isDark ? const Color(0xFF83EFCB) : const Color(0xFF067758)),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          current.requiresTrophy
                              ? '未解锁 · 仅预览条件：${current.description}'
                              : current.description,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.45,
                            color: isDark ? const Color(0xFFC7CEE4) : tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _kOutfitItems.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.84,
                    ),
                    itemBuilder: (context, index) {
                      final item = _kOutfitItems[index];
                      final selected = item.id == _selectedId;
                      return Semantics(
                        button: true,
                        selected: selected,
                        label: item.name,
                        child: MochiCard(
                          radius: 18,
                          selected: selected,
                          onTap: () => setState(() => _selectedId = item.id),
                          padding: const EdgeInsets.fromLTRB(6, 8, 6, 7),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Expanded(
                                child: MochiGlowMascot(
                                  item.thumbAsset,
                                  haloStrength: selected ? 0.9 : 0.45,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: selected && isDark
                                      ? const Color(0xFFFFCF76)
                                      : tokens.textPrimary,
                                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.requiresTrophy ? '待解锁' : (selected ? '试穿中' : '已解锁'),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: item.requiresTrophy
                                      ? (isDark ? const Color(0xFFFFCB80) : const Color(0xFFA1500A))
                                      : selected
                                          ? (isDark ? const Color(0xFFFFCF76) : tokens.amberText)
                                          : tokens.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  MochiGoldPillButton(
                    label: '保存当前装扮',
                    expand: true,
                    height: 50,
                    fontSize: 15,
                    onTap: () {
                      final isLoggedIn =
                          widget.authController?.state.isLoggedIn ?? false;
                      if (!isLoggedIn && widget.onRequestLogin != null) {
                        widget.onRequestLogin!();
                        return;
                      }
                      showHonestBoundaryNotice(
                        context,
                        title: isLoggedIn ? '装扮保存待同步接线' : '游客试穿预览',
                        message: isLoggedIn
                            ? '当前已登录；装扮穿戴保存接口（独立于记录保存开关校验归属权）将在 APP-12 接入。'
                            : '游客可单选试穿已解锁装扮；保存当前穿戴需登录后校验归属权。',
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
