import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_asset_image.dart';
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
    this.tickInterval = const Duration(milliseconds: 250),
  });

  final WorkoutController workoutController;
  final ThemeController themeController;
  final ValueChanged<WorkoutOrigin> onExitToOrigin;
  final ValueChanged<WorkoutOrigin> onOpenSleepPlayerFromOrigin;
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
    if (!mounted) return;

    if (action == 'end') {
      widget.workoutController.finish();
    } else if (action == 'continue') {
      widget.workoutController.resume();
    } else {
      // Dismissing dialog restores the state prior to opening it (B04).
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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.workoutController,
      builder: (context, _) {
        _syncMascotAnimation();
        _maybeScheduleRecoveryPrompt();
        final session = widget.workoutController.activeSession;
        final result = widget.workoutController.lastResult;
        final tokens = MochiThemeTokens.of(context);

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
              backgroundColor: tokens.pageBackground,
              surfaceTintColor: Colors.transparent,
              leading: IconButton(
                tooltip: '返回',
                onPressed: _handleBackNavigation,
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: Text(
                session != null
                    ? '${session.spec.name} · ${session.running ? '进行中' : '已暂停'}'
                    : '本次运动',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: tokens.textPrimary,
                    ),
              ),
              actions: [
                IconButton(
                  tooltip: '主题模式',
                  onPressed: () =>
                      showThemeModeSheet(context, widget.themeController),
                  icon: const Icon(Icons.brightness_6_outlined),
                ),
              ],
            ),
            body: SafeArea(
              top: false,
              child: session != null
                  ? _ActiveTimerBody(
                      session: session,
                      controller: widget.workoutController,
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
                          onTapLoginSave: () => showHonestBoundaryNotice(
                            context,
                            title: '暂未开通登录保存',
                            message:
                                '当前为游客体验模式，暂不支持正式登录与个人记录保存；本次有效时长仍可用于继续体验听雨流程。',
                          ),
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
                          child: FilledButton(
                            onPressed: () => widget.onExitToOrigin(WorkoutOrigin.sport),
                            child: const Text('返回运动'),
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
    required this.mascotAnimation,
    required this.onToggleRun,
    required this.onHoldEnded,
    required this.onShortTapHint,
    required this.onAccessibleEndConfirm,
  });

  final ActiveWorkoutSession session;
  final WorkoutController controller;
  final Animation<double> mascotAnimation;
  final VoidCallback onToggleRun;
  final VoidCallback onHoldEnded;
  final VoidCallback onShortTapHint;
  final VoidCallback onAccessibleEndConfirm;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final elapsedSec = controller.currentElapsedSeconds();
    final remainingSec = controller.currentRemainingSeconds();
    final progress = controller.currentProgressRatio();
    final cue = controller.currentCue();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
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
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: tokens.amberSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    cue,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: tokens.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedBuilder(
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
                  child: MochiAssetImage(
                    session.spec.timerAssetPath,
                    width: 112,
                    height: 112,
                    semanticLabel: '陪你${session.spec.name}的煤球',
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: 176,
                  height: 176,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(176, 176),
                        painter: _CountdownRingPainter(
                          progress: progress,
                          trackColor: tokens.trackColor,
                          startColor: tokens.mint,
                          endColor: tokens.amber,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            BeijingDateTime.formatMmSs(remainingSec),
                            style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                  color: tokens.textPrimary,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '剩余时间',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: tokens.textSecondary,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: tokens.cardBackground,
              borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusMd),
              border: Border.all(color: tokens.cardBorder),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: _TimeMetricTile(
                    label: '已计时',
                    value: BeijingDateTime.formatMmSs(elapsedSec),
                    valueColor: tokens.mint,
                  ),
                ),
                Container(width: 1, height: 32, color: tokens.dividerColor),
                Expanded(
                  child: _TimeMetricTile(
                    label: '计划时长',
                    value: BeijingDateTime.formatMmSs(session.plannedSeconds),
                    valueColor: tokens.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    button: true,
                    label: session.running ? '暂停' : '继续',
                    child: Material(
                      color: tokens.amber,
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: onToggleRun,
                        customBorder: const CircleBorder(),
                        child: SizedBox(
                          width: 68,
                          height: 68,
                          child: Icon(
                            session.running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            size: 34,
                            color: const Color(0xFF1F1605),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    session.running ? '暂停' : '继续',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: tokens.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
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
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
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
              width: 68,
              height: 68,
              child: AnimatedBuilder(
                animation: _holdController,
                builder: (context, _) {
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: tokens.cardMutedBackground,
                          border: Border.all(color: tokens.cardBorder),
                        ),
                        child: Icon(
                          Icons.stop_rounded,
                          size: 28,
                          color: tokens.textPrimary,
                        ),
                      ),
                      CustomPaint(
                        size: const Size(68, 68),
                        painter: _CountdownRingPainter(
                          progress: _holdController.value,
                          trackColor: Colors.transparent,
                          startColor: tokens.amber,
                          endColor: tokens.amber,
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
        const SizedBox(height: 8),
        Text(
          '长按结束',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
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
    required this.onTapLoginSave,
    required this.onTapRain,
    required this.onTapBack,
  });

  final WorkoutResult result;
  final VoidCallback onTapLoginSave;
  final VoidCallback onTapRain;
  final VoidCallback onTapBack;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final mascotAsset = result.isQualified
        ? 'assets/images/ip_mood_victory.webp'
        : 'assets/images/ip_mood_happy.webp';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: tokens.cardBackground,
              borderRadius: BorderRadius.circular(MochiThemeTokens.cardRadiusLg),
              border: Border.all(color: tokens.cardBorder),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                MochiAssetImage(
                  mascotAsset,
                  width: 112,
                  height: 112,
                  semanticLabel: '煤球为你加油',
                ),
                const SizedBox(height: 12),
                Text(
                  result.title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: tokens.textPrimary,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${result.spec.name} · ${result.isCompleted ? '已完成' : '提前结束'}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: tokens.textSecondary,
                      ),
                ),
                const SizedBox(height: 14),
                Text(
                  BeijingDateTime.formatMmSs(result.elapsedSeconds),
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: tokens.textPrimary,
                      ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: tokens.amberSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    result.statusLabel,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: tokens.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (result.isQualified) ...[
            FilledButton(
              onPressed: onTapLoginSave,
              child: const Text('登录保存本次记录'),
            ),
            const SizedBox(height: 10),
          ],
          FilledButton.tonal(
            onPressed: onTapRain,
            child: Text(result.rainButtonLabel),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: onTapBack,
            child: Text(result.origin.backButtonLabel),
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
