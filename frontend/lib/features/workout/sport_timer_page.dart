import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/audio/sleep_audio_controller.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/sync/records_sync_controller.dart';
import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../../core/widgets/mochi_icons.dart';
import '../../core/widgets/mochi_surfaces.dart';
import '../theme/theme_mode_sheet.dart';
import 'workout_controller.dart';
import 'workout_models.dart';

/// 06 Sport Timer & Result screen (PRD §06, B01-B04, B07-B10, E07, E10).
class SportTimerPage extends StatefulWidget {
  const SportTimerPage({
    super.key,
    required this.workoutController,
    required this.themeController,
    required this.onExitToOrigin,
    required this.onOpenSleepPlayerFromOrigin,
    this.sleepAudioController,
    this.authController,
    this.syncController,
    this.onRequestLoginForResult,
    this.tickInterval = const Duration(milliseconds: 250),
  });

  final WorkoutController workoutController;
  final ThemeController themeController;
  final ValueChanged<WorkoutOrigin> onExitToOrigin;
  final ValueChanged<WorkoutOrigin> onOpenSleepPlayerFromOrigin;
  final SleepAudioController? sleepAudioController;
  final AuthController? authController;
  final RecordsSyncController? syncController;
  final Future<bool> Function()? onRequestLoginForResult;
  final Duration tickInterval;

  @override
  State<SportTimerPage> createState() => _SportTimerPageState();
}

