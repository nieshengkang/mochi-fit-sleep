import 'package:material_ui/material_ui.dart';

import '../../core/audio/sleep_audio_controller.dart';
import '../../core/audio/sleep_audio_models.dart';
import '../../core/journal/journal_controller.dart';
import '../../core/journal/journal_models.dart';
import '../../core/sync/records_sync_controller.dart';
import '../../core/theme/mochi_theme.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../../core/widgets/mochi_icons.dart';
import '../../core/widgets/mochi_surfaces.dart';
import 'journal_seven_day_strip.dart';

/// 04 Sleep Overview (A01, B09, C01, C02, C07): starry night hero, live shared
/// mini-player card, 10-min stretch entry, and 7-day morning recap preview.
class SleepOverviewPage extends StatelessWidget {
  const SleepOverviewPage({
    super.key,
    required this.sleepAudioController,
    this.syncController,
    this.journalController,
    required this.onOpenSleepPlayer,
    required this.onStartStretchWorkout,
    required this.onOpenSleepReport,
    this.forceNightSurface = true,
  });

  final SleepAudioController sleepAudioController;
  final RecordsSyncController? syncController;
  final JournalController? journalController;
  final VoidCallback onOpenSleepPlayer;
  final VoidCallback onStartStretchWorkout;
  final VoidCallback onOpenSleepReport;
  final bool forceNightSurface;

  String _miniSubtitle(SleepAudioController controller) {
    final elapsed = BeijingDateTime.formatMmSs(controller.elapsedSeconds);
    switch (controller.state) {
      case SleepPlaybackState.idle:
        return '轻触选择播放时长';
      case SleepPlaybackState.loading:
        return '正在准备雨声…';
      case SleepPlaybackState.playing:
        return controller.buffering ? '缓冲中 · $elapsed' : '正在播放 · $elapsed';
      case SleepPlaybackState.paused:
        if (controller.pauseReason == SleepPauseReason.routeChanged) {
          return '耳机已断开 · $elapsed';
        }
        if (controller.pauseReason == SleepPauseReason.interrupted) {
          return '播放已中断 · $elapsed';
        }
        return '已暂停 · $elapsed';
      case SleepPlaybackState.failed:
        return controller.isRecoveryFailure
            ? '播放失败 · 点圆键重试 ($elapsed)'
            : '未能播放 · 点圆键重试';
      case SleepPlaybackState.ended:
        return controller.lastResult?.endHeadline ?? '已停止播放';
    }
  }

