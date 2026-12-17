/* 仅用于浏览器原型。体验时钟使用独立的内存账户，绝不把样例计时写入本地账户。 */
(function (A) {
  const KEY = 'meiqiu_habits_icon_edition_v1';
  const DAY = 86400000;
  const ZONE = 8 * 3600000;
  const empty = () => ({ workouts: [], sessions: [], journals: {}, equippedOutfit: 'moon_collar', trophy: false });
  const fresh = () => ({
    activePage: 'home', historyStack: ['home'], isLoggedIn: false, saveEnabled: false,
    agreedTerms: false, previewOutfit: 'moon_collar', skippedDay: '', demo: false,
    workout: null, sleepPlayer: null, offline: false, clockOffset: 0, consoleCollapsed: false
  });

  A.now = () => Date.now() + A.state.clockOffset;
  A.dayKey = (ms = A.now()) => new Date(ms + ZONE).toISOString().slice(0, 10);
  A.atTime = (key, time) => Date.parse(`${key}T${time}:00+08:00`);
  A.shiftDay = (key, days) => A.dayKey(A.atTime(key, '00:00') + days * DAY);
  A.timeText = ms => new Date(ms + ZONE).toISOString().slice(11, 16);
  A.formatTime = seconds => {
    const s = Math.max(0, Math.floor(seconds));
    return [Math.floor(s / 60), s % 60].map(n => String(n).padStart(2, '0')).join(':');
  };
  A.dateLabel = key => `${Number(key.slice(5, 7))}月${Number(key.slice(-2))}日`;
  A.weekday = key => '日一二三四五六'[new Date(key).getUTCDay()];
  A.recentDays = () => Array.from({length: 7}, (_, i) => A.shiftDay(A.dayKey(), i - 6));
  A.moods = { good: '睡得不错', fine: '一般', poor: '没休息好' };
  A.moodLabel = mood => A.moods[mood] || '';

  let account = empty();
  let consent = false;
  function load() {
    const s = fresh();
    try {
      const saved = JSON.parse(localStorage.getItem(KEY));
      if (saved && Array.isArray(saved.account?.workouts) && Array.isArray(saved.account.sessions) && saved.account.journals) {
        account = saved.account;
        consent = !!saved.consent;
        s.isLoggedIn = !!saved.isLoggedIn;
        s.saveEnabled = s.isLoggedIn && consent;
        s.skippedDay = saved.skippedDay || '';
        if (s.saveEnabled) {
          s.workout = saved.workout || null;
          s.sleepPlayer = saved.sleepPlayer || null;
        }
      }
    } catch (_) { /* 禁用存储时仍可使用计时和播放。 */ }
    return s;
  }
  A.state = load();
  A.records = () => A.state.isLoggedIn ? account : empty();
  A.saveState = () => {
    const s = A.state;
    if (s.demo) return true;
    try {
      localStorage.setItem(KEY, JSON.stringify({
        account, consent, isLoggedIn: s.isLoggedIn, skippedDay: s.skippedDay,
        workout: s.saveEnabled ? s.workout : null,
        sleepPlayer: s.saveEnabled && s.sleepPlayer?.saveAllowed && s.sleepPlayer.id ? s.sleepPlayer : null
      }));
      return true;
    } catch (_) { return false; }
  };

  // 修改只在本地写入成功后生效。待同步状态用于演示断网，无远程接口。
  function update(change) {
    const before = account;
    const draft = JSON.parse(JSON.stringify(account));
    change(draft);
    account = draft;
    if (A.saveState()) return true;
    account = before;
    return false;
  }
  A.loginLocal = () => {
    const s = A.state;
    s.isLoggedIn = true;
    s.saveEnabled = consent;
    if (A.saveState()) return true;
    s.isLoggedIn = s.saveEnabled = false;
    return false;
  };
  function discardPending(draft) {
    draft.workouts = draft.workouts.filter(r => !r.pending);
    draft.sessions = draft.sessions.filter(r => !r.pending);
    for (const key in draft.journals) if (draft.journals[key].pending) delete draft.journals[key];
  }
  A.setSaving = enabled => {
    if (!A.state.isLoggedIn) return false;
    const old = consent;
    consent = A.state.saveEnabled = !!enabled;
    if (!update(draft => { if (!enabled) discardPending(draft); })) {
      consent = A.state.saveEnabled = old;
      return false;
    }
    if (!enabled) A.night.forget();
    return true;
  };
  A.logoutLocal = (remove = false) => {
    const s = A.state;
    const prev = {...s}, wasAllowed = consent;
    Object.assign(s, {isLoggedIn:false, saveEnabled:false, agreedTerms:false, skippedDay:'', previewOutfit:'moon_collar'});
    if (remove) consent = false;
    if (!update(draft => remove ? Object.assign(draft, empty()) : discardPending(draft))) {
      Object.assign(s, prev);
      consent = wasAllowed;
      return false;
    }
    A.night.reset();
    A.training.reset();
    A.journal.reset();
    return true;
  };
  A.equip = id => {
    const item = A.OUTFITS_DATA.find(v => v.id === id);
    if (!A.state.isLoggedIn || !A.ownsOutfit(item, account)) return false;
    return update(draft => { draft.equippedOutfit = id; });
  };

  A.saveActivity = (kind, record) => {
    if (!A.state.saveEnabled || !['workouts','sessions'].includes(kind) || !record.id ||
        !Number.isFinite(record.seconds) || !Number.isFinite(record.startAt) || record.seconds < 300) return false;
    if (account[kind].some(item => item.id === record.id)) return true;
    const ok = update(draft => {
      draft[kind].push({...record, pending: A.state.offline});
      if (!A.state.offline) draft.trophy = true;
    });
    if (ok && kind === 'sessions') {
      if (['home','profile','wardrobe'].includes(A.state.activePage)) A.renderActivePage();
      if (A.state.activePage === 'sleep-report') A.journal.refreshSummary();
    }
    return ok;
  };
  A.saveJournal = (key, entry, source = key) => {
    if (!A.state.saveEnabled || !A.recentDays().includes(key) || !A.moodLabel(entry.mood)) return false;
    if (source !== key && account.journals[key]) return false;
    return update(draft => {
      if (source !== key) delete draft.journals[source];
      draft.journals[key] = {...entry, pending: A.state.offline};
    });
  };
  A.deleteActivity = (kind, id) => {
    if (!A.state.isLoggedIn || !['workouts','sessions','journals'].includes(kind)) return false;
    return update(draft => {
      if (kind === 'journals') delete draft.journals[id];
      else draft[kind] = draft[kind].filter(item => item.id !== id);
    });
  };
  A.syncPending = () => {
    if (!A.state.saveEnabled || A.state.offline) return true;
    const activities = [...account.workouts, ...account.sessions];
    if (![...activities, ...Object.values(account.journals)].some(r => r.pending)) return true;
    return update(draft => {
      if (activities.some(r => r.pending)) draft.trophy = true;
      for (const r of [...draft.workouts, ...draft.sessions, ...Object.values(draft.journals)]) r.pending = false;
    });
  };
  A.nightSummary = day => {
    const from = A.atTime(A.shiftDay(day,-1), '18:00'), until = A.atTime(day,'04:00');
    const total = rows => rows.reduce((n,r) => n + (!r.pending && r.startAt >= from && r.startAt < until ? r.seconds : 0), 0);
    const entries = A.records();
    return {stretchSec: total(entries.workouts.filter(r => r.type === 'stretch')), playSec: total(entries.sessions)};
  };

  // 只在主动打开「一周示例」时构造一份可编辑的内存记录。
  function sampleWeek(sunday) {
    const data = empty();
    const activities = [
      ['rope',14], ['run',18], ['kettlebell',10], ['strength',20],
      ['rope',15], ['run',14], ['walk',8]
    ];
    const moods = ['fine','poor','fine','good','fine','good','poor'];
    const times = [382,442,355,471,413,509,428];
    activities.forEach(([type,minutes],i) => {
      const date = A.shiftDay(sunday,i - 6);
      const course = A.QUICK_WORKOUTS.find(w => w.id === type);
      const wakeAt = A.atTime(date,'07:10');
      data.journals[date] = { mood:moods[i], bedAt:wakeAt - times[i] * 60000, wakeAt };
      data.workouts.push({ id:'sample-'+i, type, name:course.name, startAt:A.atTime(date,'08:20'),
        seconds:minutes*60, totalSec:course.minutes*60 });
    });
    data.trophy = true;
    return data;
  }

  // 切换时段只改变业务日期，正在进行的计时使用自身时钟。
  let real, anchor;
  A.useScenario = slot => {
    if (!A.state.demo && slot !== 'live') {
      real = { state: A.state, account, consent };
      anchor = A.dayKey();
      if (slot === 'week') anchor = A.shiftDay(anchor, -new Date(anchor).getUTCDay());
      account = slot === 'week' ? sampleWeek(anchor) : empty();
      consent = true;
      A.state = {...fresh(), demo:true, isLoggedIn:true, saveEnabled:true, consoleCollapsed:real.state.consoleCollapsed};
    } else if (slot === 'live' && real) {
      account = real.account;
      consent = real.consent;
      A.state = {...real.state, consoleCollapsed:A.state.consoleCollapsed};
      real = null;
    }
    if (A.state.demo) {
      const date = slot === 'morning' ? A.shiftDay(anchor, 1) : anchor;
      const time = {day:'12:30', week:'12:30', night:'22:30', morning:'07:30'}[slot];
      A.state.clockOffset = A.atTime(date, time) - Date.now();
      A.state.slot = slot;
    }
    A.state.activePage = slot === 'night' ? 'sleep' : slot === 'week' ? 'sport' : 'home';
    A.state.historyStack = [A.state.activePage];
  };
  A.resetDemo = () => {
    if (!A.state.demo) return;
    A.useScenario('live');
    A.useScenario('day');
  };
})(window.MochiApp);
