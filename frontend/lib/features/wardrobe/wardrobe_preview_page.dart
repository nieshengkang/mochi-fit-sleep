import 'package:material_ui/material_ui.dart';

import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/widgets/mochi_asset_image.dart';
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
  });

  final ThemeController themeController;
  final VoidCallback onBack;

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
    final current = _selected;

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
            tooltip: '返回',
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
          ),
          title: Text(
            '煤球装扮 · 5 / 6',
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
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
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
                      MochiAssetImage(
                        current.stageAsset,
                        width: 140,
                        height: 140,
                        semanticLabel: current.name,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        current.name,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: tokens.textPrimary,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        current.requiresTrophy
                            ? '未解锁 · 仅预览条件：${current.description}'
                            : current.description,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: tokens.textSecondary,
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
                    childAspectRatio: 0.9,
                  ),
                  itemBuilder: (context, index) {
                    final item = _kOutfitItems[index];
                    final selected = item.id == _selectedId;
                    return Semantics(
                      button: true,
                      selected: selected,
                      label: item.name,
                      child: Material(
                        color: selected ? tokens.amberSoft : tokens.cardBackground,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusMd),
                          side: BorderSide(
                            color: selected ? tokens.amber : tokens.cardBorder,
                          ),
                        ),
                        child: InkWell(
                          onTap: () => setState(() => _selectedId = item.id),
                          borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusMd),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: MochiAssetImage(item.thumbAsset),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  item.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                        color: tokens.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => showHonestBoundaryNotice(
                    context,
                    title: '游客试穿预览',
                    message: '游客可单选试穿已解锁装扮；保存当前穿戴需在后续版本登录后校验归属权。',
                  ),
                  child: const Text('保存当前装扮'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
