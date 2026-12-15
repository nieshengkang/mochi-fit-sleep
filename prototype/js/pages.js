/* ==========================================================================
   9 页高保真渲染器（含双圆环、阶梯睡眠阶段 SVG、柱状图、衣橱与统一 4-Tab）
   ========================================================================== */
(function (global) {
  const MochiApp = (global.MochiApp = global.MochiApp || {});

  function formatMMSS(sec) {
    const s = Math.max(0, Math.floor(sec));
    const m = Math.floor(s / 60);
    const r = s % 60;
    return `${String(m).padStart(2, '0')}:${String(r).padStart(2, '0')}`;
  }

  function renderCapsule() {
    return `<div class="wx-capsule" data-action="open-capsule-menu" role="button" aria-label="小程序菜单">${MochiApp.Icons.capsule()}</div>`;
  }

  function renderTabbar(activeId) {
    const tabs = [
      { id: 'home', label: '今日', icon: MochiApp.Icons.home(activeId === 'home') },
      { id: 'sport', label: '运动', icon: MochiApp.Icons.runner() },
      { id: 'sleep', label: '助眠', icon: MochiApp.Icons.moon(activeId === 'sleep') },
      { id: 'profile', label: '我的', icon: MochiApp.Icons.user(activeId === 'profile') }
    ];
    return `
      <nav class="bottom-tabbar" aria-label="主导航">
        ${tabs
          .map(
            (t) => `
          <button class="tab-item ${activeId === t.id ? 'active' : ''}" data-action="goto" data-page="${t.id}">
            ${t.icon}
            <span>${t.label}</span>
            <i class="tab-dot"></i>
          </button>`
          )
          .join('')}
      </nav>
      <div class="home-indicator"></div>
    `;
  }

  /* 02 首页双圆环 SVG 生成器 */
  function buildRingSvg(percent, color, trackColor) {
    const r = 48;
    const c = 2 * Math.PI * r;
    const offset = c * (1 - Math.max(0, Math.min(1, percent)));
    return `
      <svg width="118" height="118" viewBox="0 0 118 118" style="transform: rotate(-90deg);">
        <circle cx="59" cy="59" r="${r}" fill="none" stroke="${trackColor}" stroke-width="10"/>
        <circle cx="59" cy="59" r="${r}" fill="none" stroke="${color}" stroke-width="10"
          stroke-linecap="round" stroke-dasharray="${c.toFixed(2)}" stroke-dashoffset="${offset.toFixed(2)}"
          style="transition: stroke-dashoffset 0.55s cubic-bezier(0.22,1,0.36,1);"/>
      </svg>
    `;
  }

  /* 04 睡眠阶段阶梯波纹 SVG（对齐 04_sleep_sanctuary.png） */
  function buildHypnogramSvg() {
    const bars = [
      { x: 0, w: 30, y: 18, h: 48, grad: 'url(#hypPurple)' },
      { x: 30, w: 28, y: 38, h: 28, grad: 'url(#hypDeep)' },
      { x: 58, w: 36, y: 18, h: 48, grad: 'url(#hypBlue)' },
      { x: 94, w: 34, y: 2, h: 64, grad: 'url(#hypAmber)' },
      { x: 128, w: 28, y: 26, h: 40, grad: 'url(#hypBlue)' },
      { x: 156, w: 24, y: 38, h: 28, grad: 'url(#hypDeep)' },
      { x: 180, w: 32, y: 18, h: 48, grad: 'url(#hypBlue)' },
      { x: 212, w: 34, y: 2, h: 64, grad: 'url(#hypAmber)' },
      { x: 246, w: 28, y: 22, h: 44, grad: 'url(#hypBlue)' },
      { x: 274, w: 36, y: 18, h: 48, grad: 'url(#hypPurple)' }
    ];
    return `
      <svg viewBox="0 0 310 86" width="100%" height="86" aria-label="睡眠阶段分布图">
        <defs>
          <linearGradient id="hypPurple" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stop-color="#A78BFA"/>
            <stop offset="100%" stop-color="#6D28D9" stop-opacity="0.22"/>
          </linearGradient>
          <linearGradient id="hypDeep" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stop-color="#6366F1" stop-opacity="0.7"/>
            <stop offset="100%" stop-color="#312E81" stop-opacity="0.18"/>
          </linearGradient>
          <linearGradient id="hypBlue" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stop-color="#93C5FD"/>
            <stop offset="100%" stop-color="#3B82F6" stop-opacity="0.2"/>
          </linearGradient>
          <linearGradient id="hypAmber" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stop-color="#FDE047"/>
            <stop offset="100%" stop-color="#F59E0B" stop-opacity="0.2"/>
          </linearGradient>
        </defs>
        <g stroke="rgba(148,163,184,0.16)" stroke-dasharray="2 3">
          <line x1="65" y1="4" x2="65" y2="68"/>
          <line x1="138" y1="4" x2="138" y2="68"/>
          <line x1="212" y1="4" x2="212" y2="68"/>
        </g>
        ${bars
          .map(
            (b) =>
              `<rect x="${b.x}" y="${b.y}" width="${b.w}" height="${b.h}" rx="7" fill="${b.grad}"/>`
          )
          .join('')}
        <line x1="0" y1="68" x2="310" y2="68" stroke="rgba(148,163,184,0.2)"/>
        <g fill="#94A3B8" font-size="10" font-family="var(--font-num)">
          <text x="0" y="82">22:30</text>
          <text x="64" y="82" text-anchor="middle">00:00</text>
          <text x="138" y="82" text-anchor="middle">02:00</text>
          <text x="212" y="82" text-anchor="middle">04:00</text>
          <text x="310" y="82" text-anchor="end">06:30</text>
        </g>
      </svg>
    `;
  }

  /* 06 渐变倒计时圆环 SVG */
  function buildTimerRingSvg(remaining, total) {
    const r = 77;
    const c = 2 * Math.PI * r;
    const progress = total > 0 ? Math.max(0, Math.min(1, remaining / total)) : 0;
    const offset = c * (1 - progress);
    return `
      <svg width="178" height="178" viewBox="0 0 178 178" style="transform: rotate(-90deg);">
        <defs>
          <linearGradient id="timerRingGrad" x1="0%" y1="0%" x2="100%" y2="100%">
            <stop offset="0%" stop-color="#10B981"/>
            <stop offset="55%" stop-color="#84CC16"/>
            <stop offset="100%" stop-color="#F59E0B"/>
          </linearGradient>
        </defs>
        <circle cx="89" cy="89" r="${r}" fill="none" stroke="rgba(161,161,170,0.22)" stroke-width="11"/>
        <circle id="timer-ring-circle" cx="89" cy="89" r="${r}" fill="none" stroke="url(#timerRingGrad)" stroke-width="11"
          stroke-linecap="round" stroke-dasharray="${c.toFixed(2)}" stroke-dashoffset="${offset.toFixed(2)}"
          style="transition: stroke-dashoffset 0.35s linear;"/>
      </svg>
    `;
  }

  MochiApp.renderPage = function (pageId) {
    const s = MochiApp.state;
    const I = MochiApp.Icons;

    switch (pageId) {
      /* ---------------- 01 欢迎登录页 ---------------- */
      case 'login':
        return `
          <div class="page-shell theme-day">
            ${renderCapsule()}
            <div class="login-page">
              <div class="login-top-bar">
                <button class="skip-link" data-action="skip-login">先逛逛</button>
              </div>

              <div class="login-hero">
                <div class="login-halo-stage">
                  <div class="login-halo-circle"></div>
                  <span class="login-deco-icon login-deco-moon">
                    <svg width="30" height="30" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round">
                      <path d="M20.5 14.5A8.5 8.5 0 0 1 9.5 3.5a8.5 8.5 0 1 0 11 11z"/>
                    </svg>
                  </span>
                  <span class="login-deco-icon login-deco-bolt">
                    <svg width="28" height="28" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round">
                      <path d="M13 2L4 14h7l-1 8 9-12h-7l1-8z"/>
                    </svg>
                  </span>
                  <span class="login-deco-icon login-deco-star">
                    <svg width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round">
                      <path d="M12 3l2.2 6.8L21 12l-6.8 2.2L12 21l-2.2-6.8L3 12l6.8-2.2L12 3z"/>
                    </svg>
                  </span>
                  <img class="login-cat-img" src="../assets/ip/ip_master.webp" alt="煤球主形象">
                </div>

                <h1 class="login-title">煤球运动睡眠助手</h1>
                <p class="login-subtitle">白天轻盈运动，夜晚安心好眠</p>
              </div>

              <div class="login-actions">
                <button id="wechat-login-btn" class="wechat-login-btn" data-action="wechat-login">
                  ${I.wechatBubbles()}
                  <span>微信一键登录</span>
                </button>
                <div id="agreement-row" class="agreement-row">
                  <button class="agree-checkbox ${s.agreedTerms ? 'checked' : ''}" data-action="toggle-agree" aria-label="同意协议">
                    ${s.agreedTerms ? I.check() : ''}
                  </button>
                  <span>我已阅读并同意 <span class="agree-link" data-action="open-legal" data-doc="agreement">《用户协议》</span> 与 <span class="agree-link" data-action="open-legal" data-doc="privacy">《隐私政策》</span></span>
                </div>
              </div>
            </div>
            <div class="home-indicator"></div>
          </div>
        `;

      /* ---------------- 02 首页 · 今日状态舱 ---------------- */
      case 'home': {
        const mood = MochiApp.MOOD_QUOTES[s.moodIndex % MochiApp.MOOD_QUOTES.length];
        const stepPct = s.todaySteps / s.stepGoal;
        const sleepPct = 7.75 / 9.0;
        return `
          <div class="page-shell theme-day">
            ${renderCapsule()}
            <div class="page-scroll has-tabbar page-pad">
              <header class="home-header">
                <div class="home-greeting">早安 ${I.sun()}</div>
                <div class="home-date">12月15日 周二</div>
              </header>

              <section class="vitality-hero-card">
                <div class="vitality-left">
                  <div>
                    <div class="vitality-slogan">动得轻盈，<br>睡得香甜</div>
                    <div class="vitality-accent-bar"></div>
                    <div class="vitality-score-box">
                      <div class="vitality-score-label">今日活力分</div>
                      <div class="vitality-score-num num">${s.vitalityScore}</div>
                    </div>
                  </div>
                  <div class="vitality-pillars">
                    <div class="pillar-item">
                      <span style="color:#F59E0B">${I.heart()}</span>
                      <span>轻运动</span>
                    </div>
                    <div class="pillar-item">
                      <span style="color:#10B981">${I.leaf()}</span>
                      <span>好心情</span>
                    </div>
                    <div class="pillar-item">
                      <span style="color:#8B5CF6">${I.sparkle(16)}</span>
                      <span>深睡眠</span>
                    </div>
                  </div>
                </div>

                <div class="vitality-right" data-action="poke-home-cat" role="button" aria-label="点击煤球互动">
                  <div class="speech-bubble" id="home-cat-bubble">${mood.text}</div>
                  <img class="home-cat-img" id="home-cat-img" src="${mood.img}" alt="煤球日常情绪">
                </div>
              </section>

              <section class="rings-grid">
                <div class="card ring-stat-card" data-action="goto" data-page="sport">
                  <div class="ring-card-head">
                    <div class="ring-card-title">
                      <span style="color:#10B981">${I.runner()}</span>
                      <span>今日步数</span>
                    </div>
                    <span class="ring-card-link">今日 &gt;</span>
                  </div>
                  <div class="ring-svg-wrap">
                    ${buildRingSvg(stepPct, '#10B981', 'rgba(16,185,129,0.16)')}
                    <div class="ring-center-text">
                      <div class="ring-main-num num">${s.todaySteps.toLocaleString()}</div>
                      <div class="ring-sub-num num">/ ${s.stepGoal.toLocaleString()} 步</div>
                    </div>
                  </div>
                  <div class="ring-card-foot">
                    ${I.shoe()}
                    <strong class="num">${s.todayKcal}</strong>
                    <span>千卡</span>
                  </div>
                </div>

                <div class="card ring-stat-card" data-action="goto" data-page="sleep">
                  <div class="ring-card-head">
                    <div class="ring-card-title">
                      <span style="color:#8B5CF6">${I.moon(true)}</span>
                      <span>昨晚睡眠</span>
                    </div>
                    <span class="ring-card-link">今日 &gt;</span>
                  </div>
                  <div class="ring-svg-wrap">
                    ${buildRingSvg(sleepPct, '#8B5CF6', 'rgba(139,92,246,0.16)')}
                    <div class="ring-center-text">
                      <div class="ring-duration-text num"><strong>7</strong>小时<strong>45</strong>分</div>
                    </div>
                  </div>
                  <div class="ring-card-foot">
                    <span>睡眠评分</span>
                    <strong class="num purple-num">88</strong>
                  </div>
                </div>
              </section>

              <section class="home-cta-row">
                <button class="home-cta-btn home-cta-sport" data-action="goto" data-page="sport">
                  <span class="cta-btn-left">${I.runner()}<span>开始运动</span></span>
                  <span>→</span>
                </button>
                <button class="home-cta-btn home-cta-sleep" data-action="goto" data-page="sleep">
                  <span class="cta-btn-left">${I.moon(true)}<span>睡前放松</span></span>
                  <span>→</span>
                </button>
              </section>
            </div>
            ${renderTabbar('home')}
          </div>
        `;
      }

      /* ---------------- 03 运动打卡中心 ---------------- */
      case 'sport': {
        const goalPct = Math.min(100, Math.round((s.weeklyKcal / s.weeklyKcalGoal) * 100));
        const maxBarKcal = 960;
        return `
          <div class="page-shell theme-day">
            ${renderCapsule()}
            <div class="page-scroll has-tabbar page-pad">
              <h1 class="page-top-title">运动打卡</h1>

              <div class="week-dots-row">
                ${MochiApp.WEEKLY_SPORT_DATA.map((d, idx) => {
                  const isDone = d.done || (d.isToday && s.fridayDone);
                  const circleCls = isDone ? 'done' : d.isToday ? 'today-ring' : '';
                  return `
                    <div class="week-dot-item ${d.isToday ? 'today' : ''}">
                      <span>${d.day}</span>
                      <div class="week-dot-circle ${circleCls}">${isDone ? I.check() : ''}</div>
                    </div>`;
                }).join('')}
              </div>

              <section class="card sport-goal-card">
                <div class="sport-goal-top">
                  <div class="sport-goal-info">
                    <div class="sport-goal-label">本周燃脂目标</div>
                    <div class="sport-goal-value">
                      <strong class="num">${s.weeklyKcal}</strong>
                      <span class="num">/ ${s.weeklyKcalGoal} 千卡</span>
                    </div>
                    <div class="goal-progress-row">
                      <div class="goal-progress-track">
                        <div class="goal-progress-fill" style="width:${goalPct}%"></div>
                      </div>
                      <span class="goal-pct-text num">${goalPct}%</span>
                    </div>
                    <div class="sport-goal-tip">${goalPct >= 100 ? '本周目标达成！太棒啦！' : '坚持住！<br>离本周目标只差一点点啦'}</div>
                  </div>
                  <img class="sport-warmup-cat" src="../assets/ip/ip_sport_warmup.webp" alt="戴发带热身煤球">
                </div>
                <button class="sport-primary-cta" data-action="start-workout" data-workout-id="rope">
                  <span>开始 15 分钟燃脂</span>
                  <span>→</span>
                </button>
              </section>

              <div class="section-header-row">
                <span class="section-heading">快捷训练</span>
                <button class="section-more-btn" data-action="open-all-courses">全部 &gt;</button>
              </div>

              <section class="quick-workouts-grid">
                ${MochiApp.QUICK_WORKOUTS.map((w) => {
                  let iconHtml = '';
                  if (w.iconImg) {
                    iconHtml = `<img src="${w.iconImg}" alt="${w.name}">`;
                  } else if (w.iconType === 'runner') {
                    iconHtml = I.runner();
                  } else if (w.iconType === 'dumbbell') {
                    iconHtml = I.dumbbell();
                  } else {
                    iconHtml = I.moon(true);
                  }
                  return `
                    <button class="quick-workout-card" data-action="start-workout" data-workout-id="${w.id}">
                      <div class="qw-icon-circle" style="background:${w.iconBg}; color:${w.iconColor};">${iconHtml}</div>
                      <div class="qw-meta">
                        <div class="qw-name">${w.name}</div>
                        <div class="qw-dur num">${w.minutes} 分钟</div>
                      </div>
                      <span class="qw-arrow">&gt;</span>
                    </button>`;
                }).join('')}
              </section>

              <section class="card weekly-trend-card">
                <div class="trend-head-row">
                  <div class="section-heading">本周运动趋势</div>
                  <div class="trend-total-box">
                    <div class="trend-total-num num">${s.weeklyTrendTotal.toLocaleString()} <span>千卡</span></div>
                    <div class="trend-total-sub">本周累计</div>
                  </div>
                </div>
                <div class="sport-bars-wrap">
                  ${MochiApp.WEEKLY_SPORT_DATA.map((d, idx) => {
                    const hPx = Math.max(26, Math.round((d.kcal / maxBarKcal) * 66));
                    const sel = s.selectedSportDayIdx === idx;
                    return `
                      <div class="sport-bar-col ${sel ? 'selected' : ''}" data-action="select-sport-day" data-idx="${idx}" role="button" aria-label="周${d.day}消耗${d.kcal}千卡">
                        ${sel ? `<span class="sport-bar-tooltip num">${d.kcal} 千卡</span>` : ''}
                        <div class="sport-bar-pill ${d.color}" style="height:${hPx}px"></div>
                        <span class="sport-bar-label">${d.day}</span>
                      </div>`;
                  }).join('')}
                </div>
              </section>
            </div>
            ${renderTabbar('sport')}
          </div>
        `;
      }

      /* ---------------- 04 助眠与睡眠总览（深色） ---------------- */
      case 'sleep': {
        const waveHeights = [6, 10, 7, 12, 8, 12, 9, 11, 7, 12, 9, 10, 6, 8, 10, 7, 11, 8, 9, 6, 8, 10, 7, 6];
        return `
          <div class="page-shell theme-night">
            ${renderCapsule()}
            <div class="page-scroll has-tabbar">
              <section class="night-hero-banner">
                <img class="night-hero-img" src="../assets/scenes/scene_sleep_pillow.webp" alt="抱弯月抱枕黑猫">
                <div class="night-hero-fade"></div>
                <div class="night-hero-title-wrap">
                  <h1 class="night-hero-title">安心好眠</h1>
                  <p class="night-hero-sub">今晚好好休息</p>
                  <div class="night-hero-dash"></div>
                </div>
              </section>

              <div class="night-content-body">
                <section class="card sleep-mini-player" data-action="goto" data-page="sleep-player" role="button">
                  <div class="sleep-mini-wave-box">
                    <span class="mini-bar" style="height:8px"></span>
                    <span class="mini-bar" style="height:16px"></span>
                    <span class="mini-bar" style="height:24px"></span>
                    <span class="mini-bar" style="height:14px"></span>
                    <span class="mini-bar" style="height:9px"></span>
                  </div>
                  <div class="sleep-mini-meta">
                    <div class="sleep-mini-title">雨声与猫呼噜 · ${s.sleepPlayer.timerMin}分钟</div>
                    <div class="sleep-mini-sub">放松思绪，伴你入梦</div>
                    <div class="sleep-mini-progress-bars">
                      ${waveHeights
                        .map((h, i) => `<span class="${i < 12 ? 'lit' : ''}" style="height:${h}px"></span>`)
                        .join('')}
                    </div>
                  </div>
                  <button class="sleep-mini-play-btn" data-action="open-sleep-player-play" aria-label="进入助眠播放器">
                    ${I.play(20)}
                  </button>
                </section>

                <section class="card sleep-stages-card">
                  <div class="sleep-stages-head">
                    <div class="sleep-stages-title">
                      <span style="color:#A78BFA">${I.moon(true)}</span>
                      <span>睡眠阶段</span>
                    </div>
                    <button class="sleep-detail-btn" data-action="goto" data-page="sleep-report">详情 &gt;</button>
                  </div>

                  <div class="sleep-summary-metrics">
                    <div class="sleep-metric-col">
                      <div class="sleep-metric-big num"><strong>8</strong>小时<strong>10</strong>分</div>
                      <div class="sleep-metric-label">总时长</div>
                    </div>
                    <div class="sleep-metric-col" style="padding-left:14px;">
                      <div class="sleep-metric-big num"><strong>92</strong>%</div>
                      <div class="sleep-metric-label">睡眠效率</div>
                    </div>
                  </div>

                  <div class="sleep-stage-chart-box">${buildHypnogramSvg()}</div>

                  <div class="sleep-stage-legend">
                    <div class="legend-item"><i class="legend-dot" style="background:#8B5CF6"></i>深睡</div>
                    <div class="legend-item"><i class="legend-dot" style="background:#60A5FA"></i>浅睡</div>
                    <div class="legend-item"><i class="legend-dot" style="background:#FBBF24"></i>快速眼动</div>
                  </div>
                </section>

                <section class="card bedtime-card">
                  <div class="bedtime-left" data-action="open-bedtime-picker">
                    <div class="bedtime-icon-box">${I.alarm()}</div>
                    <div>
                      <div class="bedtime-title num">智能就寝提醒 · ${s.bedtime}</div>
                      <div class="bedtime-sub">${s.bedtimeEnabled ? '到点准时提醒入睡' : '提醒已暂停（点击可调时间）'}</div>
                    </div>
                  </div>
                  <button class="toggle-switch purple ${s.bedtimeEnabled ? 'on' : ''}" data-action="toggle-bedtime" aria-label="切换就寝提醒">
                    <span class="toggle-knob"></span>
                  </button>
                </section>
              </div>
            </div>
            ${renderTabbar('sleep')}
          </div>
        `;
      }

      /* ---------------- 05 我的与煤球徽章馆 ---------------- */
      case 'profile': {
        const equipped = MochiApp.getOutfitById(s.equippedOutfit);
        const themeLabel = s.themePref === 'auto' ? '自动昼夜' : s.themePref === 'dark' ? '深邃夜间' : '浅色活力';
        return `
          <div class="page-shell theme-day">
            ${renderCapsule()}
            <div class="page-scroll has-tabbar page-pad">
              <header class="profile-header-block">
                <h1 class="profile-title">我的</h1>
                <div class="profile-date">12月15日 周二</div>
              </header>

              <section class="card profile-user-card">
                <div class="profile-user-left">
                  <div class="profile-avatar-ring">
                    <div class="profile-avatar-inner">
                      <img src="${equipped.avatarImg}" alt="煤球头像">
                    </div>
                  </div>
                  <div>
                    <div class="profile-name">煤球铲屎官</div>
                    <div class="profile-id">ID: 煤球精灵123</div>
                    <div class="streak-badge">🔥 连续健康打卡 21 天</div>
                  </div>
                </div>
                <button class="wardrobe-entry-btn" data-action="goto" data-page="wardrobe">
                  ${I.shirt()}
                  <span>煤球装扮 &gt;</span>
                </button>
              </section>

              <section class="card profile-stats-card">
                <div class="profile-stat-col">
                  <div class="profile-stat-label"><span style="color:#F59E0B">${I.runner()}</span>累计运动</div>
                  <div class="profile-stat-num num" style="color:#F59E0B">${s.totalWorkouts}</div>
                </div>
                <div class="profile-stat-col">
                  <div class="profile-stat-label"><span style="color:#8B5CF6">${I.moon(true)}</span>平均睡眠分</div>
                  <div class="profile-stat-num num" style="color:#8B5CF6">86</div>
                </div>
                <div class="profile-stat-col">
                  <div class="profile-stat-label"><span style="color:#10B981">${I.starOutline()}</span>已解锁徽章</div>
                  <div class="profile-stat-num num" style="color:#10B981">12<small>/20</small></div>
                </div>
              </section>

              <section class="card badges-card">
                <div class="section-header-row" style="margin-bottom:10px;">
                  <span class="section-heading">我的煤球徽章馆</span>
                  <button class="section-more-btn" data-action="open-all-badges">全部 &gt;</button>
                </div>
                <div class="badges-layout">
                  <div class="badges-grid">
                    ${MochiApp.BADGES_DATA.map((b) => `
                      <button class="badge-tile" data-action="open-badge-detail" data-badge-id="${b.id}">
                        <div class="badge-medal ${b.medalStyle}">
                          ${b.unlocked ? `<img src="${b.img}" alt="${b.name}">` : I.lock(20)}
                        </div>
                        <span class="badge-title">${b.name}</span>
                      </button>
                    `).join('')}
                  </div>
                  <img class="badges-mascot" src="../assets/ip/ip_sport_win.webp" alt="举星奖杯煤球">
                </div>
              </section>

              <section class="card settings-card">
                <div class="setting-row" data-action="toggle-wx-sync">
                  <div class="setting-left"><span style="color:#10B981">${I.runner()}</span><span>同步微信运动步数</span></div>
                  <button class="toggle-switch ${s.wxStepsSync ? 'on' : ''}" aria-label="同步微信步数"><span class="toggle-knob"></span></button>
                </div>
                <div class="setting-row" data-action="open-watch-sync">
                  <div class="setting-left"><span style="color:#52525B">${I.watch()}</span><span>智能手表同步</span></div>
                  <div class="setting-right"><span>${s.watchConnected ? '已连接' : '未连接'}</span><span>&gt;</span></div>
                </div>
                <div class="setting-row" data-action="open-bedtime-picker">
                  <div class="setting-left"><span style="color:#8B5CF6">${I.moon(true)}</span><span>睡前提醒</span></div>
                  <div class="setting-right num"><span>${s.bedtime}</span><span>&gt;</span></div>
                </div>
                <div class="setting-row" data-action="open-theme-picker">
                  <div class="setting-left"><span style="color:#18181B">${I.sun()}</span><span>主题模式</span></div>
                  <div class="setting-right"><span>${themeLabel}</span><span>&gt;</span></div>
                </div>
              </section>
            </div>
            ${renderTabbar('profile')}
          </div>
        `;
      }

      /* ---------------- 06 运动计时伴随页（浅色二级页，无 Tab） ---------------- */
      case 'sport-timer': {
        const w = s.workout;
        const bubbleText = w.running ? '节奏很稳，继续加油！' : '已暂停，喝口水喘口气吧';
        return `
          <div class="page-shell theme-day">
            ${renderCapsule()}
            <header class="subpage-header">
              <button class="back-btn" data-action="go-back" aria-label="返回">${I.back()}</button>
              <span class="subpage-title">${w.name} · ${w.running ? '进行中' : '已暂停'}</span>
            </header>

            <div class="timer-page-body">
              <section class="card timer-stage-card">
                <div class="timer-bubble" id="timer-bubble-txt">${bubbleText}</div>
                <img class="timer-cat-img ${w.running ? 'bouncing' : ''}" id="timer-cat-img" src="../assets/ip/ip_sport_rope.webp" alt="跳绳煤球">
                <div class="countdown-ring-wrap">
                  ${buildTimerRingSvg(w.remainingSec, w.totalSec)}
                  <div class="countdown-center">
                    <div class="countdown-digits num" id="timer-digits">${formatMMSS(w.remainingSec)}</div>
                    <div class="countdown-sub num">剩余时间 / ${formatMMSS(w.totalSec)}</div>
                  </div>
                </div>
              </section>

              <section class="timer-metrics-grid">
                <div class="card timer-metric-card">
                  <div class="timer-metric-label">已消耗</div>
                  <div class="timer-metric-val">
                    <strong class="num" id="timer-kcal" style="color:#F59E0B">${Math.round(w.burnedKcal)}</strong>
                    <span>千卡</span>
                  </div>
                </div>
                <div class="card timer-metric-card">
                  <div class="timer-metric-label">实时心率</div>
                  <div class="timer-metric-val">
                    <span style="color:#F59E0B;display:inline-flex;margin-right:2px">${I.heart()}</span>
                    <strong class="num" id="timer-hr">${w.heartRate}</strong>
                    <span>次/分</span>
                  </div>
                </div>
                <div class="card timer-metric-card">
                  <div class="timer-metric-label">${w.unitLabel}</div>
                  <div class="timer-metric-val">
                    <strong class="num" id="timer-reps" style="color:#10B981">${Math.round(w.reps)}</strong>
                    <span>${w.unitUnit}</span>
                  </div>
                </div>
              </section>

              <section class="timer-controls-row">
                <div class="timer-ctrl-col">
                  <button class="ctrl-circle-sm ctrl-music-btn ${w.musicBeatOn ? 'active' : ''}" id="timer-music-btn" data-action="toggle-workout-music" aria-label="节拍音效">
                    ${I.music()}
                  </button>
                  <span class="ctrl-caption">${w.musicBeatOn ? '节拍开启' : '节拍音效'}</span>
                </div>
                <div class="timer-ctrl-col">
                  <button class="ctrl-pause-btn" id="timer-pause-btn" data-action="toggle-workout-pause" aria-label="${w.running ? '暂停' : '继续'}">
                    ${w.running ? I.pause(28) : I.play(28)}
                  </button>
                  <span class="ctrl-caption" id="timer-pause-caption">${w.running ? '暂停' : '继续'}</span>
                </div>
                <div class="timer-ctrl-col">
                  <button class="ctrl-circle-sm ctrl-stop-btn" data-action="finish-workout" aria-label="结束训练">
                    ${I.stopSquare()}
                  </button>
                  <span class="ctrl-caption">长按结束</span>
                </div>
              </section>
            </div>
            <div class="home-indicator"></div>
          </div>
        `;
      }

      /* ---------------- 07 沉浸式助眠混音播放器（深色二级页，无 Tab） ---------------- */
      case 'sleep-player': {
        const sp = s.sleepPlayer;
        const totalSec = sp.timerMin * 60;
        const wavePattern = [10, 16, 12, 22, 18, 28, 14, 24, 30, 16, 20, 28, 22, 14, 18, 24, 15, 20, 13, 17, 22, 14, 16, 20, 13, 15, 11, 14];
        const litCount = Math.max(1, Math.min(wavePattern.length, Math.round((sp.elapsedSec / totalSec) * wavePattern.length)));
        const secInCycle = sp.breathSecCount % 19;
        let breathLabel = '吸气';
        let breathSec = 4 - secInCycle;
        let breathScale = 1.12;
        if (secInCycle >= 4 && secInCycle < 11) {
          breathLabel = '屏息';
          breathSec = 11 - secInCycle;
          breathScale = 1.15;
        } else if (secInCycle >= 11) {
          breathLabel = '呼气';
          breathSec = 19 - secInCycle;
          breathScale = 0.86;
        }
        return `
          <div class="page-shell theme-night">
            ${renderCapsule()}
            <div class="page-scroll">
              <section class="player-hero">
                <img src="../assets/scenes/scene_sleep_pillow.webp" alt="抱弯月抱枕黑猫">
                <div class="night-hero-fade"></div>
                <button class="back-btn glass-circle" style="z-index:10" data-action="go-back" aria-label="返回">${I.back()}</button>
                ${
                  sp.breathGuideOn
                    ? `
                  <div class="breath-halo-overlay" id="breath-halo-overlay">
                    <div class="breath-ring" id="breath-ring" style="transform: scale(${breathScale})">
                      <span class="breath-phase-name" id="breath-phase-name">${breathLabel}</span>
                      <span class="breath-phase-sec num" id="breath-phase-sec">${breathSec}s</span>
                    </div>
                  </div>`
                    : ''
                }
              </section>

              <div class="player-main">
                <div class="player-track-info">
                  <h1 class="player-track-title">雨声与猫呼噜</h1>
                  <p class="player-track-sub">4-7-8 呼吸引导 · 伴你入眠</p>
                </div>

                <div class="player-waveform-row">
                  <span class="player-time-txt num" id="player-elapsed">${formatMMSS(sp.elapsedSec)}</span>
                  <div class="player-wave-bars" id="player-wave-bars">
                    ${wavePattern
                      .map(
                        (h, i) =>
                          `<span class="wave-bar-col ${i < litCount ? 'lit' : ''}" style="height:${h}px"></span>`
                      )
                      .join('')}
                  </div>
                  <span class="player-time-txt num" id="player-total" style="text-align:right">${formatMMSS(totalSec)}</span>
                </div>

                <section class="card mixer-card">
                  <div class="mixer-heading">自定义白噪音混音</div>
                  <div class="mixer-rows">
                    <div class="mixer-row">
                      <div class="mixer-icon-box" style="background:rgba(251,191,36,0.14);color:#FBBF24">${I.raindrop()}</div>
                      <span class="mixer-name">窗外细雨</span>
                      <div class="mixer-slider-wrap">
                        <input type="range" min="0" max="100" value="${sp.rain}" class="mix-slider" data-track="rain"
                          style="--slider-color:#FBBF24;--slider-glow:rgba(251,191,36,0.65);--slider-pct:${sp.rain}%">
                      </div>
                      <span class="mixer-pct num" id="mix-pct-rain">${sp.rain}%</span>
                    </div>

                    <div class="mixer-row">
                      <div class="mixer-icon-box" style="background:rgba(139,92,246,0.16);color:#A78BFA">${I.catHead()}</div>
                      <span class="mixer-name">煤球呼噜</span>
                      <div class="mixer-slider-wrap">
                        <input type="range" min="0" max="100" value="${sp.purr}" class="mix-slider" data-track="purr"
                          style="--slider-color:#8B5CF6;--slider-glow:rgba(139,92,246,0.65);--slider-pct:${sp.purr}%">
                      </div>
                      <span class="mixer-pct num" id="mix-pct-purr">${sp.purr}%</span>
                    </div>

                    <div class="mixer-row">
                      <div class="mixer-icon-box" style="background:rgba(96,165,250,0.16);color:#60A5FA">${I.flame()}</div>
                      <span class="mixer-name">壁炉轻响</span>
                      <div class="mixer-slider-wrap">
                        <input type="range" min="0" max="100" value="${sp.fire}" class="mix-slider" data-track="fire"
                          style="--slider-color:#60A5FA;--slider-glow:rgba(96,165,250,0.65);--slider-pct:${sp.fire}%">
                      </div>
                      <span class="mixer-pct num" id="mix-pct-fire">${sp.fire}%</span>
                    </div>
                  </div>
                </section>

                <section class="player-controls-bar">
                  <button class="player-timer-btn" data-action="open-sleep-timer">
                    ${I.alarm()}
                    <span class="num">定时 ${sp.timerMin}分钟</span>
                  </button>

                  <button class="player-play-btn" id="sleep-play-btn" data-action="toggle-sleep-play" aria-label="${sp.playing ? '暂停' : '播放'}">
                    ${sp.playing ? I.pause(30) : I.play(30)}
                  </button>

                  <div class="player-breath-wrap">
                    <button class="player-breath-btn ${sp.breathGuideOn ? 'active' : ''}" data-action="toggle-breath-guide" aria-label="呼吸引导">
                      <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2">
                        <circle cx="12" cy="12" r="8"/>
                      </svg>
                    </button>
                    <span class="ctrl-caption">呼吸引导</span>
                  </div>
                </section>
              </div>
            </div>
            <div class="home-indicator"></div>
          </div>
        `;
      }

      /* ---------------- 08 睡眠深度分析报告（深色二级页，无 Tab） ---------------- */
      case 'sleep-report': {
        const rep = MochiApp.SLEEP_WEEK_REPORTS[s.selectedSleepDayIdx] || MochiApp.SLEEP_WEEK_REPORTS[6];
        return `
          <div class="page-shell theme-night">
            ${renderCapsule()}
            <div class="page-scroll">
              <section class="report-hero">
                <video class="report-hero-media" src="../assets/motion/scene_sleep_deep.mp4?v=2" poster="../assets/scenes/scene_sleep_deep.webp" autoplay loop muted playsinline preload="auto" disablepictureinpicture aria-label="趴被窝熟睡呼吸微动效黑猫"></video>
                <div class="night-hero-fade"></div>
                <div class="report-top-nav">
                  <button class="back-btn" style="color:#F4F4F5" data-action="go-back" aria-label="返回">${I.back()}</button>
                  <span class="report-nav-title">睡眠报告</span>
                </div>
                <div class="report-hero-badge-area">
                  <div class="report-date-label">${rep.dateLabel}</div>
                  <div class="report-score-pill">睡眠评分 <strong class="num">${rep.score}</strong> · ${rep.quality}</div>
                </div>
              </section>

              <div class="report-body">
                <section class="report-metrics-grid">
                  <div class="card report-metric-card">
                    <div class="report-m-head">
                      <span class="report-m-icon" style="background:rgba(96,165,250,0.18);color:#60A5FA">${I.clock()}</span>
                      <span>入睡耗时</span>
                    </div>
                    <div class="report-m-val num"><strong>${rep.onsetMin}</strong> 分钟</div>
                    <div class="report-m-sub">${rep.onsetTag}</div>
                  </div>

                  <div class="card report-metric-card">
                    <div class="report-m-head">
                      <span class="report-m-icon" style="background:rgba(139,92,246,0.2);color:#A78BFA">${I.moon(true)}</span>
                      <span>深度睡眠</span>
                    </div>
                    <div class="report-m-val num" style="color:#A78BFA">${rep.deepStr}</div>
                    <div class="report-m-sub num">${rep.deepPct}</div>
                  </div>

                  <div class="card report-metric-card">
                    <div class="report-m-head">
                      <span class="report-m-icon" style="background:rgba(96,165,250,0.18);color:#60A5FA">${I.waveLine()}</span>
                      <span>浅度睡眠</span>
                    </div>
                    <div class="report-m-val num" style="color:#60A5FA">${rep.lightStr}</div>
                    <div class="report-m-sub num">${rep.lightPct}</div>
                  </div>

                  <div class="card report-metric-card">
                    <div class="report-m-head">
                      <span class="report-m-icon" style="background:rgba(251,191,36,0.18);color:#FBBF24">${I.eye()}</span>
                      <span>快速眼动</span>
                    </div>
                    <div class="report-m-val num" style="color:#FBBF24">${rep.remStr}</div>
                    <div class="report-m-sub num">${rep.remPct}</div>
                  </div>
                </section>

                <section class="card report-trend-card">
                  <div class="report-trend-title">
                    <span style="color:#94A3B8">${I.chartMini()}</span>
                    <span>近 7 天睡眠评分趋势</span>
                  </div>
                  <div class="report-bars-area">
                    <div class="report-baseline"></div>
                    <span class="report-baseline-tag num">85 分基准</span>
                    ${MochiApp.SLEEP_WEEK_REPORTS.map((r, idx) => {
                      const hPx = Math.max(26, Math.round(((r.score - 50) / 50) * 72));
                      const isSel = s.selectedSleepDayIdx === idx;
                      const isHigh = r.score >= 88;
                      return `
                        <div class="report-bar-col ${isHigh ? 'high' : ''} ${isSel ? 'selected' : ''}" data-action="select-sleep-day" data-idx="${idx}" role="button">
                          <span class="report-bar-num num">${r.score}</span>
                          <div class="report-bar-pill" style="height:${hPx}px"></div>
                          <span class="report-bar-day">${r.day}</span>
                        </div>`;
                    }).join('')}
                  </div>
                </section>

                <section class="card report-tip-card">
                  <span style="color:#FBBF24;margin-top:2px;flex-shrink:0">${I.moon(true)}</span>
                  <div>
                    <div class="report-tip-title">煤球的睡眠建议</div>
                    <div class="report-tip-text">${rep.tip}</div>
                  </div>
                </section>

                <button class="report-share-btn" data-action="open-sleep-poster">
                  ${I.share()}
                  <span>生成晚安睡眠海报分享</span>
                </button>
              </div>
            </div>
            <div class="home-indicator"></div>
          </div>
        `;
      }

      /* ---------------- 09 煤球装扮衣橱（浅色二级页，无 Tab） ---------------- */
      case 'wardrobe': {
        const preview = MochiApp.getOutfitById(s.previewOutfit);
        const filteredOutfits =
          s.wardrobeTab === 'all'
            ? MochiApp.OUTFITS_DATA
            : MochiApp.OUTFITS_DATA.filter((o) => o.category === s.wardrobeTab);
        return `
          <div class="page-shell theme-day">
            ${renderCapsule()}
            <div class="beans-header-pill num">✦ ${s.beans.toLocaleString()} 活力豆</div>
            <header class="subpage-header has-right-pill">
              <button class="back-btn" data-action="go-back" aria-label="返回">${I.back()}</button>
              <span class="subpage-title">煤球装扮</span>
            </header>

            <div class="page-scroll">
              <div class="wardrobe-body">
                <section class="wardrobe-stage-card ${preview.stageType === 'scene' ? 'sleep-scene' : ''}">
                  ${
                    preview.stageType === 'scene'
                      ? `<img class="wardrobe-stage-scene" src="${preview.stageImg}" alt="${preview.name}">`
                      : `
                        <div class="wardrobe-podium"></div>
                        <span class="wardrobe-star" style="left:46px;top:48px">${I.sparkle(22)}</span>
                        <span class="wardrobe-star" style="left:66px;bottom:48px;animation-delay:0.8s">${I.sparkle(16)}</span>
                        <span class="wardrobe-star" style="right:44px;top:36px;animation-delay:0.4s">${I.sparkle(18)}</span>
                        <span class="wardrobe-star" style="right:46px;bottom:68px;animation-delay:1.2s">${I.sparkle(22)}</span>
                        <img class="wardrobe-stage-cat" src="${preview.stageImg}" alt="${preview.name}">
                      `
                  }
                  <div class="wardrobe-current-tag">当前穿搭：${preview.name}</div>
                </section>

                <div class="wardrobe-tabs-row">
                  ${MochiApp.WARDROBE_TABS.map(
                    (t) => `
                    <button class="wardrobe-tab-pill ${s.wardrobeTab === t.id ? 'active' : ''}" data-action="filter-wardrobe" data-tab="${t.id}">
                      ${t.label}
                    </button>`
                  ).join('')}
                </div>

                <section class="wardrobe-grid">
                  ${filteredOutfits
                    .map((item) => {
                      const owned = s.ownedOutfits.includes(item.id);
                      const isPreview = s.previewOutfit === item.id;
                      const isEquipped = s.equippedOutfit === item.id;
                      let pillHtml = '';
                      if (isPreview || isEquipped) {
                        pillHtml = `<span class="outfit-status-pill wearing">${isPreview ? '已穿戴' : '当前穿戴'}</span>`;
                      } else if (owned) {
                        pillHtml = `<span class="outfit-status-pill owned">已拥有</span>`;
                      } else {
                        pillHtml = `<span class="outfit-status-pill price num">✦ ${item.price} 活力豆</span>`;
                      }
                      return `
                        <button class="outfit-item-card ${isPreview ? 'selected' : ''} ${!owned ? 'locked-card' : ''}" data-action="select-outfit" data-outfit-id="${item.id}">
                          ${!owned ? `<span class="outfit-lock-badge">${I.lock(14)}</span>` : ''}
                          <div class="outfit-thumb-box">${MochiApp.getOutfitThumbSvg(item.id)}</div>
                          <div class="outfit-name">${item.name}</div>
                          ${pillHtml}
                        </button>`;
                    })
                    .join('')}
                </section>
              </div>
            </div>

            <div class="wardrobe-bottom-bar">
              <button class="wardrobe-save-btn" data-action="save-wardrobe">保存当前装扮</button>
              <div class="home-indicator" style="bottom:4px"></div>
            </div>
          </div>
        `;
      }

      default:
        return '';
    }
  };
})(window);
