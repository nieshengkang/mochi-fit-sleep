import 'package:material_ui/material_ui.dart';

import '../../core/audio/sleep_audio_controller.dart';
import '../../core/audio/sleep_audio_models.dart';
import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../../core/widgets/mochi_icons.dart';
import '../../core/widgets/mochi_surfaces.dart';
import '../theme/theme_mode_sheet.dart';

/// 07 Sleep Player screen implementing PRD §07, C01-C08, and fail-closed Q01 copy.
class SleepPlayerPage extends StatelessWidget {
  const SleepPlayerPage({
    super.key,
    required this.controller,
    required this.themeController,
    required this.returnOriginLabel,
    required this.onBack,
    this.forceNightSurface = true,
  });

  final SleepAudioController controller;
  final ThemeController themeController;
  final String returnOriginLabel;
  final VoidCallback onBack;
  final bool forceNightSurface;

  static const List<double> _waveHeights = <double>[
    6, 12, 18, 10, 15, 22, 12, 16, 20, 14, 18,
    11, 19, 14, 8, 15, 21, 13, 10, 17, 14, 11,
    18, 12, 9, 14, 11, 7, 10, 6,
  ];

  Future<void> _handleTierTap(BuildContext context, int minutes) async {
    if (controller.isLoading) {
      return;
    }
    if (!controller.requiresConfirmToChangeTimer) {
      controller.selectTimerMinutesDirect(minutes);
      return;
    }
    if (minutes == controller.selectedMinutes) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('要先结束这段播放吗？'),
          content: Text(
            '当前已播放 ${BeijingDateTime.formatMmSs(controller.elapsedSeconds)}，切换为 $minutes 分钟将先按已播时长结束这段播放，并回到待播状态。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('保持当前定时'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text('停止并选 $minutes 分钟'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await controller.confirmChangeTimerMinutes(minutes);
    }
  }

  String _primaryButtonLabel() {
    switch (controller.state) {
      case SleepPlaybackState.idle:
        return '播放';
      case SleepPlaybackState.loading:
        return '加载中';
      case SleepPlaybackState.playing:
        return '暂停';
      case SleepPlaybackState.paused:
        return '继续播放';
      case SleepPlaybackState.failed:
        return '重试';
      case SleepPlaybackState.ended:
        return '重新播放';
    }
  }