  void _handlePlayCircleTap(SleepAudioController controller) {
    if (controller.isLoading) {
      return;
    }
    if (controller.isPlaying || controller.isPaused) {
      // C02: Pause/resume in place on 04 without leaving the tab.
      controller.togglePlayPause();
      return;
    }
    // C01: Start fresh (or retry failed / replay ended) and open 07.
    controller.playOrResume();
    onOpenSleepPlayer();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final useNight = forceNightSurface || Theme.of(context).brightness == Brightness.dark;
    final pageBg = useNight ? const Color(0xFF0D1324) : tokens.pageBackground;
    final titleInk = useNight ? Colors.white : tokens.textPrimary;
    final subInk = useNight ? const Color(0xFFE0E5FA) : tokens.textSecondary;
    final cardTitleInk = useNight ? const Color(0xFFF6F7FF) : tokens.textPrimary;
    final cardSubInk = useNight ? const Color(0xFFB5C1DB) : tokens.textSecondary;

    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        sleepAudioController,
        ?syncController,
        ?journalController,
      ]),
      builder: (context, _) {
        final hasLiveSession = sleepAudioController.hasActiveSession &&
            !sleepAudioController.isEnded;
        final stretchLabel = hasLiveSession ? '拉伸 10 分钟' : '先拉伸 10 分钟';
        final homeSummary = syncController?.homeSummary;
        final todayKey = journalController?.todayDayKey;
        final pendingToday = todayKey == null
            ? null
            : journalController?.pendingForDay(todayKey);
        final todayJournal = (todayKey == null
                ? null
                : journalController?.displayForDay(todayKey)) ??
            (pendingToday == null ? homeSummary?.todayJournal : null);
        final pendingLabel = pendingToday?.cancelRequested == true
            ? '待核实删除'
            : '待同步';
        final journalHeadline = pendingToday != null
            ? '今天：${todayJournal?.moodLabel ?? '晨记移动中'} · $pendingLabel'
            : todayJournal != null
                ? (todayJournal.bedDurationMin != null
                    ? '今天：${todayJournal.moodLabel} · 卧床 ${formatJournalBedDurationChinese(todayJournal.bedDurationMin!)}'
                    : '今天：${todayJournal.moodLabel}')
                : '昨晚休息得怎么样？';
        final nightParts = <String>[];
        if ((homeSummary?.nightStretchSeconds ?? 0) > 0) {
          nightParts.add('睡前拉伸 ${homeSummary!.nightStretchMinutes} 分钟');
        }
        if ((homeSummary?.nightSleepSeconds ?? 0) > 0) {
          nightParts.add('助眠听雨 ${homeSummary!.nightSleepMinutes} 分钟');
        }
        final nightRecapSubtitle = nightParts.isNotEmpty
            ? '已确认回顾：${nightParts.join(' · ')}'
            : (todayJournal != null || pendingToday != null
                ? '昨晚暂无已确认的睡前拉伸或听雨记录'
                : '暂无保存记录 · 选个感受记下这一晚');
        final sevenDayPoints = journalController?.sevenDayPoints;
        return Scaffold(
      backgroundColor: pageBg,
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
                              Color(0x55080E22),
                              Color(0x00080E22),
                              Color(0x000D1324),
                              Color(0xFF0D1324),
                            ]
                          : <Color>[
                              const Color(0x30FFFFFF),
                              const Color(0x00FFFFFF),
                              pageBg.withValues(alpha: 0.72),
                              pageBg,
                            ],
                      stops: const <double>[0.0, 0.28, 0.62, 0.99],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(17, 16, 17, 104),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '安心好眠',
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                            color: titleInk,
                            shadows: useNight
                                ? const <Shadow>[
                                    Shadow(color: Color(0xFF0D1324), blurRadius: 10),
                                  ]
                                : null,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '今晚好好休息 · 睡前放慢呼吸',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: subInk,
                            shadows: useNight
                                ? const <Shadow>[
                                    Shadow(color: Color(0xCC0D1324), blurRadius: 8),
                                  ]
                                : null,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: 24,
                          height: 3.2,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFD181),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 126),
                  MochiCard(
                    glassNight: useNight,
                    onTap: onOpenSleepPlayer,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 50,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: useNight
                                ? const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: <Color>[Color(0xFF44384A), Color(0xFF1A2439)],
                                  )
                                : const LinearGradient(
                                    colors: <Color>[Color(0xFFF3EEFF), Color(0xFFE7DCFF)],
                                  ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: useNight ? const Color(0x46FFE7BD) : const Color(0x338964F4),
                            ),
                          ),
                          child: MochiIcon(
                            MochiIconName.moon,
                            size: 24,
                            inkColor: useNight ? const Color(0xFFFFCE76) : const Color(0xFF7C3AED),
                            honeyColor: const Color(0xFFFFCF76),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${sleepAudioController.trackSpec.title} · ${sleepAudioController.selectedMinutes} 分钟',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: cardTitleInk,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _miniSubtitle(sleepAudioController),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: cardSubInk),
                              ),
                              const SizedBox(height: 7),
                              _SleepMiniWaveform(
                                useNight: useNight,
                                progressRatio: sleepAudioController.progressRatio,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Semantics(
                          button: true,
                          enabled: !sleepAudioController.isLoading,
                          label: sleepAudioController.isPlaying
                              ? '暂停雨声'
                              : (sleepAudioController.isPaused ? '继续雨声' : '播放雨声'),
                          child: GestureDetector(
                            onTap: sleepAudioController.isLoading
                                ? null
                                : () => _handlePlayCircleTap(sleepAudioController),
                            child: Opacity(
                              opacity: sleepAudioController.isLoading ? 0.65 : 1.0,
                              child: Container(
                                width: 44,
                                height: 44,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: <Color>[Color(0xFFFFE5A6), Color(0xFFFFAE28)],
                                  ),
                                  boxShadow: <BoxShadow>[
                                    BoxShadow(
                                      color: Color(0x55FFAB25),
                                      blurRadius: 16,
                                    ),
                                  ],
                                ),
                                child: sleepAudioController.isLoading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: Color(0xFF593314),
                                        ),
                                      )
                                    : Icon(
                                        sleepAudioController.isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        size: 26,
                                        color: const Color(0xFF593314),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  MochiCard(
                    glassNight: useNight,
                    onTap: onStartStretchWorkout,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    child: Row(
                      children: [
                        MochiGlowMascot(
                          'assets/images/workout_stretch.webp',
                          width: 48,
                          height: 48,
                          forceDark: useNight,
                          haloStrength: 0.7,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                stretchLabel,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: cardTitleInk,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '留足空间，感到不适就停下',
                                style: TextStyle(fontSize: 12, color: cardSubInk),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: useNight ? const Color(0xFF99AACA) : tokens.textTertiary,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  MochiCard(
                    glassNight: useNight,
                    onTap: () {
                      if (todayKey != null) journalController?.selectWakeDay(todayKey);
                      onOpenSleepReport();
                    },
                    padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            MochiIcon(
                              MochiIconName.moon,
                              size: 18,
                              inkColor: useNight ? const Color(0xFFE1E7FF) : const Color(0xFF302C32),
                              irisColor: useNight ? const Color(0xFFB399F3) : const Color(0xFFC8B7FA),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '昨晚记录',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: cardTitleInk,
                                ),
                              ),
                            ),
                            Text(
                              '查看晨记 ›',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: useNight ? const Color(0xFFFFCF76) : tokens.amberText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          journalHeadline,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: cardTitleInk,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          nightRecapSubtitle,
                          style: TextStyle(fontSize: 12, color: cardSubInk),
                        ),
                        const SizedBox(height: 14),
                        if (sevenDayPoints != null)
                          JournalSevenDayStrip(
                            points: sevenDayPoints,
                            pendingDays: {
                              for (final op in journalController!.pendingWrites) op.displayDay,
                            },
                            useNight: useNight,
                          )
                        else ...[
                          SizedBox(
                            height: 36,
                            child: CustomPaint(
                              painter: _NightBaselineWavePainter(useNight: useNight),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              for (final label in const ['六', '日', '一', '二', '三', '四', '今'])
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: label == '今' ? FontWeight.w700 : FontWeight.w500,
                                    color: label == '今'
                                        ? (useNight ? const Color(0xFFFFCE7B) : tokens.amberText)
                                        : (useNight ? const Color(0xFFC3CCE3) : tokens.textSecondary),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          '近七天醒来感受',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            color: useNight ? const Color(0xFF99AACA) : tokens.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
        );
      },
    );
  }
}

class _SleepMiniWaveform extends StatelessWidget {
  const _SleepMiniWaveform({
    required this.useNight,
    required this.progressRatio,
  });

  final bool useNight;
  final double progressRatio;

  static const List<double> _heights = <double>[
    5, 9, 13, 8, 11, 15, 7, 10, 14, 9, 12,
    8, 13, 10, 6, 11, 14, 9, 7, 12, 10, 8,
    13, 9, 6, 10, 8, 5, 7, 4,
  ];

  @override
  Widget build(BuildContext context) {
    final activeColor = useNight ? const Color(0xFFFFCF7D) : const Color(0xFFF59E0B);
    final idleColor = useNight ? const Color(0xFF59607A) : const Color(0xFFD1D5DB);
    final litCount = (progressRatio * _heights.length).round().clamp(0, _heights.length);
    return SizedBox(
      height: 16,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (int i = 0; i < _heights.length; i++)
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 2.8,
                  height: _heights[i],
                  decoration: BoxDecoration(
                    color: i < litCount ? activeColor : idleColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NightBaselineWavePainter extends CustomPainter {
  const _NightBaselineWavePainter({required this.useNight});

  final bool useNight;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * 0.62;
    final linePaint = Paint()
      ..color = useNight ? const Color(0x45B295FF) : const Color(0x558964F4)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    const dashWidth = 6.0;
    const dashSpace = 5.0;
    double x = 8;
    while (x < size.width - 8) {
      canvas.drawLine(Offset(x, y), Offset((x + dashWidth).clamp(0, size.width - 8), y), linePaint);
      x += dashWidth + dashSpace;
    }

    final dotPaint = Paint()
      ..color = useNight ? const Color(0x88FFCE7B) : const Color(0x888964F4);
    for (int i = 0; i < 7; i++) {
      final cx = size.width * (i + 0.5) / 7;
      canvas.drawCircle(Offset(cx, y), i == 6 ? 3.8 : 2.6, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _NightBaselineWavePainter oldDelegate) =>
      oldDelegate.useNight != useNight;
}
