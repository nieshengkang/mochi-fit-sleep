import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/audio/sleep_audio_controller.dart';
import '../core/audio/sleep_audio_engine.dart';
import '../core/session/session_auth_state.dart';
import '../core/storage/local_kv_store.dart';
import '../core/theme/mochi_theme.dart';
import '../core/theme/theme_controller.dart';
import '../core/time/beijing_clock.dart';
import '../core/widgets/mochi_floating_tabbar.dart';
import '../features/home/home_controller.dart';
import '../features/home/home_page.dart';
import '../features/profile/profile_page.dart';
import '../features/sleep/sleep_overview_page.dart';
import '../features/sleep/sleep_player_page.dart';
import '../features/sleep/sleep_report_preview_page.dart';
import '../features/sport/sport_page.dart';
import '../features/wardrobe/wardrobe_preview_page.dart';
import '../features/workout/sport_timer_page.dart';
import '../features/workout/workout_controller.dart';
import '../features/workout/workout_models.dart';

enum MainTab {
  home('今日'),
  sport('运动'),
  sleep('助眠'),
  profile('我的');

  const MainTab(this.label);

  final String label;
}

enum _SecondaryRoute {
  sportTimer,
  sleepPlayer,
  sleepReport,
  wardrobe,
}

/// Root dual-platform application shell for APP-07 (PRD §00.2, A01-E10).
class MochiFitSleepApp extends StatefulWidget {
  const MochiFitSleepApp({
    super.key,
    this.clock,
    this.store,
    this.sleepAudioEngine,
    this.authState = const SessionAuthState.guest(),
    this.timerTickInterval = const Duration(milliseconds: 250),
    this.enableBoundaryTimer = true,
  });

  final AppClock? clock;
  final LocalKeyValueStore? store;
  final SleepAudioEngine? sleepAudioEngine;
  final SessionAuthState authState;
  final Duration timerTickInterval;
  final bool enableBoundaryTimer;

  @override
  State<MochiFitSleepApp> createState() => _MochiFitSleepAppState();
}