  IconData _primaryButtonIcon() {
    switch (controller.state) {
      case SleepPlaybackState.playing:
        return Icons.pause_rounded;
      case SleepPlaybackState.failed:
        return Icons.refresh_rounded;
      case SleepPlaybackState.ended:
        return Icons.replay_rounded;
      case SleepPlaybackState.idle:
      case SleepPlaybackState.loading:
      case SleepPlaybackState.paused:
        return Icons.play_arrow_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final useNight = forceNightSurface || Theme.of(context).brightness == Brightness.dark;
    final pageBg = useNight ? const Color(0xFF0D1324) : tokens.pageBackground;
    final titleInk = useNight ? Colors.white : tokens.textPrimary;
    final subInk = useNight ? const Color(0xFFB5C1DB) : tokens.textSecondary;
    final amberInk = useNight ? const Color(0xFFFFCF76) : tokens.amberText;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBack();
      },
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final elapsedText = BeijingDateTime.formatMmSs(controller.elapsedSeconds);
          final totalText = BeijingDateTime.formatMmSs(controller.totalSeconds);
          final remainingText = BeijingDateTime.formatMmSs(controller.remainingSeconds);
          final litBars = (controller.progressRatio * _waveHeights.length).round().clamp(0, _waveHeights.length);
          final canStop = controller.state == SleepPlaybackState.playing ||
              controller.state == SleepPlaybackState.paused ||
              (controller.state == SleepPlaybackState.failed && controller.isRecoveryFailure);

          return Scaffold(
            backgroundColor: pageBg,
            extendBodyBehindAppBar: true,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              foregroundColor: titleInk,
              leading: IconButton(
                tooltip: '返回$returnOriginLabel',
                onPressed: onBack,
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
                  height: 360,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const MochiAssetImage(
                        'assets/images/scene_sleep_pillow.webp',
                        fit: BoxFit.cover,
                        semanticLabel: '煤球抱着月亮的助眠星空场景',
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
                    padding: const EdgeInsets.fromLTRB(17, 118, 17, 28),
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
                                controller.trackSpec.title,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: titleInk,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                controller.statusLabel,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: controller.isFailed
                                      ? const Color(0xFFFF8F8F)
                                      : (controller.isPlaying ? amberInk : subInk),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 10,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    '$elapsedText / $totalText',
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                      color: titleInk,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: useNight
                                          ? const Color(0x38253050)
                                          : tokens.cardMutedBackground,
                                      borderRadius: BorderRadius.circular(99),
                                      border: Border.all(
                                        color: useNight
                                            ? const Color(0x28AFC0EC)
                                            : tokens.dividerColor,
                                      ),
                                    ),
                                    child: Text(
                                      '剩余 $remainingText',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                        color: subInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Semantics(
                                label: '播放进度 $elapsedText，共 $totalText',
                                child: SizedBox(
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
                                                color: i < litBars
                                                    ? const Color(0xFFFFCF7D)
                                                    : (useNight
                                                        ? const Color(0xFF59607A)
                                                        : const Color(0xFFD1D5DB)),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              Wrap(
                                spacing: 9,
                                runSpacing: 8,
                                alignment: WrapAlignment.center,
                                children: [
                                  for (final minutes in kSleepTimerOptionsMinutes)
                                    ChoiceChip(
                                      label: Text('$minutes 分钟'),
                                      selected: controller.selectedMinutes == minutes,
                                      selectedColor: useNight
                                          ? const Color(0x38FFCF76)
                                          : tokens.amberSoft,
                                      backgroundColor: useNight
                                          ? const Color(0x50253050)
                                          : tokens.cardMutedBackground,
                                      disabledColor: useNight
                                          ? const Color(0x28253050)
                                          : tokens.cardMutedBackground,
                                      labelStyle: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: controller.selectedMinutes == minutes
                                            ? amberInk
                                            : subInk,
                                      ),
                                      side: BorderSide(
                                        color: controller.selectedMinutes == minutes
                                            ? const Color(0xFFFFBE51)
                                            : (useNight
                                                ? const Color(0x28AFC0EC)
                                                : tokens.dividerColor),
                                      ),
                                      onSelected: controller.isLoading
                                          ? null
                                          : (_) => _handleTierTap(context, minutes),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 22),
                              Semantics(
                                button: true,
                                enabled: !controller.isLoading,
                                label: _primaryButtonLabel(),
                                child: GestureDetector(
                                  onTap: controller.isLoading
                                      ? null
                                      : controller.togglePlayPause,
                                  child: Opacity(
                                    opacity: controller.isLoading ? 0.65 : 1.0,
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
                                      child: controller.isLoading
                                          ? const SizedBox(
                                              width: 28,
                                              height: 28,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 3,
                                                color: Color(0xFF593314),
                                              ),
                                            )
                                          : Icon(
                                              _primaryButtonIcon(),
                                              size: 40,
                                              color: const Color(0xFF593314),
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _primaryButtonLabel(),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: amberInk,
                                ),
                              ),
                              if (controller.isLoading) ...[
                                const SizedBox(height: 12),
                                TextButton(
                                  onPressed: controller.cancelLoading,
                                  child: Text(
                                    '取消加载',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: subInk,
                                    ),
                                  ),
                                ),
                              ] else if (canStop) ...[
                                const SizedBox(height: 12),
                                TextButton.icon(
                                  onPressed: controller.stop,
                                  icon: Icon(Icons.stop_rounded, size: 18, color: subInk),
                                  label: Text(
                                    '停止',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: subInk,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Text(
                                controller.saveNoticeText,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.45,
                                  color: subInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        MochiCard(
                          glassNight: useNight,
                          forceDark: useNight,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '播放说明',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: titleInk,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                controller.trackSpec.isTestPlaceholder
                                    ? '当前为本地合成测试音轨（非正式商用音源），末 15 秒轻柔渐弱并静默结束；波形仅展示进度，不支持拖动跳播。'
                                    : '末 15 秒轻柔渐弱并静默结束；波形仅展示进度，不支持拖动跳播。',
                                style: TextStyle(fontSize: 11.5, height: 1.5, color: subInk),
                              ),
                              if (!controller.isBackgroundPromiseEnabled) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '锁屏与后台连续播放尚待 iOS / Android 真机实测验证（Q01）。',
                                  style: TextStyle(fontSize: 11.5, height: 1.45, color: amberInk),
                                ),
                              ],
                              if (controller.notificationsDenied) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '通知权限未开启，锁屏控制与后台保活可能受限。',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.45,
                                    color: const Color(0xFFFFB27D),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        MochiGoldPillButton(
                          label: '返回$returnOriginLabel',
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
          );
        },
      ),
    );
  }
}
