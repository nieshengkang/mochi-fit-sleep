/* ==========================================================================
   全局响应式状态管理与本地持久化（零死链全链路联动核心）
   ========================================================================== */
(function (global) {
  const MochiApp = (global.MochiApp = global.MochiApp || {});
  const STORAGE_KEY = 'mochi_fit_sleep_proto_v1';

  function getDefaultState() {
    return {
      activePage: 'login',
      historyStack: ['login'],
      isLoggedIn: false,
      agreedTerms: true,

      // 首页与用户成长数据
      vitalityScore: 86,
      todaySteps: 6420,
      stepGoal: 8000,
      todayKcal: 320,
      moodIndex: 0,
      beans: 1280,
      totalWorkouts: 48,
      weeklyKcal: 420,
      weeklyKcalGoal: 600,
      weeklyTrendTotal: 4320,
      fridayDone: false,
      selectedSportDayIdx: 4, // 默认选中周五

      // 睡眠与设置
      bedtimeEnabled: true,
      bedtime: '23:00',
      wxStepsSync: true,
      watchConnected: true,
      watchDevice: 'Apple Watch Series 10',
      themePref: 'auto', // auto | dark | light
      selectedSleepDayIdx: 6, // 默认 12月15日 昨晚睡眠 (92分)

      // 06 运动计时器实时状态
      workout: {
        id: 'rope',
        name: '燃脂跳绳',
        totalSec: 15 * 60,
        remainingSec: 9 * 60 + 42, // 默认与设计稿 09:42 对齐
        running: true,
        burnedKcal: 186,
        heartRate: 128,
        reps: 980,
        unitLabel: '累计跳绳',
        unitUnit: '次',
        kcalPerMin: 12.4,
        ratePerSec: 1.95,
        musicBeatOn: false
      },

      // 07 助眠混音播放器实时状态
      sleepPlayer: {
        playing: false,
        elapsedSec: 12 * 60 + 18, // 默认 12:18
        timerMin: 30,
        rain: 75,
        purr: 60,
        fire: 30,
        breathGuideOn: false,
        breathSecCount: 0 // 4-7-8 循环总秒数 0..18
      },

      // 09 煤球装扮衣橱
      wardrobeTab: 'all',
      equippedOutfit: 'moon_collar',
      previewOutfit: 'moon_collar',
      ownedOutfits: ['moon_collar', 'amber_headband', 'moon_pillow', 'star_trophy'],

      // 桌面端控制台折叠状态
      consoleCollapsed: false
    };
  }

  function loadInitialState() {
    const base = getDefaultState();
    try {
      const saved = global.localStorage.getItem(STORAGE_KEY);
      if (!saved) return base;
      const parsed = JSON.parse(saved);
      return Object.assign({}, base, parsed, {
        workout: Object.assign({}, base.workout, parsed.workout || {}),
        sleepPlayer: Object.assign({}, base.sleepPlayer, parsed.sleepPlayer || {})
      });
    } catch (_) {
      return base;
    }
  }

  MochiApp.state = loadInitialState();

  MochiApp.saveState = function () {
    try {
      global.localStorage.setItem(STORAGE_KEY, JSON.stringify(MochiApp.state));
    } catch (_) {
      // file:// 或隐私模式禁用存储时静默忽略
    }
  };

  MochiApp.resetState = function () {
    const fresh = getDefaultState();
    const keepCollapsed = MochiApp.state.consoleCollapsed;
    MochiApp.state = fresh;
    MochiApp.state.consoleCollapsed = keepCollapsed;
    MochiApp.saveState();
  };

  MochiApp.getOutfitById = function (id) {
    return (
      MochiApp.OUTFITS_DATA.find((o) => o.id === id) || MochiApp.OUTFITS_DATA[0]
    );
  };
})(window);