class _MochiFitSleepAppState extends State<MochiFitSleepApp>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  late final AppClock _clock;
  late final LocalKeyValueStore _store;
  late final SleepAudioEngine _sleepAudioEngine;
  late final bool _ownsSleepAudioEngine;
  late final ThemeController _themeController;
  late final HomeController _homeController;
  late final WorkoutController _workoutController;
  late final SleepAudioController _sleepAudioController;

  MainTab _activeTab = MainTab.home;
  _SecondaryRoute? _secondaryRoute;
  MainTab _secondaryOriginTab = MainTab.home;
  Timer? _boundaryTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = widget.clock ?? SystemAppClock();
    _store = widget.store ?? FileKeyValueStore();
    _ownsSleepAudioEngine = widget.sleepAudioEngine == null;
    _sleepAudioEngine = widget.sleepAudioEngine ?? MethodChannelSleepAudioEngine();
    _themeController = ThemeController(store: _store, clock: _clock);
    _homeController = HomeController(clock: _clock);
    _workoutController = WorkoutController(
      clock: _clock,
      store: _store,
      authState: widget.authState,
    );
    _sleepAudioController = SleepAudioController(
      clock: _clock,
      store: _store,
      engine: _sleepAudioEngine,
      authState: widget.authState,
    );
    _scheduleNextBeijingBoundary();
    _restoreWorkoutRecoveryIfAny();
    _sleepAudioController.restoreFromStorageIfAuthorized();
  }

  @override
  void dispose() {
    _boundaryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _themeController.dispose();
    _homeController.dispose();
    _workoutController.dispose();
    _sleepAudioController.dispose();
    if (_ownsSleepAudioEngine) {
      _sleepAudioEngine.dispose();
    }
    super.dispose();
  }

  Future<void> _restoreWorkoutRecoveryIfAny() async {
    final restored = await _workoutController.restoreFromStorageIfAuthorized();
    if (!mounted || !restored) {
      return;
    }
    setState(() {
      _activeTab = MainTab.sport;
      _secondaryOriginTab = MainTab.sport;
      _secondaryRoute = _SecondaryRoute.sportTimer;
    });
  }

  void _scheduleNextBeijingBoundary() {
    _boundaryTimer?.cancel();
    if (!widget.enableBoundaryTimer) {
      return;
    }
    final wait = BeijingDateTime.durationUntilNextBoundary(_clock.nowUtc());
    _boundaryTimer = Timer(wait, () {
      if (!mounted) return;
      _refreshClockDrivenViews();
      _scheduleNextBeijingBoundary();
    });
  }

  void _refreshClockDrivenViews() {
    _themeController.refreshForClockChange();
    _homeController.refreshForClockChange();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _workoutController.handleAppLifecycleState(state);
    _sleepAudioController.handleAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _refreshClockDrivenViews();
      _scheduleNextBeijingBoundary();
    }
  }

  MainTab _tabFromOrigin(WorkoutOrigin origin) {
    switch (origin) {
      case WorkoutOrigin.home:
        return MainTab.home;
      case WorkoutOrigin.sport:
        return MainTab.sport;
      case WorkoutOrigin.sleep:
        return MainTab.sleep;
    }
  }

  void _selectMainTab(MainTab tab) {
    if (_activeTab == tab && _secondaryRoute == null) {
      return;
    }
    setState(() {
      _activeTab = tab;
      _secondaryRoute = null;
    });
  }

  void _startWorkout(WorkoutType type, WorkoutOrigin origin) {
    final started = _workoutController.startWorkout(type, origin: origin);
    if (!started) {
      _messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('请先结束当前运动')),
        );
      return;
    }
    setState(() {
      _activeTab = _tabFromOrigin(origin);
      _secondaryOriginTab = _activeTab;
      _secondaryRoute = _SecondaryRoute.sportTimer;
    });
  }

  void _openSecondary(_SecondaryRoute route, MainTab origin) {
    setState(() {
      _secondaryOriginTab = origin;
      _secondaryRoute = route;
    });
  }

  void _closeSecondaryToTab(MainTab targetTab) {
    setState(() {
      _activeTab = targetTab;
      _secondaryRoute = null;
    });
  }

  bool get _preferNightSleepSurface =>
      _themeController.preference != ThemePreference.light;

  Widget _buildActiveScreen() {
    switch (_secondaryRoute) {
      case _SecondaryRoute.sportTimer:
        return SportTimerPage(
          workoutController: _workoutController,
          sleepAudioController: _sleepAudioController,
          themeController: _themeController,
          tickInterval: widget.timerTickInterval,
          onExitToOrigin: (origin) =>
              _closeSecondaryToTab(_tabFromOrigin(origin)),
          onOpenSleepPlayerFromOrigin: (origin) {
            setState(() {
              _secondaryOriginTab = _tabFromOrigin(origin);
              _secondaryRoute = _SecondaryRoute.sleepPlayer;
            });
            _sleepAudioController.openFromWorkoutResult();
          },
        );
      case _SecondaryRoute.sleepPlayer:
        return SleepPlayerPage(
          controller: _sleepAudioController,
          themeController: _themeController,
          returnOriginLabel: _secondaryOriginTab.label,
          forceNightSurface: _preferNightSleepSurface,
          onBack: () => _closeSecondaryToTab(_secondaryOriginTab),
        );
      case _SecondaryRoute.sleepReport:
        return SleepReportPreviewPage(
          clock: _clock,
          themeController: _themeController,
          forceNightSurface: _preferNightSleepSurface,
          onBack: () => _closeSecondaryToTab(_secondaryOriginTab),
        );
      case _SecondaryRoute.wardrobe:
        return WardrobePreviewPage(
          themeController: _themeController,
          onBack: () => _closeSecondaryToTab(_secondaryOriginTab),
        );
      case null:
        return _buildMainTabScaffold();
    }
  }

  Widget _buildMainTabScaffold() {
    final Widget body;
    switch (_activeTab) {
      case MainTab.home:
        body = HomePage(
          controller: _homeController,
          onOpenSportTab: () => _selectMainTab(MainTab.sport),
          onOpenSleepTab: () => _selectMainTab(MainTab.sleep),
          onOpenSleepPlayer: () =>
              _openSecondary(_SecondaryRoute.sleepPlayer, MainTab.home),
          onOpenSleepReport: () =>
              _openSecondary(_SecondaryRoute.sleepReport, MainTab.home),
          onStartWalkWorkout: () =>
              _startWorkout(WorkoutType.walk, WorkoutOrigin.home),
        );
        break;
      case MainTab.sport:
        body = SportPage(
          clock: _clock,
          onStartWorkout: (type) => _startWorkout(type, WorkoutOrigin.sport),
        );
        break;
      case MainTab.sleep:
        body = SleepOverviewPage(
          sleepAudioController: _sleepAudioController,
          forceNightSurface: _preferNightSleepSurface,
          onOpenSleepPlayer: () =>
              _openSecondary(_SecondaryRoute.sleepPlayer, MainTab.sleep),
          onStartStretchWorkout: () =>
              _startWorkout(WorkoutType.stretch, WorkoutOrigin.sleep),
          onOpenSleepReport: () =>
              _openSecondary(_SecondaryRoute.sleepReport, MainTab.sleep),
        );
        break;
      case MainTab.profile:
        body = ProfilePage(
          clock: _clock,
          themeController: _themeController,
          onOpenWardrobe: () =>
              _openSecondary(_SecondaryRoute.wardrobe, MainTab.profile),
          onOpenSportTab: () => _selectMainTab(MainTab.sport),
          onOpenSleepTab: () => _selectMainTab(MainTab.sleep),
        );
        break;
    }

    final isSleepGlass = _activeTab == MainTab.sleep && _preferNightSleepSurface;
    return Stack(
      children: [
        Positioned.fill(child: body),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: MochiFloatingTabbar(
            selectedIndex: _activeTab.index,
            onSelect: (index) => _selectMainTab(MainTab.values[index]),
            useNightStyle: _themeController.isDark,
            useSleepGlass: isSleepGlass,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _themeController,
      builder: (context, _) {
        final isDark = _themeController.isDark;
        final tokens = isDark ? MochiTheme.darkTokens : MochiTheme.lightTokens;
        return MaterialApp(
          title: '煤球运动睡眠助手',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: _messengerKey,
          theme: MochiTheme.light(),
          darkTheme: MochiTheme.dark(),
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) {
            final appChild = child ?? const SizedBox.shrink();
            final mq = MediaQuery.of(context);
            if (mq.size.width <= 520) {
              return appChild;
            }
            const double frameWidth = 406;
            final double frameHeight = (mq.size.height - 32).clamp(480.0, 868.0);
            return ColoredBox(
              color: isDark ? const Color(0xFF090F1E) : const Color(0xFFEDF0F5),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: const Alignment(-0.75, -0.9),
                        end: const Alignment(0.8, 0.9),
                        colors: <Color>[
                          tokens.ambientBgStart,
                          tokens.ambientBgEnd,
                        ],
                      ),
                    ),
                  ),
                  if (isDark)
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(-0.92, -0.98),
                          radius: 0.95,
                          colors: <Color>[
                            Color(0x9830395D),
                            Color(0x0030395D),
                          ],
                          stops: <double>[0.0, 0.87],
                        ),
                      ),
                    ),
                  Center(
                    child: Container(
                      width: frameWidth,
                      height: frameHeight,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(
                          color: isDark
                              ? const Color(0x459AAED9)
                              : const Color(0x1E151829),
                          width: 1.4,
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: isDark
                                ? const Color(0x7D010410)
                                : const Color(0x22151829),
                            blurRadius: 40,
                            offset: const Offset(0, 18),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(30.6),
                        child: MediaQuery(
                          data: mq.copyWith(size: Size(frameWidth, frameHeight)),
                          child: appChild,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
          home: _buildActiveScreen(),
        );
      },
    );
  }
}
