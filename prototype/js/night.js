/* 04 助眠总览、07 播放器共用一条有结束时间的音频会话。 */
(function (A) {
  const timers = [15, 30, 60];
  const bars = [9, 14, 10, 22, 16, 27, 18, 12, 23, 31, 21, 12, 17, 26, 15, 21, 18, 29, 24, 15, 12, 24, 17, 22, 14, 10, 16, 8];
  const cover = `<img class="night-hero-img" src="${A.asset('scenes/scene_sleep_pillow.webp')}" alt="煤球抱着弯月抱枕"><div class="night-hero-fade"></div>`;
  const canSave = () => A.state.isLoggedIn && A.state.saveEnabled;
  const isActive = () => Boolean(A.state.sleepPlayer?.id);

  function initial(timerMin = 30) {
    return { timerMin, id: null, startAt: null, seconds: 0, status: 'idle', saveAllowed: false, interrupted: false };
  }

  function player() {
    if (!A.state.sleepPlayer) A.state.sleepPlayer = initial();
    return A.state.sleepPlayer;
  }

  function refresh() {
    if (['sleep', 'sleep-player'].includes(A.state.activePage)) {
      const y = document.querySelector('#page-root .page-scroll')?.scrollTop;
      A.renderActivePage();
      if (y) document.querySelector('#page-root .page-scroll').scrollTop = y;
    } else {
      A.syncConsole?.();
    }
  }

  function checkpoint() {
    const p = A.state.sleepPlayer;
    if (!p?.id) return;
    if (p.status === 'playing') p.seconds = A.audio.elapsed();
    if (p.saveAllowed && canSave()) A.saveState();
  }

  function end(reason) {
    const p = player();
    const totalSec = p.timerMin * 60;
    const id = p.id;
    if (reason === 'finished') p.seconds = totalSec;
    else if (reason === 'manual' && p.status === 'playing') p.seconds = A.audio.elapsed();
    A.audio.stop();
    p.id = null;
    p.status = 'ended';
    p.seconds = Math.floor(p.seconds);
    p.interrupted = reason === 'interrupted';
    p.savedId = null;
    if (id && p.seconds >= 300 && p.saveAllowed && canSave()) {
      const record = { id, startAt: p.startAt, seconds: p.seconds, totalSec, interrupted: p.interrupted };
      if (A.saveActivity('sessions', record)) p.savedId = id;
    }
    p.saveAllowed = false;
    A.saveState();
    // 夜间安静结束。无登录弹窗，无奖励弹窗，允许用户主动再听一段。
    refresh();
  }

  function recover() {
    const p = A.state.sleepPlayer;
    if (!p) return;
    // 浏览器重新加载后音频源已销毁，只能按最近一次确认的进度结算。
    if (p.id && p.saveAllowed && canSave()) end('interrupted');
    else reset();
  }

  function reset() {
    A.audio.stop();
    A.state.sleepPlayer = null;
  }

  function forget() {
    const p = A.state.sleepPlayer;
    if (!p) return;
    if (p.id) p.saveAllowed = false;
    else reset();
  }

  function pause(interrupted = false) {
    const p = player();
    if (p.status !== 'playing') return;
    p.seconds = A.audio.elapsed();
    if (p.seconds >= p.timerMin * 60) return end('finished');
    A.audio.stop();
    p.interrupted = interrupted;
    p.status = 'paused';
    checkpoint();
    refresh();
  }

  async function start() {
    const p = player();
    if (p.status === 'playing' || p.status === 'loading') return;
    if (!p.id) Object.assign(p, initial(p.timerMin), { savedId: null });
    p.status = 'loading';
    refresh();
    try {
      const started = await A.audio.play(p.seconds, p.timerMin * 60, () => end('finished'), () => pause(true));
      if (!started || A.state.sleepPlayer !== p || p.status !== 'loading') return;
    } catch {
      if (A.state.sleepPlayer !== p || p.status !== 'loading') return;
      p.status = 'failed';
      refresh();
      return;
    }
    if (!p.id) {
      p.id = 'rain-' + Date.now() + '-' + Math.random().toString(36).slice(2);
      p.startAt = A.now();
      p.saveAllowed = canSave();
    }
    p.status = 'playing';
    p.interrupted = false;
    checkpoint();
    refresh();
  }

  function play() {
    if (A.state.activePage !== 'sleep-player') A.navigateTo('sleep-player');
    return start();
  }

  function fastForward() {
    if (!isActive()) return false;
    end('finished');
    return true;
  }

  function tick() {
    const p = A.state.sleepPlayer;
    if (p?.status !== 'playing') return;
    const before = Math.floor(p.seconds);
    p.seconds = A.audio.elapsed();
    const now = Math.floor(p.seconds);
    if (now >= p.timerMin * 60) return end('finished');
    if (now === before) return;
    if (Math.floor(now / 5) !== Math.floor(before / 5)) checkpoint();
    if (!['sleep', 'sleep-player'].includes(A.state.activePage)) return;
    const elapsed = document.getElementById('player-elapsed');
    if (elapsed) elapsed.textContent = A.formatTime(now);
    const row = document.getElementById('player-wave-bars');
    if (row) {
      const lit = litBars(p);
      Array.from(row.children).forEach((bar, i) => bar.classList.toggle('lit', i < lit));
    }
  }

  function selectTimer(minutes) {
    if (!timers.includes(minutes) || minutes === player().timerMin) return;
    if (isActive()) {
      A.showModal(`
        <section class="sheet-card dark-modal">
          <div class="sheet-handle"></div>
          <div class="sheet-title">要先结束这段播放吗？</div>
          <p class="night-confirm-hint">这段播放会停止。选好 ${minutes} 分钟后，点播放从头开始。</p>
          <button class="modal-primary-btn" data-action="night-replace" data-min="${minutes}">停止并选 ${minutes} 分钟</button>
          <button class="modal-secondary-btn night-cancel" data-action="close-modal">保持当前定时</button>
        </section>`, { sheet: true });
      return;
    }
    A.state.sleepPlayer = initial(minutes);
    refresh();
  }

  function action(name, el) {
    switch (name) {
      case 'night-stretch': A.training.start('stretch'); break;
      case 'night-open': A.navigateTo('sleep-player'); break;
      case 'night-journal': A.navigateTo('sleep-report'); break;
      case 'night-permission': A.account.requestSave(refresh); break;
      case 'night-toggle':
        if (player().status === 'playing') pause();
        else if (A.state.activePage === 'sleep-player' || isActive()) start();
        else play();
        break;
      case 'night-stop': end('manual'); break;
      case 'night-timer': selectTimer(Number(el.dataset.min)); break;
      case 'night-replace':
        A.closeModal();
        if (isActive()) end('manual');
        selectTimer(Number(el.dataset.min));
        break;
      default: return false;
    }
    return true;
  }

  function litBars(p) {
    return Math.ceil(p.seconds * bars.length / (p.timerMin * 60));
  }

  function waveform(p, mini = false) {
    const lit = litBars(p);
    return `<span class="${mini ? 'sleep-mini-progress-bars' : 'player-wave-bars'}" id="player-wave-bars" aria-hidden="true">
      ${bars.map((h, i) => `<span class="wave-bar-col ${i < lit ? 'lit' : ''}" style="height:${mini ? Math.round(h * 0.42) : h}px"></span>`).join('')}
    </span>`;
  }

  function playButton(p, mini = false) {
    const on = p.status === 'playing';
    const label = { idle: '播放', playing: '暂停', loading: '正在加载', paused: '继续播放', ended: '重新播放', failed: '重试播放' }[p.status];
    return `<button class="${mini ? 'sleep-mini-play-btn' : 'player-play-btn'}" id="sleep-play-btn"
      data-action="night-toggle" aria-label="${label}" ${p.status === 'loading' ? 'disabled' : ''}>
      ${on ? A.Icons.pause(mini ? 22 : 34) : A.Icons.play(mini ? 22 : 34)}
    </button>`;
  }

  function permission() {
    return `<button class="night-permission" data-action="night-permission">${A.state.isLoggedIn ? '开启记录保存' : '登录保留记录'}<span aria-hidden="true">›</span></button>`;
  }

  function summary(p) {
    if (p.status === 'loading') return '正在准备雨声…';
    if (p.status === 'failed') return '音频未能播放，点播放重试';
    if (p.status === 'paused') return p.interrupted ? '播放已中断，点播放继续' : '已暂停';
    if (p.status === 'ended') {
      if (p.interrupted) return '上次播放已中断';
      return p.seconds === p.timerMin * 60 ? '定时结束，晚安' : '已停止播放';
    }
    return p.status === 'playing' ? '正在播放' : '放松思绪，伴你入梦';
  }

  function miniPlayer(p) {
    const progress = p.id || p.status === 'ended';
    return `<section class="card sleep-mini-player ${p.status === 'playing' ? 'night-playing' : ''}">
      <button class="night-open" data-action="night-open" aria-label="进入助眠播放器，选择时长">
        <span class="sleep-mini-wave-box" aria-hidden="true">
          ${[8,16,24,14,9].map((h, i) => `<span class="mini-bar" style="height:${h}px;animation-delay:${-i * 0.23}s"></span>`).join('')}
        </span>
        <span class="sleep-mini-meta">
          <span class="sleep-mini-title">雨声与猫呼噜${progress ? '' : ' · ' + p.timerMin + ' 分钟'}</span>
          <span class="sleep-mini-sub">${p.status === 'idle' ? '轻触选择播放时长' : summary(p)}
            ${progress ? `<span class="num"><span id="player-elapsed">${A.formatTime(p.seconds)}</span> / ${A.formatTime(p.timerMin * 60)}</span>` : ''}
          </span>
          ${waveform(p, true)}
        </span>
      </button>
      ${playButton(p, true)}
    </section>`;
  }

  function journalCard() {
    const day = A.dayKey();
    const entry = A.records().journals[day];
    const { stretchSec, playSec } = A.nightSummary(day);
    const facts = [];
    if (entry?.bedAt && entry?.wakeAt) {
      const minutes = Math.floor((entry.wakeAt - entry.bedAt) / 60000);
      facts.push('卧床 ' + (minutes >= 60 ? Math.floor(minutes / 60) + ' 小时' : '') +
        (minutes % 60 ? ' ' + minutes % 60 + ' 分' : ''));
    } else {
      if (stretchSec) facts.push('拉伸 ' + Math.floor(stretchSec / 60) + ' 分钟');
      if (playSec) facts.push('听雨 ' + Math.floor(playSec / 60) + ' 分钟');
    }
    return `<section class="card night-journal">
      <button class="night-journal-open" data-action="night-journal">
      <span class="night-journal-head"><span>${A.Icons.moon(true)} 昨晚记录</span><span>近 7 天 <b aria-hidden="true">›</b></span></span>
      <span class="night-journal-body">
        <span>
          <strong>${entry ? A.moodLabel(entry.mood) + (entry.pending ? ' · 待同步' : '') : '昨晚休息得怎么样？'}</strong>
          <small>${facts.join(' · ') || (entry ? '今天的晨记已记下' : '选一个醒来时的感受')}</small>
        </span>
        <span class="night-journal-link">${entry ? '查看晨记' : '记一下'}</span>
      </span>
      </button>
      ${A.trends.moods()}
    </section>`;
  }

  function overview(p) {
    return `<div class="page-shell theme-night night-overview">
      ${A.renderCapsule()}
      <div class="page-scroll has-tabbar">
        <section class="night-hero-banner">
          ${cover}
          <div class="night-hero-title-wrap">
            <h1 class="night-hero-title">安心好眠</h1>
            <p class="night-hero-sub">今晚好好休息</p>
            <div class="night-hero-dash"></div>
          </div>
        </section>
        <div class="night-content-body">
          ${miniPlayer(p)}
          <button class="card night-stretch" data-action="night-stretch">
            <img src="${A.asset('ui/workout_stretch.webp')}" alt="">
            <span><strong>${p.id ? '拉伸' : '先拉伸'} 10 分钟</strong><small>留足空间，如有不适请停下</small></span>
            <span class="night-chevron" aria-hidden="true">${A.Icons.back()}</span>
          </button>
          ${journalCard()}
          ${!canSave() && !p.id ? `<div class="night-save-row">${permission()}</div>` : ''}
        </div>
      </div>
      ${A.renderTabbar('sleep', true)}
    </div>`;
  }

  function footer(p) {
    if (p.status === 'failed') return '请检查浏览器的音频权限后重试';
    if (p.status === 'ended') {
      const saved = p.savedId && A.records().sessions.find(s => s.id === p.savedId);
      if (saved?.pending) return '这段播放时长待同步';
      if (saved) return '听雨时长已保存，醒来后可以写晨记';
      if (p.seconds < 300) return '未满 5 分钟，这段不计入回顾';
      return '这段播放未保存';
    }
    if (p.status === 'loading') return '';
    if (!canSave() && !p.id) return permission();
    return (p.id ? p.saveAllowed : canSave()) ? '听满 5 分钟，结束后自动记录' : '仅本次体验，不保存播放记录';
  }

  function fullPlayer(p) {
    return `<div class="page-shell theme-night night-player">
      ${A.renderCapsule()}
      <button class="back-btn glass-circle" data-action="go-back" aria-label="返回">${A.Icons.back()}</button>
      <div class="page-scroll">
        <section class="player-hero">${cover}</section>
        <div class="player-main">
          <div class="player-track-info">
            <h1 class="player-track-title">雨声与猫呼噜</h1>
            <p class="player-track-sub" role="status">${summary(p)}</p>
          </div>
          <div class="player-waveform-row">
            <span class="player-time-txt num" id="player-elapsed">${A.formatTime(p.seconds)}</span>
            ${waveform(p)}
            <span class="player-time-txt num" id="player-total">${A.formatTime(p.timerMin * 60)}</span>
          </div>
          <section class="card night-timers">
            <div class="night-timer-label"><span>${A.Icons.alarm()}定时停止</span><small>最后 15 秒渐弱</small></div>
            <div class="night-timer-options" role="group" aria-label="播放时长">
              ${timers.map(m => `<button class="num" data-action="night-timer" data-min="${m}" aria-pressed="${p.timerMin === m}" ${p.status === 'loading' ? 'disabled' : ''}>${m} 分钟</button>`).join('')}
            </div>
          </section>
          <div class="night-controls">
            ${playButton(p)}
            ${p.id ? `<button class="night-stop" data-action="night-stop" aria-label="停止播放">${A.Icons.stopSquare()}停止</button>` : ''}
          </div>
          <div class="night-foot">
            <div class="night-save-row">${footer(p)}</div>
            <small>请保持页面打开，部分设备锁屏后会暂停</small>
          </div>
        </div>
      </div>
      <div class="home-indicator"></div>
    </div>`;
  }

  function render(pageId) {
    const p = player();
    return pageId === 'sleep' ? overview(p) : fullPlayer(p);
  }

  A.night = { render, action, play, tick, reset, forget, fastForward, checkpoint, recover, isActive };
})(window.MochiApp);
