/* 03 运动 / 06 运动计时。周历、柱图和明细共用以开始日归属的记录。 */
(function (A) {
  const MIN_ACTIVE = 300;
  const HOLD_MS = 1500;
  const weekdays = '一二三四五六日';
  const course = id => A.QUICK_WORKOUTS.find(item => item.id === id);
  const duration = sec => [sec >= 60 ? `${Math.floor(sec / 60)} 分钟` : '', sec % 60 || !sec ? `${sec % 60} 秒` : ''].filter(Boolean).join(' ');
  let result = null; // 游客的未保存结果仅保留在本次结算页
  let resumedAt = null;
  let hold = null;

  function week() {
    const today = A.dayKey();
    const monday = A.shiftDay(today, -((new Date(today).getUTCDay() + 6) % 7));
    const days = Array.from(weekdays, (label, i) => {
      const key = A.shiftDay(monday, i);
      return { label, key, today: key === today, future: key > today, records: [], seconds: 0 };
    });
    for (const rec of A.records().workouts) {
      if (rec.seconds < MIN_ACTIVE) continue;
      const key = A.dayKey(rec.startAt);
      const day = days.find(d => d.key === key);
      if (!day || day.future) continue;
      day.records.push(rec);
      day.seconds += rec.seconds;
    }
    return days;
  }

  function dayButton(d, bar, tallest) {
    const minutes = Math.floor(d.seconds / 60);
    const height = d.seconds ? d.seconds / tallest : 0;
    const label = d.future ? '未到' : `${d.records.length} 次运动，${duration(d.seconds)}`;
    const dot = d.seconds ? A.Icons.check() : Number(d.key.slice(8));
    const content = bar ? `
      ${d.future ? '' : `<span class="sport-day-amount num">${minutes}</span>
        <span class="sport-bar-pill ${weekdays.indexOf(d.label) % 2 ? 'mint' : 'amber'}" style="height:calc(var(--bar-maximum, 58px) * ${height})"></span>`}
      <span class="sport-bar-label">${d.today ? '今' : d.label}</span>
    ` : `
      <span>${d.label}</span>
      <span class="week-dot-circle num ${d.seconds ? 'done' : ''}">${dot}</span>
    `;
    return `<button class="${bar ? 'sport-bar-col' : 'week-dot-item'}${d.today ? ' today' : ''}"
      data-action="train-day" data-day="${d.key}" aria-label="${A.dateLabel(d.key)}，周${d.label}，${label}"
      ${d.today ? 'aria-current="date"' : ''} ${d.future ? 'disabled' : ''}>${content}</button>`;
  }

  function sportPage() {
    const days = week();
    const total = days.reduce((sum, d) => sum + d.seconds, 0);
    const count = days.filter(d => d.seconds).length;
    const sessions = days.reduce((sum, d) => sum + d.records.length, 0);
    const tallest = Math.max(...days.map(d => d.seconds));
    const pending = days.some(d => d.records.some(r => r.pending));
    const hint = pending ? '有记录待同步' : count ? '点日期查看明细' : '本周还没有运动记录';
    return `<div class="page-shell theme-day training-page">
      ${A.renderCapsule()}
      <div class="page-scroll has-tabbar page-pad">
        <h1 class="page-top-title">运动打卡</h1>
        <div class="week-dots-row">${days.map(d => dayButton(d, false)).join('')}</div>
        <section class="card sport-goal-card">
          <div class="sport-goal-layout">
            <div class="sport-goal-left">
              <div class="sport-goal-label">本周打卡</div>
              <div class="sport-goal-value"><strong class="num">${count}</strong><span>天</span>
                ${count ? `<span>· 共 ${sessions} 次</span>` : ''}</div>
              <div class="sport-goal-tip">${count ? '每一步都算数，慢慢来' : '每次满 5 分钟就能打卡'}</div>
              <button class="sport-primary-cta" data-action="train-start" data-id="walk">
                轻松走 10 分钟 <span aria-hidden="true">→</span>
              </button>
            </div>
            <div class="sport-goal-right">
              <img class="sport-warmup-cat" src="${A.asset('ip/ip_sport_warmup.webp')}" alt="煤球戴上发带准备运动">
            </div>
          </div>
        </section>
        <div class="section-header-row">
          <span class="section-heading">快捷运动</span>
          <span class="train-safety">选开阔场地，感到不适就停下</span>
        </div>
        <section class="quick-workouts-grid">
          ${A.QUICK_WORKOUTS.map(w => `
            <button class="quick-workout-card" data-action="train-start" data-id="${w.id}">
              <span class="qw-icon-3d"><img src="${w.iconImg}" alt=""></span>
              <span class="qw-meta"><span class="qw-name">${w.name}</span>
                <span class="qw-dur num">${w.minutes} 分钟</span></span>
              <span class="qw-arrow" aria-hidden="true">›</span>
            </button>`).join('')}
        </section>
        <section class="card weekly-trend-card">
          <div class="trend-head-row">
            <div><div class="section-heading">本周运动时长</div>
              <div class="train-chart-hint">${hint}${!count ? A.trends.example() : ''}</div></div>
            <div class="trend-total-num num">${Math.floor(total / 60)} <span>分钟</span></div>
          </div>
          <div class="sport-bars-wrap">${days.map(d => dayButton(d, true, tallest)).join('')}</div>
        </section>
      </div>
      ${A.renderTabbar('sport')}
    </div>`;
  }

  function dayDetails(key) {
    const day = week().find(d => d.key === key);
    if (!day || day.future) return;
    day.records.sort((a, b) => b.startAt - a.startAt);
    A.showModal(`<div class="sheet-card train-details">
      <div class="sheet-handle"></div>
      <div class="sheet-title-row">
        <span class="sheet-title">${A.dateLabel(key)} · 周${day.label}</span>
        <button class="modal-close-x" data-action="close-modal" aria-label="关闭明细">×</button>
      </div>
      ${day.records.length ? `
        <div class="train-total">共 ${day.records.length} 次运动 · ${duration(day.seconds)}</div>
        ${day.records.map(rec => `<div class="train-entry">
          <img src="${course(rec.type).iconImg}" alt="">
          <div><strong>${course(rec.type).name} · ${duration(rec.seconds)}</strong>
            <small>${A.timeText(rec.startAt)} 开始 · ${rec.seconds < rec.totalSec ? '提前结束' : '完成计划'}${rec.pending ? ' · 待同步' : ''}</small></div>
          <button data-action="train-remove" data-id="${rec.id}">删除</button>
        </div>`).join('')}` : `
        <div class="train-empty"><img src="${A.asset('ip/ip_state_empty.webp')}" alt="">
          ${day.today ? '今天还没有保存运动记录' : '这天没有运动记录'}</div>
        ${day.today ? '<button class="modal-primary-btn" data-action="train-start" data-id="walk">轻松走 10 分钟</button>' : ''}`}
    </div>`, {sheet:true});
  }

  function removePrompt(id) {
    const rec = A.records().workouts.find(r => r.id === id);
    if (!rec) return;
    const key = A.dayKey(rec.startAt);
    A.showModal(`<div class="modal-card train-dialog">
      <h3>删除这次${course(rec.type).name}？</h3>
      <p>${A.dateLabel(key)} · ${duration(rec.seconds)}<br>删除后会更新打卡天数和运动时长。</p>
      <button class="modal-primary-btn" data-action="train-day" data-day="${key}">保留记录</button>
      <button class="modal-secondary-btn train-danger" data-action="train-delete" data-day="${key}" data-id="${id}">确认删除</button>
    </div>`, {onClose: () => dayDetails(key)});
  }

  function header(title) {
    return `${A.renderCapsule()}<header class="subpage-header">
      <button class="back-btn" data-action="train-back" aria-label="返回">${A.Icons.back()}</button>
      <span class="subpage-title">${title}</span>
    </header>`;
  }

  function cue(w, sec) {
    if (!w.running) return '已暂停，休息一会儿吧';
    if (sec < 30) return course(w.type).desc;
    if (w.totalSec - sec <= 60) return '最后一分钟，量力而行';
    if (sec >= w.totalSec / 2) return '过半啦，煤球陪你继续';
    return w.type === 'stretch' ? '慢慢舒展，轻轻呼吸' : '按自己的节奏来吧';
  }

  function timerPage(w) {
    const c = course(w.type);
    const seconds = elapsedSeconds(w);
    const bouncing = w.type === 'rope' || w.type === 'run';
    return `<div class="page-shell theme-day training-page">
      ${header(`${c.name} · ${w.running ? '进行中' : '已暂停'}`)}
      <div class="timer-page-body">
        <section class="card timer-stage-card">
          <div class="timer-bubble" id="timer-bubble-txt">${cue(w, seconds)}</div>
          <img class="timer-cat-img ${w.running ? bouncing ? 'bouncing' : 'train-float' : ''}"
            src="${c.timerImg || c.iconImg}" alt="陪你${c.name}的煤球">
          <div class="countdown-ring-wrap">
            <svg viewBox="0 0 178 178" aria-hidden="true">
              <defs><linearGradient id="timerRingGrad" x1="0%" x2="100%" y1="0%" y2="100%">
                <stop stop-color="#10B981"/><stop offset="55%" stop-color="#84CC16"/>
                <stop offset="100%" stop-color="#F59E0B"/>
              </linearGradient></defs>
              <circle cx="89" cy="89" r="77" fill="none" stroke="#eceef0" stroke-width="11"/>
              <circle id="timer-ring-circle" cx="89" cy="89" r="77" fill="none" stroke="url(#timerRingGrad)"
                stroke-width="11" pathLength="100" stroke-dasharray="100" stroke-linecap="round"
                stroke-dashoffset="${100 * seconds / w.totalSec}"/>
            </svg>
            <div class="countdown-center">
              <div class="countdown-digits num" id="timer-digits">${A.formatTime(w.totalSec - seconds)}</div>
              <div class="countdown-sub">剩余时间</div>
            </div>
          </div>
        </section>
        <section class="card train-times">
          <div>已计时<strong class="num" id="train-elapsed">${A.formatTime(seconds)}</strong></div>
          <div>计划时长<strong class="num">${A.formatTime(w.totalSec)}</strong></div>
        </section>
        <section class="timer-controls-row">
          <div class="timer-ctrl-col">
            <button class="ctrl-pause-btn" data-action="train-toggle" aria-label="${w.running ? '暂停' : '继续'}">
              ${w.running ? A.Icons.pause(28) : A.Icons.play(28)}
            </button>
            <span class="ctrl-caption">${w.running ? '暂停' : '继续'}</span>
          </div>
          <div class="timer-ctrl-col">
            <button class="ctrl-circle-sm ctrl-stop-btn" data-action="train-hold" aria-label="结束训练" aria-describedby="train-hold-label">
              ${A.Icons.stopSquare()}
              <svg class="train-hold-ring" viewBox="0 0 64 64" aria-hidden="true">
                <circle cx="32" cy="32" r="30" stroke="currentColor" stroke-width="4" fill="none" pathLength="100"/>
              </svg>
            </button>
            <span id="train-hold-label" class="ctrl-caption">长按结束</span>
          </div>
        </section>
      </div><div class="home-indicator"></div>
    </div>`;
  }

  function resultPage(rec) {
    const full = rec.seconds === rec.totalSec;
    const valid = rec.seconds >= MIN_ACTIVE;
    const saved = A.records().workouts.find(r => r.id === rec.id);
    const stretch = rec.type === 'stretch';
    const mascot = !valid ? 'ip_mood_happy' : saved && !saved.pending ? 'ip_sport_win' : 'ip_mood_victory';
    const status = !valid ? '不足 5 分钟，本次不计入打卡'
      : !saved ? '尚未保存，保存后将点亮周历'
      : saved.pending ? '已在本机记录 · 待同步'
      : result.unlocked ? '已打卡，解锁了冠军星光奖杯！' : '已保存到运动周历';
    return `<div class="page-shell theme-day training-page">
      ${header('本次运动')}
      <div class="page-scroll train-result">
        <section class="card train-summary">
          <img src="${A.asset(`ip/${mascot}.webp`)}" alt="煤球为你加油">
          <h2>${full ? '完成本次计划！' : valid ? '提前结束，也很棒！' : '歇一歇也很好'}</h2>
          <div class="train-summary-meta">${rec.name} · ${full ? '已完成' : '提前结束'}</div>
          <strong class="num">${A.formatTime(rec.seconds)}</strong>
          <span class="train-summary-status" role="status">${status}</span>
        </section>
        <div class="train-next">
          ${valid && !saved ? `<button class="modal-primary-btn" data-action="train-save">${A.state.isLoggedIn ? '保存本次记录' : '登录保存本次记录'}</button>` : ''}
          <button class="modal-primary-btn train-rain" data-action="train-rain">
            ${A.Icons.moon(true)}${stretch ? '听一会儿雨声' : '睡前放松 · 听雨声'}
          </button>
          <button class="modal-secondary-btn" data-action="train-back">返回${rec.from === 'sleep' ? '助眠' : rec.from === 'home' ? '今日' : '运动'}</button>
        </div>
      </div>
      <div class="home-indicator"></div>
    </div>`;
  }

  function render(pageId) {
    if (pageId === 'sport-timer') {
      if (result) return resultPage(result);
      if (A.state.workout) return timerPage(A.state.workout);
    }
    return sportPage();
  }

  // 只持久化上一段已确认时长。重载时不把离线间隔补进活动。
  function elapsedMs(w, now = Date.now()) {
    const current = w.running && resumedAt !== null ? Math.max(0, now - resumedAt) : 0;
    return Math.min(w.totalSec * 1000, w.elapsedMs + current);
  }

  const elapsedSeconds = w => Math.floor(elapsedMs(w) / 1000);
  const isActive = () => !!A.state.workout;

  function checkpoint() {
    const w = A.state.workout;
    if (!w) return;
    const now = Date.now();
    w.elapsedMs = elapsedMs(w, now);
    resumedAt = w.running ? now : null;
    if (A.state.isLoggedIn && A.state.saveEnabled) A.saveState();
  }

  function start(id) {
    const c = course(id);
    if (!c) return;
    if (isActive()) {
      A.showToast('请先结束当前运动');
      return;
    }
    A.closeModal();
    result = null;
    resumedAt = Date.now();
    A.state.workout = {
      id: window.crypto?.randomUUID?.() || `workout-${resumedAt}-${Math.random().toString(36).slice(2)}`,
      type: id, totalSec: c.minutes * 60, startAt: A.now(), from: A.state.activePage,
      elapsedMs: 0, running: true
    };
    A.navigateTo('sport-timer');
  }

  function tick() {
    const w = A.state.workout;
    if (!w?.running) return;
    const sec = elapsedSeconds(w);
    if (sec >= w.totalSec) return finish();
    if (Date.now() - resumedAt >= 5000) checkpoint();
    const digits = document.getElementById('timer-digits');
    const text = A.formatTime(w.totalSec - sec);
    if (!digits || digits.textContent === text) return;
    digits.textContent = text;
    document.getElementById('train-elapsed').textContent = A.formatTime(sec);
    document.getElementById('timer-bubble-txt').textContent = cue(w, sec);
    document.getElementById('timer-ring-circle').setAttribute('stroke-dashoffset', 100 * sec / w.totalSec);
  }

  function setRunning(running) {
    const w = A.state.workout;
    if (!w) return;
    const now = Date.now();
    w.elapsedMs = elapsedMs(w, now);
    if (w.elapsedMs >= w.totalSec * 1000) return finish();
    resumedAt = running ? now : null;
    w.running = running;
    A.saveState();
    A.renderActivePage();
  }

  function confirmEnd(recovering = false) {
    const w = A.state.workout;
    if (!w) return A.goBack();
    const wasRunning = w.running;
    setRunning(false);
    if (!isActive()) return;
    A.showModal(`<div class="modal-card train-dialog">
      <img src="${A.asset('ip/ip_sport_remind.webp')}" alt="">
      <h3>${recovering ? '继续上次的运动？' : '现在结束运动？'}</h3>
      <p>${course(w.type).name} · 已计时 ${A.formatTime(elapsedSeconds(w))}
        <br>${elapsedSeconds(w) >= MIN_ACTIVE ? '本次已满 5 分钟，可以打卡' : '每次计时满 5 分钟可打卡'}</p>
      <button class="modal-primary-btn" data-action="train-continue">继续训练</button>
      <button class="modal-secondary-btn" data-action="train-end">结束并查看结果</button>
    </div>`, { onClose: () => { if (wasRunning && A.state.workout === w) setRunning(true); } });
  }

  function saveResult() {
    if (!result || result.seconds < MIN_ACTIVE || !A.state.isLoggedIn || !A.state.saveEnabled) return;
    const {id,type,name,startAt,seconds,totalSec} = result;
    const alreadyOwned = A.records().trophy;
    const ok = A.saveActivity('workouts', {id,type,name,startAt,seconds,totalSec});
    if (!ok) A.showToast('保存失败，可重试');
    result.unlocked = !alreadyOwned && A.records().trophy;
  }

  function finish() {
    const w = A.state.workout;
    if (!w) return;
    cancelHold();
    A.closeModal();
    result = { ...w, name: course(w.type).name, seconds: elapsedSeconds(w) };
    A.state.workout = null;
    resumedAt = null;
    saveResult();
    A.saveState();
    A.renderActivePage();
  }

  function fastForward() {
    const w = A.state.workout;
    if (!w) return false;
    w.elapsedMs = w.totalSec * 1000;
    finish();
    return true;
  }

  function beforeLeave(targetPage) {
    if (A.state.activePage === 'sport-timer' && targetPage !== 'sport-timer') {
      if (isActive()) {
        confirmEnd();
        return false;
      }
      if (targetPage !== 'login') result = null;
    }
    return true;
  }

  function recover() {
    const w = A.state.workout;
    if (!w || !course(w.type) || !A.state.isLoggedIn || !A.state.saveEnabled) {
      A.state.workout = null;
      return false;
    }
    w.running = false;
    w.from = 'sport';
    A.state.activePage = 'sport-timer';
    A.state.historyStack = ['sport', 'sport-timer'];
    confirmEnd(true);
    return true;
  }

  function reset() {
    cancelHold();
    A.state.workout = null;
    result = null;
    resumedAt = null;
  }

  function cancelHold() {
    if (!hold) return;
    clearTimeout(hold.timer);
    hold.button.classList.remove('holding');
    hold = null;
  }

  // 触点移出后立即取消，避免仅依赖 click 或 pointerup 造成误结算。
  document.addEventListener('pointerdown', e => {
    const button = e.target.closest('[data-action="train-hold"]');
    if (!button || e.button !== 0 || !e.isPrimary || !isActive()) return;
    cancelHold();
    button.setPointerCapture(e.pointerId);
    button.style.setProperty('--hold-time', HOLD_MS + 'ms');
    button.classList.add('holding');
    hold = { button, pointerId: e.pointerId, timer: setTimeout(finish, HOLD_MS) };
  });
  document.addEventListener('pointermove', e => {
    if (!hold || hold.pointerId !== e.pointerId) return;
    const b = hold.button.getBoundingClientRect();
    if (e.clientX < b.left || e.clientX > b.right || e.clientY < b.top || e.clientY > b.bottom) cancelHold();
  });
  for (const event of ['pointerup','pointercancel','lostpointercapture']) {
    document.addEventListener(event, e => { if (hold?.pointerId === e.pointerId) cancelHold(); });
  }
  window.addEventListener('blur', cancelHold);
  document.addEventListener('visibilitychange', cancelHold);

  function action(name, el, event) {
    switch (name) {
      case 'train-start': start(el.dataset.id); break;
      case 'train-day': dayDetails(el.dataset.day); break;
      case 'train-remove': removePrompt(el.dataset.id); break;
      case 'train-delete':
        if (!A.deleteActivity('workouts', el.dataset.id)) {
          A.showToast('删除失败，请重试');
          break;
        }
        A.renderActivePage();
        dayDetails(el.dataset.day);
        break;
      case 'train-toggle':
        if (isActive()) setRunning(!A.state.workout.running);
        break;
      case 'train-back':
        if (isActive()) confirmEnd();
        else A.goBack();
        break;
      case 'train-continue':
        A.closeModal();
        setRunning(true);
        break;
      case 'train-end': finish(); break;
      case 'train-hold':
        if (!event.detail) confirmEnd();
        else A.showToast('长按 1.5 秒结束，或点返回确认');
        break;
      case 'train-save':
        A.account.requestSave(() => { saveResult(); A.renderActivePage(); });
        break;
      case 'train-rain':
        A.goBack();
        A.night.play();
        break;
      default: return false;
    }
    return true;
  }

  A.training = {render, action, start, tick, beforeLeave, recover, checkpoint, reset, fastForward, isActive};
})(window.MochiApp);
