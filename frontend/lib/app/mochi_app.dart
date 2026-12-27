import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/audio/sleep_audio_controller.dart';
import '../core/audio/sleep_audio_engine.dart';
import '../core/auth/auth_controller.dart';
import '../core/auth/auth_platform_bridge.dart';
import '../core/auth/auth_secure_store.dart';
import '../core/auth/mochi_auth_gateway.dart';
import '../core/journal/journal_controller.dart';
import '../core/journal/mochi_journal_gateway.dart';
import '../core/session/session_auth_state.dart';
import '../core/storage/local_kv_store.dart';
import '../core/sync/mochi_records_gateway.dart';
import '../core/sync/records_models.dart';
import '../core/sync/records_sync_controller.dart';
import '../core/theme/mochi_theme.dart';
import '../core/theme/theme_controller.dart';
import '../core/time/beijing_clock.dart';
import '../core/widgets/mochi_floating_tabbar.dart';
import '../features/auth/account_security_page.dart';
import '../features/auth/auth_entry_page.dart';
import '../features/auth/data_privacy_page.dart';
import '../features/auth/deletion_status_page.dart';
import '../features/home/home_controller.dart';
import '../features/home/home_page.dart';
import '../features/profile/profile_page.dart';
import '../features/records/records_history_page.dart';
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
  recordsHistory,
  accountSecurity,
  dataPrivacy,
  deletionStatus,
}

/// Root dual-platform application shell (APP-07 / APP-08 / APP-10 / APP-12 / APP-14).
class MochiFitSleepApp extends StatefulWidget {
  const MochiFitSleepApp({
    super.key,
    this.clock,
    this.store,
    this.sleepAudioEngine,
    this.authState = const SessionAuthState.guest(),
    this.authSecureStore,
    this.authGateway,
    this.recordsGateway,
    this.recordsSyncController,
    this.journalGateway,
    this.journalController,
    this.authPlatformBridge,
    this.authController,
    this.onAuthTransition,
    this.timerTickInterval = const Duration(milliseconds: 250),
    this.enableBoundaryTimer = true,
  });

  final AppClock? clock;
  final LocalKeyValueStore? store;
  final SleepAudioEngine? sleepAudioEngine;
  final SessionAuthState authState;
  final AuthSecureStore? authSecureStore;
  final MochiAuthGateway? authGateway;
  final MochiRecordsGateway? recordsGateway;
  final RecordsSyncController? recordsSyncController;
  final MochiJournalGateway? journalGateway;
  final JournalController? journalController;
  final AuthPlatformBridge? authPlatformBridge;
  final AuthController? authController;
  final AuthTransitionHook? onAuthTransition;
  final Duration timerTickInterval;
  final bool enableBoundaryTimer;

  @override
  State<MochiFitSleepApp> createState() => _MochiFitSleepAppState();
}

