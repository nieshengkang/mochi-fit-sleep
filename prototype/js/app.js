/* ==========================================================================
   应用主控制器：路由切换、全局事件委托、计时/音频实时循环与控制台同步
   ========================================================================== */
(function (global) {
  const MochiApp = (global.MochiApp = global.MochiApp || {});
  let toastTimer = null;
  let longPressTimer = null;
  let longPressFired = false;

  function formatMMSS(sec) {
    const s = Math.max(0, Math.floor(sec));
    const m = Math.floor(s / 60);
    const r = s % 60;
    return `${String(m).padStart(2, '0')}:${String(r).padStart(2, '0')}`;
  }

  MochiApp.showToast = function (msg) {
    const el = document.getElementById('toast-pill');
    if (!el) return;
    el.textContent = msg;
    el.classList.add('show');
    global.clearTimeout(toastTimer);
    toastTimer = global.setTimeout(() => {
      el.classList.remove('show');
    }, 2100);
  };

  function applyThemePref() {
    const screen = document.getElementById('phone-screen');
    if (!screen) return;
    screen.classList.remove('force-dark', 'force-light');
    if (MochiApp.state.themePref === 'dark') screen.classList.add('force-dark');
    if (MochiApp.state.themePref === 'light') screen.classList.add('force-light');
  }

  function updateViewportScale() {
    const wrapper = document.getElementById('phone-frame-wrapper');
    if (!wrapper) return;
    if (global.innerWidth <= 767) {
      wrapper.style.setProperty('--phone-scale', '1');
      return;
    }
    const availH = global.innerHeight - 28;
    const availW = global.innerWidth - 36;
    const scaleH = availH / 836;
    const scaleW = availW / 399;
    const scale = Math.min(1, scaleH, scaleW);
    wrapper.style.setProperty('--phone-scale', scale.toFixed(3));
  }

  MochiApp.syncConsole = function () {
    const s = MochiApp.state;
    const consoleEl = document.getElementById('dev-console');
    if (consoleEl) {
      consoleEl.classList.toggle('collapsed', Boolean(s.consoleCollapsed));
      const toggleBtn = document.getElementById('console-toggle-btn');
      if (toggleBtn) toggleBtn.textContent = s.consoleCollapsed ? '›' : '‹';
    }
    document.querySelectorAll('.console-nav-btn').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.page === s.activePage);
    });
    const beansEl = document.getElementById('console-beans-val');
    if (beansEl) beansEl.textContent = `✦ ${s.beans.toLocaleString()}`;
  };

  MochiApp.renderActivePage = function () {
    const screen = document.getElementById('phone-screen');
    if (!screen) return;
    const pageRoot = document.getElementById('page-root');
    if (!pageRoot) return;
    applyThemePref();
    pageRoot.innerHTML = MochiApp.renderPage(MochiApp.state.activePage);
    pageRoot.querySelectorAll('video[autoplay]').forEach((v) => {
      v.muted = true;
      v.playsInline = true;
      const p = v.play();
      if (p && typeof p.catch === 'function') p.catch(() => {});
    });
    MochiApp.syncConsole();
  };

  MochiApp.navigateTo = function (pageId, pushHistory = true) {
    if (!MochiApp.PAGES_META.some((p) => p.id === pageId)) return;
    const s = MochiApp.state;
    if (s.activePage !== pageId && pushHistory) {
      s.historyStack = s.historyStack || ['home'];
      if (s.historyStack[s.historyStack.length - 1] !== pageId) {
        s.historyStack.push(pageId);
      }
      if (s.historyStack.length > 16) s.historyStack.shift();
    }
    s.activePage = pageId;
    if (pageId === 'wardrobe') {
      s.previewOutfit = s.equippedOutfit;
    }
    MochiApp.saveState();
    MochiApp.renderActivePage();
  };

  MochiApp.goBack = function () {
    const s = MochiApp.state;
    if (s.historyStack && s.historyStack.length > 1) {
      s.historyStack.pop();
      const prev = s.historyStack[s.historyStack.length - 1];
      s.activePage = prev;
      MochiApp.saveState();
      MochiApp.renderActivePage();
      return;
    }
    const fallback = {
      'sport-timer': 'sport',
      'sleep-player': 'sleep',
      'sleep-report': 'sleep',
      wardrobe: 'profile'
    };
    MochiApp.navigateTo(fallback[s.activePage] || 'home', false);
  };

  function startWorkoutById(workoutId) {
    const all = [...MochiApp.QUICK_WORKOUTS, ...MochiApp.EXTRA_COURSES];
    const item = all.find((x) => x.id === workoutId) || MochiApp.QUICK_WORKOUTS[1];
    const totalSec = item.minutes * 60;
    const isDefaultRope = item.id === 'rope';
    MochiApp.state.workout = {
      id: item.id,
      name: item.name,
      totalSec,
      remainingSec: isDefaultRope ? 9 * 60 + 42 : totalSec,
      running: true,
      burnedKcal: isDefaultRope ? 186 : 0,
      heartRate: item.id === 'stretch' ? 92 : 126,
      reps: isDefaultRope ? 980 : 0,
      unitLabel: item.unitLabel,
      unitUnit: item.unitUnit,
      kcalPerMin: item.kcalPerMin,
      ratePerSec: item.ratePerSec,
      musicBeatOn: MochiApp.state.workout.musicBeatOn
    };
    MochiApp.closeModal();
    MochiApp.navigateTo('sport-timer');
  }

  /* 局部 DOM 实时刷新（避免全页重建导致滑块断触或图片闪烁） */
  function startRealtimeTick() {
    global.setInterval(() => {
      const s = MochiApp.state;

      // 06 运动计时器每秒真实倒计时与生理指标动态变化
      if (s.activePage === 'sport-timer' && s.workout.running) {
        const w = s.workout;
        if (w.remainingSec > 0) {
          w.remainingSec -= 1;
          w.burnedKcal += w.kcalPerMin / 60;
          w.reps += w.ratePerSec;
          const baseHr = w.id === 'stretch' ? 92 : 128;
          w.heartRate = baseHr + Math.floor(Math.sin(Date.now() / 1300) * 3 + (Math.random() * 2 - 1));
          if (w.musicBeatOn && w.remainingSec % 2 === 0) {
            MochiApp.audio.playSoftBeep(620, 0.045);
          }
          const digitsEl = document.getElementById('timer-digits');
          const kcalEl = document.getElementById('timer-kcal');
          const hrEl = document.getElementById('timer-hr');
          const repsEl = document.getElementById('timer-reps');
          const ringEl = document.getElementById('timer-ring-circle');
          if (digitsEl) digitsEl.textContent = formatMMSS(w.remainingSec);
          if (kcalEl) kcalEl.textContent = String(Math.round(w.burnedKcal));
          if (hrEl) hrEl.textContent = String(w.heartRate);
          if (repsEl) repsEl.textContent = String(Math.round(w.reps));
          if (ringEl) {
            const c = 2 * Math.PI * 77;
            const prog = w.totalSec > 0 ? w.remainingSec / w.totalSec : 0;
            ringEl.setAttribute('stroke-dashoffset', (c * (1 - prog)).toFixed(2));
          }
          if (w.remainingSec === 0) {
            w.running = false;
            handleFinishWorkout();
          }
        }
      }

      // 07 助眠混音播放器实时计时 + 4-7-8 呼吸引导状态机
      if (s.activePage === 'sleep-player') {
        const sp = s.sleepPlayer;
        if (sp.playing) {
          const total = sp.timerMin * 60;
          sp.elapsedSec = sp.elapsedSec >= total ? 0 : sp.elapsedSec + 1;
          const elapsedEl = document.getElementById('player-elapsed');
          if (elapsedEl) elapsedEl.textContent = formatMMSS(sp.elapsedSec);
          const bars = document.querySelectorAll('#player-wave-bars .wave-bar-col');
          if (bars.length) {
            const litCount = Math.max(1, Math.min(bars.length, Math.round((sp.elapsedSec / total) * bars.length)));
            bars.forEach((b, i) => {
              b.classList.toggle('lit', i < litCount);
              if (i < litCount) {
                const jitter = 10 + Math.round(Math.abs(Math.sin(Date.now() / 320 + i * 0.7)) * 18);
                b.style.height = `${jitter}px`;
              }
            });
          }
        }
        if (sp.breathGuideOn) {
          sp.breathSecCount = (sp.breathSecCount + 1) % 19;
          const secInCycle = sp.breathSecCount;
          let label = '吸气';
          let secLeft = 4 - secInCycle;
          let scale = 1.12;
          if (secInCycle >= 4 && secInCycle < 11) {
            label = '屏息';
            secLeft = 11 - secInCycle;
            scale = 1.15;
          } else if (secInCycle >= 11) {
            label = '呼气';
            secLeft = 19 - secInCycle;
            scale = 0.86;
          }
          const nameEl = document.getElementById('breath-phase-name');
          const secEl = document.getElementById('breath-phase-sec');
          const ringEl = document.getElementById('breath-ring');
          if (nameEl) nameEl.textContent = label;
          if (secEl) secEl.textContent = `${secLeft}s`;
          if (ringEl) ringEl.style.transform = `scale(${scale})`;
        }
      }
    }, 1000);
  }

  function handleFinishWorkout() {
    const s = MochiApp.state;
    const kcalEarned = Math.max(40, Math.round(s.workout.burnedKcal));
    s.workout.running = false;
    s.beans += 50;
    s.totalWorkouts += 1;
    s.weeklyKcal += kcalEarned;
    s.weeklyTrendTotal += kcalEarned;
    s.todayKcal += Math.round(kcalEarned * 0.5);
    s.todaySteps += 420;
    s.vitalityScore = Math.min(99, s.vitalityScore + 2);
    s.fridayDone = true;
    MochiApp.saveState();
    MochiApp.syncConsole();
    MochiApp.openWorkoutFinishModal({ name: s.workout.name, kcal: kcalEarned });
  }

  function handleActionClick(actionEl, e) {
    const action = actionEl.dataset.action;
    const s = MochiApp.state;

    switch (action) {
      case 'goto':
        MochiApp.navigateTo(actionEl.dataset.page);
        break;
      case 'go-back':
        MochiApp.goBack();
        break;
      case 'skip-login':
        s.isLoggedIn = false;
        MochiApp.navigateTo('home');
        MochiApp.showToast('已开启先逛逛体验模式');
        break;
      case 'toggle-agree':
        s.agreedTerms = !s.agreedTerms;
        MochiApp.saveState();
        MochiApp.renderActivePage();
        break;
      case 'open-legal':
        e.stopPropagation();
        MochiApp.openLegalModal(actionEl.dataset.doc);
        break;
      case 'accept-legal':
        s.agreedTerms = true;
        MochiApp.saveState();
        MochiApp.closeModal();
        MochiApp.renderActivePage();
        break;
      case 'wechat-login': {
        if (!s.agreedTerms) {
          const row = document.getElementById('agreement-row');
          if (row) {
            row.classList.remove('shake');
            void row.offsetWidth;
            row.classList.add('shake');
          }
          MochiApp.showToast('请先阅读并勾选《用户协议》与《隐私政策》');
          return;
        }
        const btn = document.getElementById('wechat-login-btn');
        if (btn) {
          btn.classList.add('loading');
          btn.innerHTML = '<span>微信授权登录中...</span>';
        }
        global.setTimeout(() => {
          s.isLoggedIn = true;
          MochiApp.saveState();
          MochiApp.navigateTo('home');
          MochiApp.showToast('欢迎回来，煤球铲屎官！');
        }, 720);
        break;
      }
      case 'poke-home-cat': {
        s.moodIndex = (s.moodIndex + 1) % MochiApp.MOOD_QUOTES.length;
        const mood = MochiApp.MOOD_QUOTES[s.moodIndex];
        const img = document.getElementById('home-cat-img');
        const bubble = document.getElementById('home-cat-bubble');
        if (img) {
          img.src = mood.img;
          img.classList.remove('popping');
          void img.offsetWidth;
          img.classList.add('popping');
        }
        if (bubble) bubble.textContent = mood.text;
        MochiApp.saveState();
        break;
      }
      case 'start-workout':
        startWorkoutById(actionEl.dataset.workoutId);
        break;
      case 'open-all-courses':
        MochiApp.openAllCoursesSheet();
        break;
      case 'select-sport-day':
        s.selectedSportDayIdx = Number(actionEl.dataset.idx);
        MochiApp.saveState();
        MochiApp.renderActivePage();
        break;
      case 'toggle-workout-pause': {
        s.workout.running = !s.workout.running;
        MochiApp.saveState();
        MochiApp.renderActivePage();
        break;
      }
      case 'toggle-workout-music':
        s.workout.musicBeatOn = !s.workout.musicBeatOn;
        if (s.workout.musicBeatOn) MochiApp.audio.playSoftBeep(580, 0.08);
        MochiApp.saveState();
        MochiApp.renderActivePage();
        MochiApp.showToast(s.workout.musicBeatOn ? '已开启节拍提示音' : '已静音节拍提示音');
        break;
      case 'finish-workout':
        if (longPressFired) {
          longPressFired = false;
          return;
        }
        handleFinishWorkout();
        break;
      case 'confirm-workout-finish':
        MochiApp.closeModal();
        MochiApp.navigateTo('sport');
        MochiApp.showToast('已记录本次运动，+50 活力豆到账！');
        break;
      case 'open-sleep-player-play':
        e.stopPropagation();
        s.sleepPlayer.playing = true;
        MochiApp.audio.setPlaying(true, s.sleepPlayer);
        MochiApp.saveState();
        MochiApp.navigateTo('sleep-player');
        break;
      case 'toggle-sleep-play':
        s.sleepPlayer.playing = !s.sleepPlayer.playing;
        MochiApp.audio.setPlaying(s.sleepPlayer.playing, s.sleepPlayer);
        MochiApp.saveState();
        MochiApp.renderActivePage();
        MochiApp.showToast(s.sleepPlayer.playing ? '已开启白噪音助眠混音' : '已暂停白噪音播放');
        break;
      case 'toggle-breath-guide':
        s.sleepPlayer.breathGuideOn = !s.sleepPlayer.breathGuideOn;
        s.sleepPlayer.breathSecCount = 0;
        MochiApp.saveState();
        MochiApp.renderActivePage();
        MochiApp.showToast(s.sleepPlayer.breathGuideOn ? '4-7-8 呼吸引导已开启' : '呼吸引导已关闭');
        break;
      case 'open-sleep-timer':
        MochiApp.openSleepTimerSheet();
        break;
      case 'pick-sleep-timer':
        s.sleepPlayer.timerMin = Number(actionEl.dataset.min);
        if (s.sleepPlayer.elapsedSec > s.sleepPlayer.timerMin * 60) {
          s.sleepPlayer.elapsedSec = 0;
        }
        MochiApp.saveState();
        MochiApp.closeModal();
        MochiApp.renderActivePage();
        MochiApp.showToast(`已设定 ${s.sleepPlayer.timerMin} 分钟后自动停止`);
        break;
      case 'toggle-bedtime':
        s.bedtimeEnabled = !s.bedtimeEnabled;
        MochiApp.saveState();
        MochiApp.renderActivePage();
        MochiApp.showToast(s.bedtimeEnabled ? `已开启 ${s.bedtime} 智能就寝提醒` : '已关闭就寝提醒');
        break;
      case 'open-bedtime-picker':
        MochiApp.openBedtimePickerSheet();
        break;
      case 'pick-bedtime':
        s.bedtime = actionEl.dataset.time;
        s.bedtimeEnabled = true;
        MochiApp.saveState();
        MochiApp.closeModal();
        MochiApp.renderActivePage();
        MochiApp.showToast(`就寝提醒已更新为 ${s.bedtime}`);
        break;
      case 'select-sleep-day':
        s.selectedSleepDayIdx = Number(actionEl.dataset.idx);
        MochiApp.saveState();
        MochiApp.renderActivePage();
        break;
      case 'open-sleep-poster':
        MochiApp.openSleepPosterModal();
        break;
      case 'save-poster-toast':
        MochiApp.closeModal();
        MochiApp.showToast('晚安睡眠海报已保存到相册');
        break;
      case 'open-badge-detail':
        MochiApp.openBadgeDetailModal(actionEl.dataset.badgeId);
        break;
      case 'open-all-badges':
        MochiApp.openAllBadgesModal();
        break;
      case 'toggle-wx-sync':
        s.wxStepsSync = !s.wxStepsSync;
        MochiApp.saveState();
        MochiApp.renderActivePage();
        MochiApp.showToast(s.wxStepsSync ? '已开启微信运动步数同步' : '已暂停同步微信运动');
        break;
      case 'open-watch-sync':
        MochiApp.openWatchSyncSheet();
        break;
      case 'select-watch':
        s.watchConnected = true;
        s.watchDevice = actionEl.dataset.device;
        MochiApp.saveState();
        MochiApp.closeModal();
        MochiApp.renderActivePage();
        MochiApp.showToast(`已同步 ${s.watchDevice}`);
        break;
      case 'open-theme-picker':
        MochiApp.openThemePickerSheet();
        break;
      case 'pick-theme':
        s.themePref = actionEl.dataset.theme;
        MochiApp.saveState();
        MochiApp.closeModal();
        MochiApp.renderActivePage();
        MochiApp.showToast('主题模式已更新');
        break;
      case 'filter-wardrobe':
        s.wardrobeTab = actionEl.dataset.tab;
        MochiApp.saveState();
        MochiApp.renderActivePage();
        break;
      case 'select-outfit': {
        const oid = actionEl.dataset.outfitId;
        if (s.ownedOutfits.includes(oid)) {
          s.previewOutfit = oid;
          MochiApp.saveState();
          MochiApp.renderActivePage();
        } else {
          MochiApp.openUnlockOutfitModal(oid);
        }
        break;
      }
      case 'confirm-unlock-outfit': {
        const oid = actionEl.dataset.outfitId;
        const item = MochiApp.getOutfitById(oid);
        if (s.beans >= item.price && !s.ownedOutfits.includes(oid)) {
          s.beans -= item.price;
          s.ownedOutfits.push(oid);
          s.previewOutfit = oid;
          s.equippedOutfit = oid;
          MochiApp.saveState();
          MochiApp.closeModal();
          MochiApp.renderActivePage();
          MochiApp.showToast(`解锁成功！「${item.name}」已穿戴`);
        }
        break;
      }
      case 'save-wardrobe': {
        s.equippedOutfit = s.previewOutfit;
        const item = MochiApp.getOutfitById(s.equippedOutfit);
        MochiApp.saveState();
        MochiApp.renderActivePage();
        MochiApp.showToast(`已保存穿搭「${item.name}」并同步头像`);
        break;
      }
      case 'open-capsule-menu':
        MochiApp.openCapsuleMenu();
        break;
      case 'preview-state':
        MochiApp.openSystemStateModal(actionEl.dataset.state);
        break;
      case 'retry-system-state': {
        const type = actionEl.dataset.state;
        MochiApp.closeModal();
        if (type === 'error') {
          MochiApp.showToast('网络恢复，数据已重新同步');
        } else {
          MochiApp.navigateTo('sport');
        }
        break;
      }
      case 'reset-demo':
        MochiApp.audio.setPlaying(false, s.sleepPlayer);
        MochiApp.resetState();
        MochiApp.closeModal();
        MochiApp.renderActivePage();
        MochiApp.showToast('已重置为初始演示数据');
        break;
      case 'toggle-console':
        s.consoleCollapsed = !s.consoleCollapsed;
        MochiApp.saveState();
        MochiApp.syncConsole();
        break;
      case 'close-modal':
        MochiApp.closeModal();
        break;
      default:
        break;
    }
  }

  function bindEvents() {
    document.addEventListener('click', (e) => {
      const overlay = document.getElementById('modal-overlay');
      if (e.target === overlay) {
        MochiApp.closeModal();
        return;
      }
      const actionEl = e.target.closest('[data-action]');
      if (!actionEl) return;
      handleActionClick(actionEl, e);
    });

    // 07 白噪音混音滑块实时拖拽与 Web Audio 音量联动
    document.addEventListener('input', (e) => {
      const slider = e.target.closest('.mix-slider');
      if (!slider) return;
      const track = slider.dataset.track;
      const val = Number(slider.value);
      MochiApp.state.sleepPlayer[track] = val;
      slider.style.setProperty('--slider-pct', `${val}%`);
      const pctEl = document.getElementById(`mix-pct-${track}`);
      if (pctEl) pctEl.textContent = `${val}%`;
      MochiApp.audio.syncMix(MochiApp.state.sleepPlayer);
      MochiApp.saveState();
    });

    // 06 结束按钮长按体验增强（同时支持单击直接触发与 650ms 长按触发）
    document.addEventListener('pointerdown', (e) => {
      const stopBtn = e.target.closest('[data-action="finish-workout"]');
      if (!stopBtn) return;
      longPressFired = false;
      global.clearTimeout(longPressTimer);
      longPressTimer = global.setTimeout(() => {
        longPressFired = true;
        handleFinishWorkout();
      }, 650);
    });

    document.addEventListener('pointerup', () => {
      global.clearTimeout(longPressTimer);
    });

    global.addEventListener('resize', updateViewportScale);
  }

  document.addEventListener('DOMContentLoaded', () => {
    updateViewportScale();
    bindEvents();
    MochiApp.renderActivePage();
    startRealtimeTick();
  });
})(window);