class _SportTimerPageState extends State<SportTimerPage>
    with SingleTickerProviderStateMixin {
  Timer? _ticker;
  late final AnimationController _mascotController;
  bool _dialogOpen = false;
  bool _recoveryScheduled = false;
  bool _resultSaveBusy = false;
  String? _resultFeedbackMessage;
  bool _resultFeedbackIsError = false;
  String? _lastFeedbackResultId;

  @override
  void initState() {
    super.initState();
    _mascotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _ticker = Timer.periodic(widget.tickInterval, (_) {
      widget.workoutController.syncTick();
    });
    _maybeScheduleRecoveryPrompt();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMascotAnimation();
  }

  void _syncMascotAnimation() {
    final session = widget.workoutController.activeSession;
    final shouldAnimate = session != null &&
        session.running &&
        !MediaQuery.disableAnimationsOf(context);
    if (shouldAnimate) {
      if (!_mascotController.isAnimating) {
        _mascotController.repeat(reverse: true);
      }
    } else if (_mascotController.isAnimating) {
      _mascotController.stop();
    }
  }

  @override
  void didUpdateWidget(covariant SportTimerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _maybeScheduleRecoveryPrompt();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _mascotController.dispose();
    super.dispose();
  }

  void _maybeScheduleRecoveryPrompt() {
    if (_recoveryScheduled ||
        _dialogOpen ||
        !widget.workoutController.pendingRecoveryPrompt) {
      return;
    }
    _recoveryScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _recoveryScheduled = false;
      if (!mounted || _dialogOpen || !widget.workoutController.pendingRecoveryPrompt) {
        return;
      }
      _openLeaveConfirmDialog(recovering: true);
    });
  }

  Future<void> _openLeaveConfirmDialog({required bool recovering}) async {
    final session = widget.workoutController.activeSession;
    if (session == null || _dialogOpen) {
      return;
    }
    _dialogOpen = true;
    final wasRunning = !recovering && session.running;
    if (session.running) {
      widget.workoutController.pause();
      // A pause racing the last timer tick may already have settled it.
      if (!widget.workoutController.hasActiveWorkout) {
        _dialogOpen = false;
        return;
      }
    }

    final action = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        final elapsedSec = widget.workoutController.currentElapsedSeconds();
        final qualified = elapsedSec >= kMinValidWorkoutSeconds;
        return AlertDialog(
          title: Text(recovering ? '继续上次的运动？' : '现在结束运动？'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MochiAssetImage(
                'assets/images/ip_sport_remind.webp',
                width: 84,
                height: 84,
              ),
              const SizedBox(height: 10),
              Text(
                '${session.spec.name} · 已计时 ${BeijingDateTime.formatMmSs(elapsedSec)}\n'
                '${qualified ? '本次已满 5 分钟，可查看有效结果' : '每次计时满 5 分钟可打卡'}',
                textAlign: TextAlign.center,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('end'),
              child: const Text('结束并查看结果'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('continue'),
              child: const Text('继续训练'),
            ),
          ],
        );
      },
    );

    _dialogOpen = false;
    if (!mounted ||
        widget.workoutController.activeSession?.sessionId != session.sessionId) {
      return;
    }

    if (action == 'end') {
      widget.workoutController.finish();
    } else if (action == 'continue') {
      widget.workoutController.resume();
    } else {
      widget.workoutController.markRecoveryPromptHandled();
      if (wasRunning && widget.workoutController.hasActiveWorkout) {
        widget.workoutController.resume();
      }
    }
  }

  void _handleBackNavigation() {
    if (widget.workoutController.hasActiveWorkout) {
      _openLeaveConfirmDialog(recovering: false);
      return;
    }
    final result = widget.workoutController.lastResult;
    final origin = result?.origin ?? WorkoutOrigin.sport;
    widget.workoutController.clearLastResult();
    widget.onExitToOrigin(origin);
  }

  void _handleShortTapHint() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('长按 1.5 秒结束，或点返回确认'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  Future<void> _handleResultSaveAction(WorkoutResult result) async {
    if (_resultSaveBusy || !widget.workoutController.canSaveResult(result)) return;
    final auth = widget.authController;
    final sync = widget.syncController;
    if (auth == null || sync == null) {
      showHonestBoundaryNotice(
        context,
        title: '保存服务暂不可用',
        message: '当前页面未接入同步服务，无法保存本次记录。',
      );
      return;
    }

    var isLoggedIn = auth.state.isLoggedIn;
    var cameFromLogin = false;
    if (!isLoggedIn) {
      if (widget.onRequestLoginForResult == null) {
        return;
      }
      final loggedIn = await widget.onRequestLoginForResult!();
      if (!mounted || !loggedIn) {
        return;
      }
      isLoggedIn = auth.state.isLoggedIn;
      cameFromLogin = true;
    }
    if (!isLoggedIn || !widget.workoutController.canSaveResult(result)) return;
    final accountId = auth.state.accountId;

    // D2: If user logged in (or already logged in) with saveEnabled == false,
    // ask explicitly before enabling save and uploading ONLY this single workout.
    if (!auth.state.saveEnabled) {
      final confirmEnable = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('开启保存并记录本次运动？'),
          content: const Text(
            '新账号默认关闭个人记录保存。开启后仅保存当前这一条有效运动（≥ 5 分钟），'
            '不会追溯上传更早的游客体验记录。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('暂不开启'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('开启并保存本次'),
            ),
          ],
        ),
      );
      if (confirmEnable != true || !mounted ||
          auth.state.accountId != accountId ||
          !widget.workoutController.canSaveResult(result)) {
        return;
      }
      final consentOut = await auth.updateSaveConsent(saveEnabled: true);
      if (!mounted) return;
      if (!consentOut.ok) {
        setState(() {
          _lastFeedbackResultId = result.sessionId;
          _resultFeedbackMessage = consentOut.message ?? '开启个人记录保存失败，请稍后重试。';
          _resultFeedbackIsError = true;
        });
        return;
      }
    }

    if (auth.state.accountId != accountId ||
        !widget.workoutController.canSaveResult(result)) {
      return;
    }
    final useA03 = cameFromLogin || !result.saveEligibleAtStart;
    setState(() {
      _resultSaveBusy = true;
      _lastFeedbackResultId = result.sessionId;
      _resultFeedbackMessage = null;
    });
    final outcome = await sync.submitWorkoutResult(
      result,
      useA03Exception: useA03,
    );
    if (!mounted) return;
    setState(() {
      _resultSaveBusy = false;
      _lastFeedbackResultId = result.sessionId;
      _resultFeedbackMessage = outcome.message ??
          (outcome.ok ? '本次记录已确认保存。' : '未能立即保存，请稍后重试。');
      _resultFeedbackIsError = !outcome.ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    final mergedListenable = Listenable.merge(<Listenable>[
      widget.workoutController,
      if (widget.authController != null) widget.authController!,
      if (widget.syncController != null) widget.syncController!,
    ]);
    return AnimatedBuilder(
      animation: mergedListenable,
      builder: (context, _) {
        _syncMascotAnimation();
        _maybeScheduleRecoveryPrompt();
        final session = widget.workoutController.activeSession;
        final result = widget.workoutController.lastResult;
        final tokens = MochiThemeTokens.of(context);
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              _handleBackNavigation();
            }
          },
          child: Scaffold(
            backgroundColor: tokens.pageBackground,
            appBar: AppBar(
              backgroundColor: isDark ? const Color(0xFF121C36) : tokens.pageBackground,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              leading: IconButton(
                tooltip: '返回',
                onPressed: _handleBackNavigation,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              ),
              title: Text(
                session != null
                    ? '${session.spec.name} · ${session.running ? '进行中' : '已暂停'}'
                    : '本次运动',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              actions: [
                if (session != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 2),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0x20FFBF54) : const Color(0xFFFFF2DA),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: isDark ? const Color(0x33FFCC76) : const Color(0x40F4C66C),
                          ),
                        ),
                        child: Text(
                          '纯计时',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isDark ? const Color(0xFFFFCF76) : tokens.amberText,
                          ),
                        ),
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: '主题模式',
                  onPressed: () =>
                      showThemeModeSheet(context, widget.themeController),
                  icon: MochiIcon(
                    MochiIconName.dayNight,
                    size: 21,
                    inkColor: tokens.textPrimary,
                  ),
                ),
              ],
            ),
            body: MochiPageBackdrop(
              child: SafeArea(
                top: false,
                child: session != null
                    ? _ActiveTimerBody(
                        session: session,
                        controller: widget.workoutController,
                        sleepAudioController: widget.sleepAudioController,
                        mascotAnimation: _mascotController,
                        onToggleRun: () {
                          if (session.running) {
                            widget.workoutController.pause();
                          } else {
                            widget.workoutController.resume();
                          }
                        },
                        onHoldEnded: widget.workoutController.finish,
                        onShortTapHint: _handleShortTapHint,
                        onAccessibleEndConfirm: () =>
                            _openLeaveConfirmDialog(recovering: false),
                      )
                    : result != null
                        ? _WorkoutResultBody(
                            result: result,
                            canSave: widget.workoutController.canSaveResult(result),
                            isLoggedIn:
                                widget.authController?.state.isLoggedIn ?? false,
                            saveEnabled:
                                widget.authController?.state.saveEnabled ?? false,
                            confirmed: widget.syncController
                                    ?.isWorkoutConfirmed(result.sessionId) ??
                                false,
                            pending: widget.syncController
                                    ?.isWorkoutPending(result.sessionId) ??
                                false,
                            a03Blocked: widget.syncController
                                    ?.isWorkoutA03Blocked(result.sessionId) ??
                                false,
                            busy: _resultSaveBusy,
                            feedbackMessage: _lastFeedbackResultId == result.sessionId
                                ? _resultFeedbackMessage
                                : null,
                            feedbackIsError: _resultFeedbackIsError,
                            onTapLoginSave: () => _handleResultSaveAction(result),
                            onTapRain: () {
                              final origin = result.origin;
                              widget.workoutController.clearLastResult();
                              widget.onOpenSleepPlayerFromOrigin(origin);
                            },
                            onTapBack: () {
                              final origin = result.origin;
                              widget.workoutController.clearLastResult();
                              widget.onExitToOrigin(origin);
                            },
                          )
                        : Center(
                            child: MochiGoldPillButton(
                              label: '返回运动',
                              onTap: () => widget.onExitToOrigin(WorkoutOrigin.sport),
                            ),
                          ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ActiveTimerBody extends StatelessWidget {
  const _ActiveTimerBody({
    required this.session,
    required this.controller,
    this.sleepAudioController,
    required this.mascotAnimation,
    required this.onToggleRun,
    required this.onHoldEnded,
    required this.onShortTapHint,
    required this.onAccessibleEndConfirm,
  });

  final ActiveWorkoutSession session;
  final WorkoutController controller;
  final SleepAudioController? sleepAudioController;
  final Animation<double> mascotAnimation;
  final VoidCallback onToggleRun;
  final VoidCallback onHoldEnded;
  final VoidCallback onShortTapHint;
  final VoidCallback onAccessibleEndConfirm;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final elapsedSec = controller.currentElapsedSeconds();
    final remainingSec = controller.currentRemainingSeconds();
    final progress = controller.currentProgressRatio().clamp(0.0, 1.0);
    final cue = controller.currentCue();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;

    final Widget animatedMascot = AnimatedBuilder(
      animation: mascotAnimation,
      builder: (context, child) {
        if (!session.running || reduceMotion) {
          return child!;
        }
        final offset = session.spec.usesBounceAnimation
            ? -8.0 * math.sin(mascotAnimation.value * math.pi)
            : -4.0 * math.sin(mascotAnimation.value * math.pi);
        return Transform.translate(
          offset: Offset(0, offset),
          child: child,
        );
      },
      child: MochiGlowMascot(
        session.spec.timerAssetPath,
        width: 146,
        height: 148,
        semanticLabel: '陪你${session.spec.name}的煤球',
      ),
    );

    final Widget linearProgressBar = Container(
      height: 6,
      decoration: BoxDecoration(
        color: tokens.trackColor,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: progress <= 0 ? 0.02 : progress,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? const <Color>[Color(0xFF43DCAD), Color(0xFFFFCC65)]
                    : const <Color>[Color(0xFF14C789), Color(0xFFFFBC28)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(17, 10, 17, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MochiWarmCard(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 290 || textScale > 1.25;
                final leftBlock = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '剩余时间',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      BeijingDateTime.formatMmSs(remainingSec),
                      style: TextStyle(
                        fontSize: compact ? 38 : 44,
                        height: 1.08,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    linearProgressBar,
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF493549) : const Color(0xFFFFDE8B),
                        borderRadius: BorderRadius.circular(99),
                        border: isDark ? Border.all(color: const Color(0x50E9AE5E)) : null,
                      ),
                      child: Text(
                        cue,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isDark ? const Color(0xFFFFE5A7) : const Color(0xFF994901),
                        ),
                      ),
                    ),
                  ],
                );

                if (compact) {
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        leftBlock,
                        const SizedBox(height: 12),
                        Center(child: animatedMascot),
                      ],
                    ),
                  );
                }

                return ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 174),
                  child: Stack(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 18, 148, 18),
                        child: leftBlock,
                      ),
                      Positioned(
                        right: 4,
                        bottom: 2,
                        child: animatedMascot,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (sleepAudioController != null)
            AnimatedBuilder(
              animation: sleepAudioController!,
              builder: (context, _) {
                final audio = sleepAudioController!;
                if (!audio.hasActiveSession || audio.isEnded) {
                  return const SizedBox.shrink();
                }
                final label = audio.isPlaying
                    ? '雨声播放中 · ${BeijingDateTime.formatMmSs(audio.elapsedSeconds)}（与运动独立计时）'
                    : (audio.isPaused
                        ? '雨声已暂停 · ${BeijingDateTime.formatMmSs(audio.elapsedSeconds)}'
                        : '雨声加载中…');
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: MochiCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        Icon(
                          audio.isPlaying ? Icons.graphic_eq_rounded : Icons.pause_circle_outline_rounded,
                          size: 18,
                          color: isDark ? const Color(0xFFFFCF76) : tokens.amberText,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: tokens.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          MochiCard(
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
            child: Column(
              children: [
                SizedBox(
                  width: 152,
                  height: 152,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(152, 152),
                        painter: _CountdownRingPainter(
                          progress: progress,
                          trackColor: tokens.trackColor,
                          startColor: tokens.mint,
                          endColor: tokens.amber,
                          strokeWidth: 11,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            session.running ? '专心动一动' : '已暂停',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: tokens.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${(progress * 100).round()}%',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: isDark ? const Color(0xFFFFCF76) : tokens.amberText,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '不连接穿戴设备，也能安静完成本次计时',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: tokens.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                Divider(height: 1, color: tokens.dividerColor),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _TimeMetricTile(
                        label: '已计时',
                        value: BeijingDateTime.formatMmSs(elapsedSec),
                        valueColor: tokens.mint,
                      ),
                    ),
                    Container(width: 1, height: 34, color: tokens.dividerColor),
                    Expanded(
                      child: _TimeMetricTile(
                        label: '计划时长',
                        value: BeijingDateTime.formatMmSs(session.plannedSeconds),
                        valueColor: tokens.textPrimary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    button: true,
                    label: session.running ? '暂停' : '继续',
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: isDark
                            ? const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: <Color>[Color(0xFFFFE3A1), Color(0xFFFFAD2F)],
                              )
                            : const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: <Color>[Color(0xFFFFC234), Color(0xFFFF7000)],
                              ),
                        border: isDark
                            ? Border.all(color: const Color(0x5CFFDC93))
                            : Border.all(color: Colors.white, width: 2),
                        boxShadow: isDark
                            ? const <BoxShadow>[
                                BoxShadow(color: Color(0x0FFFC948), spreadRadius: 6),
                                BoxShadow(color: Color(0x4AFFB832), blurRadius: 22),
                              ]
                            : const <BoxShadow>[
                                BoxShadow(color: Color(0x40EB8409), blurRadius: 23, offset: Offset(0, 8)),
                              ],
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          onTap: onToggleRun,
                          customBorder: const CircleBorder(),
                          child: Icon(
                            session.running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            size: 34,
                            color: isDark ? const Color(0xFF482804) : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    session.running ? '暂停' : '继续',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: tokens.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 44),
              HoldToEndButton(
                onHoldCompleted: onHoldEnded,
                onShortTap: onShortTapHint,
                onAccessibleActivate: onAccessibleEndConfirm,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeMetricTile extends StatelessWidget {
  const _TimeMetricTile({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: tokens.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

/// 1.5s continuous hold-to-end control with pointer-leave and lifecycle
/// cancellation (B03, PRD §06.1).
class HoldToEndButton extends StatefulWidget {
  const HoldToEndButton({
    super.key,
    required this.onHoldCompleted,
    required this.onShortTap,
    required this.onAccessibleActivate,
    this.holdDuration = kHoldToEndDuration,
  });

  final VoidCallback onHoldCompleted;
  final VoidCallback onShortTap;
  final VoidCallback onAccessibleActivate;
  final Duration holdDuration;

  @override
  State<HoldToEndButton> createState() => _HoldToEndButtonState();
}

class _HoldToEndButtonState extends State<HoldToEndButton>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _holdController;
  int? _activePointerId;
  bool _holding = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _holdController = AnimationController(
      vsync: this,
      duration: widget.holdDuration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && _holding && !_completed) {
          _completed = true;
          _holding = false;
          _activePointerId = null;
          widget.onHoldCompleted();
        }
      });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _holdController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _cancelHold();
    }
  }

  void _cancelHold() {
    if (!_holding && _activePointerId == null) {
      return;
    }
    _holding = false;
    _activePointerId = null;
    _holdController.reset();
    if (mounted) {
      setState(() {});
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_activePointerId != null) {
      return;
    }
    if ((event.buttons & kSecondaryMouseButton) != 0) {
      return;
    }
    _activePointerId = event.pointer;
    _holding = true;
    _completed = false;
    _holdController.forward(from: 0);
    setState(() {});
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (!_holding || event.pointer != _activePointerId) {
      return;
    }
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) {
      return;
    }
    final size = renderObject.size;
    final pos = event.localPosition;
    if (pos.dx < 0 || pos.dy < 0 || pos.dx > size.width || pos.dy > size.height) {
      _cancelHold();
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointerId) {
      return;
    }
    final wasIncomplete = _holding && !_completed;
    _cancelHold();
    if (wasIncomplete) {
      widget.onShortTap();
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer == _activePointerId) {
      _cancelHold();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: '结束训练',
          hint: '长按 1.5 秒直接结束，辅助操作将弹出结束确认',
          onTap: widget.onAccessibleActivate,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _handlePointerDown,
            onPointerMove: _handlePointerMove,
            onPointerUp: _handlePointerUp,
            onPointerCancel: _handlePointerCancel,
            child: SizedBox(
              width: 72,
              height: 72,
              child: AnimatedBuilder(
                animation: _holdController,
                builder: (context, _) {
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark ? null : const Color(0xFF292D36),
                          gradient: isDark
                              ? const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: <Color>[Color(0xFF343F61), Color(0xFF23304C)],
                                )
                              : null,
                          border: Border.all(
                            color: isDark ? const Color(0x49B4C2F3) : Colors.white,
                            width: isDark ? 1.2 : 2.0,
                          ),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: isDark ? const Color(0x63010618) : const Color(0x1A0D1012),
                              blurRadius: 15,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.stop_rounded,
                          size: 28,
                          color: Colors.white,
                        ),
                      ),
                      CustomPaint(
                        size: const Size(72, 72),
                        painter: _CountdownRingPainter(
                          progress: _holdController.value,
                          trackColor: Colors.transparent,
                          startColor: tokens.amber,
                          endColor: tokens.amberBright,
                          strokeWidth: 4,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '长按结束',
          style: TextStyle(
            fontSize: 12.5,
            color: tokens.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _WorkoutResultBody extends StatelessWidget {
  const _WorkoutResultBody({
    required this.result,
    required this.canSave,
    required this.isLoggedIn,
    required this.saveEnabled,
    required this.confirmed,
    required this.pending,
    required this.a03Blocked,
    required this.busy,
    this.feedbackMessage,
    this.feedbackIsError = false,
    required this.onTapLoginSave,
    required this.onTapRain,
    required this.onTapBack,
  });

  final WorkoutResult result;
  final bool canSave;
  final bool isLoggedIn;
  final bool saveEnabled;
  final bool confirmed;
  final bool pending;
  final bool a03Blocked;
  final bool busy;
  final String? feedbackMessage;
  final bool feedbackIsError;
  final VoidCallback onTapLoginSave;
  final VoidCallback onTapRain;
  final VoidCallback onTapBack;

  String _resolvedStatusBadge() {
    if (!result.isQualified) {
      return '不足 5 分钟，本次不计入打卡';
    }
    if (confirmed) {
      return '已确认保存 · 已计入统计';
    }
    if (!canSave) {
      return '本次仅显示在本机，不再上传';
    }
    if (a03Blocked) {
      return '本会话补存额度已用完 · 未保存';
    }
    if (pending) {
      return '待同步 · 联网确认后计入统计';
    }
    if (!isLoggedIn) {
      return '游客体验结果 · 离开后不保留';
    }
    return saveEnabled ? '可保存本次有效运动' : '未开启保存授权 · 本次未保存';
  }

  String _primarySaveButtonLabel() {
    if (busy) return '正在保存…';
    if (confirmed) return '已确认保存';
    if (pending) return '重试保存本次记录';
    if (!isLoggedIn) return '登录保存本次记录';
    if (!saveEnabled) return '开启保存并记录本次';
    return '保存本次记录';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mascotAsset = result.isQualified
        ? 'assets/images/ip_mood_victory.webp'
        : 'assets/images/ip_mood_happy.webp';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(17, 14, 17, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MochiWarmCard(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 290;
                final info = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.title,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${result.spec.name} · ${result.isCompleted ? '已完成' : '提前结束'}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark ? const Color(0xFFC7CEE4) : tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      BeijingDateTime.formatMmSs(result.elapsedSeconds),
                      style: TextStyle(
                        fontSize: 34,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: isDark ? const Color(0xFFFFCF76) : tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0x22FBA747) : const Color(0xFFFFF0D7),
                        borderRadius: BorderRadius.circular(99),
                        border: isDark ? Border.all(color: const Color(0x3BFFBB5C)) : null,
                      ),
                      child: Text(
                        _resolvedStatusBadge(),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: confirmed
                              ? (isDark ? const Color(0xFF83EFCB) : const Color(0xFF067758))
                              : (isDark ? const Color(0xFFFFCB80) : const Color(0xFFA1500A)),
                        ),
                      ),
                    ),
                  ],
                );
                final mascot = MochiGlowMascot(
                  mascotAsset,
                  width: 128,
                  height: 130,
                  semanticLabel: '煤球为你加油',
                );

                if (compact) {
                  return Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        info,
                        const SizedBox(height: 12),
                        Center(child: mascot),
                      ],
                    ),
                  );
                }

                return ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 168),
                  child: Stack(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 18, 134, 18),
                        child: info,
                      ),
                      Positioned(
                        right: 4,
                        bottom: 2,
                        child: mascot,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          if (feedbackMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              decoration: BoxDecoration(
                color: feedbackIsError
                    ? (isDark ? const Color(0x36F87171) : const Color(0xFFFEE2E2))
                    : (isDark ? const Color(0x2834D399) : const Color(0xFFDCFCE7)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                feedbackMessage!,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: feedbackIsError
                      ? (isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B))
                      : (isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534)),
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          if (canSave && !a03Blocked) ...[
            MochiGoldPillButton(
              key: const Key('workout_result_save_btn'),
              label: _primarySaveButtonLabel(),
              expand: true,
              height: 50,
              fontSize: 15,
              onTap: (busy || confirmed) ? null : onTapLoginSave,
            ),
            const SizedBox(height: 12),
          ],
          MochiGoldPillButton(
            label: result.rainButtonLabel,
            expand: true,
            height: 48,
            fontSize: 14.5,
            secondaryDark: true,
            leading: const MochiIcon(
              MochiIconName.moon,
              size: 18,
              inkColor: Color(0xFFFFCF76),
              honeyColor: Color(0xFFFFCF76),
            ),
            onTap: onTapRain,
          ),
          const SizedBox(height: 12),
          MochiGoldPillButton(
            label: result.origin.backButtonLabel,
            expand: true,
            height: 48,
            fontSize: 14.5,
            outlined: true,
            onTap: onTapBack,
          ),
        ],
      ),
    );
  }
}

class _CountdownRingPainter extends CustomPainter {
  const _CountdownRingPainter({
    required this.progress,
    required this.trackColor,
    required this.startColor,
    required this.endColor,
    this.strokeWidth = 10,
  });

  final double progress;
  final Color trackColor;
  final Color startColor;
  final Color endColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;

    if (trackColor.a > 0) {
      final trackPaint = Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth;
      canvas.drawCircle(center, radius, trackPaint);
    }

    final clamped = progress.clamp(0.0, 1.0);
    if (clamped <= 0) return;

    final sweepColor = Color.lerp(startColor, endColor, clamped) ?? endColor;
    final progressPaint = Paint()
      ..color = sweepColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * clamped,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CountdownRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.startColor != startColor ||
        oldDelegate.endColor != endColor;
  }
}