class _MochiFitSleepAppState extends State<MochiFitSleepApp>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  late final AppClock _clock;
  late final LocalKeyValueStore _store;
  late final SleepAudioEngine _sleepAudioEngine;
  late final bool _ownsSleepAudioEngine;
  late final AuthSecureStore _authSecureStore;
  late final MochiAuthGateway _authGateway;
  late final bool _ownsAuthGateway;
  late final AuthPlatformBridge _authPlatformBridge;
  late final bool _ownsAuthPlatformBridge;
  late final AuthController _authController;
  late final bool _ownsAuthController;
  late final MochiRecordsGateway _recordsGateway;
  late final bool _ownsRecordsGateway;
  late final RecordsSyncController _recordsSyncController;
  late final bool _ownsRecordsSyncController;
  late final MochiJournalGateway _journalGateway;
  late final bool _ownsJournalGateway;
  late final JournalController _journalController;
  late final bool _ownsJournalController;
  late final ThemeController _themeController;
  late final HomeController _homeController;
  late final WorkoutController _workoutController;
  late final SleepAudioController _sleepAudioController;

  MainTab _activeTab = MainTab.home;
  _SecondaryRoute? _secondaryRoute;
  MainTab _secondaryOriginTab = MainTab.home;
  RecordHistoryCategory _recordsInitialCategory = RecordHistoryCategory.workouts;
  Timer? _boundaryTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = widget.clock ?? SystemAppClock();
    _store = widget.store ?? FileKeyValueStore();
    _ownsSleepAudioEngine = widget.sleepAudioEngine == null;
    _sleepAudioEngine = widget.sleepAudioEngine ?? MethodChannelSleepAudioEngine();

    _authSecureStore = widget.authSecureStore ??
        (widget.store != null
            ? InMemoryAuthSecureStore()
            : MethodChannelAuthSecureStore());
    _ownsAuthGateway = widget.authGateway == null;
    _authGateway = widget.authGateway ?? HttpMochiAuthGateway();
    _ownsAuthPlatformBridge = widget.authPlatformBridge == null;
    _authPlatformBridge = widget.authPlatformBridge ??
        (widget.store != null
            ? MethodChannelAuthPlatformBridge(
                isMobileHost: false,
                isIosHost: false,
              )
            : MethodChannelAuthPlatformBridge());
    _ownsAuthController = widget.authController == null;
    _authController = widget.authController ??
        AuthController(
          clock: _clock,
          secureStore: _authSecureStore,
          gateway: _authGateway,
          platformBridge: _authPlatformBridge,
          initialState: widget.authState,
        );

    _ownsRecordsGateway = widget.recordsGateway == null;
    _recordsGateway = widget.recordsGateway ?? HttpMochiRecordsGateway();
    _ownsRecordsSyncController = widget.recordsSyncController == null;
    _recordsSyncController = widget.recordsSyncController ??
        RecordsSyncController(
          clock: _clock,
          store: _store,
          authController: _authController,
          gateway: _recordsGateway,
        );

    _ownsJournalGateway = widget.journalGateway == null;
    _journalGateway = widget.journalGateway ?? HttpMochiJournalGateway();
    _ownsJournalController = widget.journalController == null;
    _journalController = widget.journalController ??
        JournalController(
          clock: _clock,
          store: _store,
          authController: _authController,
          journalGateway: _journalGateway,
          recordsGateway: _recordsGateway,
          recordsSyncController: _recordsSyncController,
        );

    _themeController = ThemeController(store: _store, clock: _clock);
    _homeController = HomeController(clock: _clock);
    _workoutController = WorkoutController(
      clock: _clock,
      store: _store,
      authState: _mediaAuth(_authController.state),
      readAuthState: () => _mediaAuth(_authController.state),
      onQualifiedWorkout: (result) {
        unawaited(_recordsSyncController.enqueueAuthorizedWorkout(result));
      },
    );
    _sleepAudioController = SleepAudioController(
      clock: _clock,
      store: _store,
      engine: _sleepAudioEngine,
      authState: _mediaAuth(_authController.state),
      readAuthState: () => _mediaAuth(_authController.state),
      onSessionSettled: (result) {
        // Silent auto-enqueue of qualified sleep sessions (no popup/celebration).
        unawaited(_recordsSyncController.enqueueQualifiedSleepSession(result));
      },
    );

    _authController.addTransitionHook(_handleAuthTransition);
    _authController.addListener(_handleAuthControllerNotify);

    _recordsSyncController.addListener(_onSyncChanged);
    _journalController.addListener(_scheduleRetry);
    _scheduleNextBeijingBoundary();
    _bootstrapStartupState();
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _recordsSyncController.removeListener(_onSyncChanged);
    _journalController.removeListener(_scheduleRetry);
    _boundaryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _authController.removeTransitionHook(_handleAuthTransition);
    _authController.removeListener(_handleAuthControllerNotify);
    _themeController.dispose();
    _homeController.dispose();
    _workoutController.dispose();
    _sleepAudioController.dispose();
    if (_ownsJournalController) {
      _journalController.dispose();
    }
    if (_ownsJournalGateway) {
      _journalGateway.close();
    }
    if (_ownsRecordsSyncController) {
      _recordsSyncController.dispose();
    }
    if (_ownsRecordsGateway) {
      _recordsGateway.close();
    }
    if (_ownsAuthController) {
      _authController.dispose();
    }
    if (_ownsAuthPlatformBridge) {
      unawaited(_authPlatformBridge.dispose());
    }
    if (_ownsAuthGateway) {
      _authGateway.close();
    }
    if (_ownsSleepAudioEngine) {
      _sleepAudioEngine.dispose();
    }
    super.dispose();
  }

  Future<void> _bootstrapStartupState() async {
    await _authController.initialize();
    await _recordsSyncController.initializeForCurrentSession();
    await _journalController.initializeForCurrentSession();
    if (mounted) unawaited(_resumePending(includeJournals: false));
    await _restoreWorkoutRecoveryIfAny();
    await _sleepAudioController.restoreFromStorageIfAuthorized();
  }

  Future<void> _handleAuthTransition(AuthTransitionEvent event) async {
    if (widget.onAuthTransition != null) {
      await widget.onAuthTransition!(event);
    }
    await _updateMediaAuth(event.nextState);
    await _recordsSyncController.handleAuthTransition(event);
    await _journalController.handleAuthTransition(event);
    if (event.requiresAudioAndCacheCleanup) {
      _homeController.resetAccountScopedState();
    }
  }

  // A withdrawal takes effect on this device before the server replies.
  // Keep the account snapshot intact so the same withdrawal can be retried.
  SessionAuthState _mediaAuth(SessionAuthState state) =>
      _recordsSyncController.revocationFrozen && state.saveEnabled
          ? state.copyWith(saveEnabled: false)
          : state;

  Future<void> _updateMediaAuth(SessionAuthState state) async {
    final effective = _mediaAuth(state);
    // Invalidate both segments synchronously, then wait for disk cleanup.
    await Future.wait([
      _workoutController.updateAuthState(effective),
      _sleepAudioController.updateAuthState(effective),
    ]);
  }

  bool _wasFrozen = false;

  void _onSyncChanged() {
    final frozen = _recordsSyncController.revocationFrozen;
    if (frozen && !_wasFrozen) {
      unawaited(_updateMediaAuth(_authController.state));
    }
    _wasFrozen = frozen;
    _scheduleRetry();
  }

  void _handleAuthControllerNotify() {
    final notice = _authController.takeLastGlobalNotice();
    if (notice != null && notice.isNotEmpty && mounted) {
      _messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(notice)));
    }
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

  bool _resumingQueue = false;
  bool _foreground = true;
  Timer? _retryTimer;
  int _retrySeconds = 30;

  // The network can recover without a lifecycle event. Retry only in the
  // foreground with work pending. Stop backoff on withdrawal or sign-out.
  void _scheduleRetry() {
    final auth = _authController.state;
    final sync = _recordsSyncController;
    final eligible = _foreground && !sync.revocationFrozen &&
        auth.canPersistRecovery &&
        !auth.isSessionExpiredAt(_clock.nowUtc().millisecondsSinceEpoch) &&
        (_journalController.pendingCount > 0 ||
         sync.pendingWorkouts.any((item) => !item.blockedPermanent) ||
         sync.pendingSessions.any((item) => !item.blockedPermanent));
    if (!eligible) {
      _retryTimer?.cancel();
      _retryTimer = null;
      _retrySeconds = 30;
      return;
    }
    if (_resumingQueue || _retryTimer != null) return;
    _retryTimer = Timer(Duration(seconds: _retrySeconds), () {
      _retryTimer = null;
      _retrySeconds = (_retrySeconds * 2).clamp(30, 300);
      unawaited(_resumePending());
    });
  }

  Future<void> _resumePending({bool includeJournals = true}) async {
    if (_resumingQueue || !_foreground || _recordsSyncController.revocationFrozen ||
        _authController.state.isSessionExpiredAt(_clock.nowUtc().millisecondsSinceEpoch)) {
      return;
    }
    _resumingQueue = true;
    final token = _authController.sessionToken;
    try {
      if (_recordsSyncController.hasPendingRecords) {
        final refreshed = await _authController.refreshMe();
        if (!mounted || !refreshed.ok || token != _authController.sessionToken) return;
        await _recordsSyncController.flushPendingQueue();
      }
      if (mounted && includeJournals && token == _authController.sessionToken) {
        await _journalController.flushPendingQueue();
      }
    } finally {
      _resumingQueue = false;
      if (mounted) _scheduleRetry();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _workoutController.handleAppLifecycleState(state);
    _sleepAudioController.handleAppLifecycleState(state);
    _foreground = state == AppLifecycleState.resumed;
    _scheduleRetry();
    if (_foreground) {
      unawaited(_resumePending());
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

  /// Pushes 01 Login/Register over the active route so cancelling or completing
  /// returns to the exact origin page without losing origin widget state (A02).
  Future<bool> _openAuthEntry({String? reasonMessage}) async {
    final nav = _navigatorKey.currentState;
    if (nav == null) {
      return false;
    }
    final result = await nav.push<bool>(
      MaterialPageRoute<bool>(
        builder: (routeContext) => AuthEntryPage(
          authController: _authController,
          themeController: _themeController,
          clock: _clock,
          reasonMessage: reasonMessage,
          onCancel: () {
            if (Navigator.of(routeContext).canPop()) {
              Navigator.of(routeContext).pop(false);
            }
          },
          onAuthenticated: () {
            if (Navigator.of(routeContext).canPop()) {
              Navigator.of(routeContext).pop(true);
            }
          },
        ),
      ),
    );
    return result == true;
  }

  void _openRecordsHistory(RecordHistoryCategory category, MainTab origin) {
    setState(() {
      _recordsInitialCategory = category;
      _secondaryOriginTab = origin;
      _secondaryRoute = _SecondaryRoute.recordsHistory;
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
          authController: _authController,
          syncController: _recordsSyncController,
          themeController: _themeController,
          tickInterval: widget.timerTickInterval,
          onRequestLoginForResult: () => _openAuthEntry(
            reasonMessage:
                '登录后将回到当前运动结果页，仅可主动保存这一条有效运动（绝不追传历史游客体验）。',
          ),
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
          authController: _authController,
          syncController: _recordsSyncController,
          journalController: _journalController,
          forceNightSurface: _preferNightSleepSurface,
          onRequestLogin: () => _openAuthEntry(
            reasonMessage: '登录后返回昨晚记录页并保留当前感受草稿；取消将保持游客预览。',
          ),
          onOpenDataPrivacy: () =>
              _openSecondary(_SecondaryRoute.dataPrivacy, _secondaryOriginTab),
          onBack: () => _closeSecondaryToTab(_secondaryOriginTab),
        );
      case _SecondaryRoute.wardrobe:
        return WardrobePreviewPage(
          themeController: _themeController,
          authController: _authController,
          syncController: _recordsSyncController,
          onRequestLogin: () => _openAuthEntry(
            reasonMessage: '登录后将回到煤球装扮页并保留当前试穿选择。',
          ),
          onBack: () => _closeSecondaryToTab(_secondaryOriginTab),
        );
      case _SecondaryRoute.recordsHistory:
        return RecordsHistoryPage(
          authController: _authController,
          syncController: _recordsSyncController,
          journalController: _journalController,
          themeController: _themeController,
          initialCategory: _recordsInitialCategory,
          onBack: () => _closeSecondaryToTab(_secondaryOriginTab),
          onOpenLogin: () => _openAuthEntry(
            reasonMessage: '登录后返回我的记录页查看已确认历史。',
          ),
          onOpenJournal: (item) {
            _journalController.openJournalRecord(item);
            _openSecondary(_SecondaryRoute.sleepReport, _secondaryOriginTab);
          },
        );
      case _SecondaryRoute.accountSecurity:
        return AccountSecurityPage(
          authController: _authController,
          themeController: _themeController,
          onBack: () => _closeSecondaryToTab(_secondaryOriginTab),
          onOpenLogin: () => _openAuthEntry(
            reasonMessage: '登录后可管理恢复邮箱、密码安全与注销设置。',
          ),
          onOpenDataPrivacy: () =>
              _openSecondary(_SecondaryRoute.dataPrivacy, _secondaryOriginTab),
          onOpenDeletionStatus: () =>
              _openSecondary(_SecondaryRoute.deletionStatus, MainTab.profile),
        );
      case _SecondaryRoute.dataPrivacy:
        return DataPrivacyPage(
          journalController: _journalController,
          authController: _authController,
          syncController: _recordsSyncController,
          themeController: _themeController,
          onBack: () => _closeSecondaryToTab(_secondaryOriginTab),
          onOpenLogin: () => _openAuthEntry(
            reasonMessage: '登录后返回数据与隐私页管理个人记录保存开关。',
          ),
        );
      case _SecondaryRoute.deletionStatus:
        return DeletionStatusPage(
          authController: _authController,
          themeController: _themeController,
          onBack: () => _closeSecondaryToTab(MainTab.profile),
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
          authController: _authController,
          syncController: _recordsSyncController,
          journalController: _journalController,
          clock: _clock,
          onOpenSportTab: () => _selectMainTab(MainTab.sport),
          onOpenSleepTab: () => _selectMainTab(MainTab.sleep),
          onOpenSleepPlayer: () =>
              _openSecondary(_SecondaryRoute.sleepPlayer, MainTab.home),
          onOpenSleepReport: () =>
              _openSecondary(_SecondaryRoute.sleepReport, MainTab.home),
          onStartWalkWorkout: () =>
              _startWorkout(WorkoutType.walk, WorkoutOrigin.home),
          onOpenLogin: () => _openAuthEntry(),
          onOpenLoginForJournal: () => _openAuthEntry(
            reasonMessage: '登录后可保存刚刚选择的晨记感受；取消登录将保留草稿。',
          ),
          onOpenRecords: () =>
              _openRecordsHistory(RecordHistoryCategory.workouts, MainTab.home),
        );
        break;
      case MainTab.sport:
        body = SportPage(
          clock: _clock,
          authController: _authController,
          syncController: _recordsSyncController,
          onStartWorkout: (type) => _startWorkout(type, WorkoutOrigin.sport),
        );
        break;
      case MainTab.sleep:
        body = SleepOverviewPage(
          sleepAudioController: _sleepAudioController,
          syncController: _recordsSyncController,
          journalController: _journalController,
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
          journalController: _journalController,
          clock: _clock,
          themeController: _themeController,
          authController: _authController,
          syncController: _recordsSyncController,
          onOpenWardrobe: () =>
              _openSecondary(_SecondaryRoute.wardrobe, MainTab.profile),
          onOpenSportTab: () => _selectMainTab(MainTab.sport),
          onOpenSleepTab: () => _selectMainTab(MainTab.sleep),
          onOpenRecords: (category) =>
              _openRecordsHistory(category, MainTab.profile),
          onOpenLogin: () => _openAuthEntry(),
          onOpenAccountSecurity: () =>
              _openSecondary(_SecondaryRoute.accountSecurity, MainTab.profile),
          onOpenDataPrivacy: () =>
              _openSecondary(_SecondaryRoute.dataPrivacy, MainTab.profile),
          onOpenDeletionStatus: () =>
              _openSecondary(_SecondaryRoute.deletionStatus, MainTab.profile),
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
          navigatorKey: _navigatorKey,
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
