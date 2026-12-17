/* 今日与晨记共享一天的回顾。首页只取今天，历史日期的选择仅留在 08。 */
(function (A) {
  const I = A.Icons;
  const moods = Object.keys(A.moods);
  let selectedDay, editing, catIndex;
  function reset(day) { selectedDay = A.recentDays().includes(day) ? day : null; editing = false; catIndex = 0; }
  reset();

  const minutes = seconds => Math.floor(seconds / 60);
  function bedDuration(entry) {
    const total = Math.floor((entry.wakeAt - entry.bedAt) / 60000);
    return (total >= 60 ? `${Math.floor(total / 60)} 小时` : '') + (total % 60 ? ` ${total % 60} 分` : '');
  }
  function facts(key) {
    const {stretchSec, playSec} = A.nightSummary(key);
    const list = [];
    if (stretchSec) list.push(`拉伸了 ${minutes(stretchSec)} 分钟`);
    if (playSec) list.push(`听了 ${minutes(playSec)} 分钟雨声`);
    return list.length ? (key === A.dayKey() ? '昨晚' : '那晚') + list.join('，') + '。' : '';
  }
  function refreshSummary() {
    const node = document.getElementById('journal-facts');
    if (node) node.textContent = facts(selectedDay || A.dayKey());
  }
  function feedback(entry) {
    switch (entry.mood) {
      case 'good': return '睡得不错呀！今天也一起动一动吧。';
      case 'poor': return '辛苦啦，今天慢一点也没关系。';
      default: return '今天按自己的节奏来，我陪你。';
    }
  }
  const face = I.portrait;
  function choices(entry, onHome = false) {
    return `<div class="feeling-options">${moods.map(m =>
      `<button type="button" class="feel-${m}" data-action="journal-mood" data-mood="${m}" aria-pressed="${entry?.mood === m}">
        ${face(m)}<span>${A.moodLabel(m)}</span>
      </button>`).join('')}</div>${onHome ? '' : `<div class="journal-status">${entry ? (entry.pending ? '本机已记录 · 待同步' : '已记录，点其他感受可修改') : '选一个感受，记下这一晚'}</div>`}`;
  }

  function companion(evening) {
    const cats = evening ? ['sleep_drowsy','mood_happy','mood_greet'] : ['mood_greet','mood_happy','mood_victory'];
    const lines = evening ? ['晚安，明天见','轻轻闭上眼','我在这儿呢'] : ['今天也陪你呀','摸摸我的头','为你加油！'];
    return `<span class="speech-bubble">${lines[catIndex]}</span>
      <span class="home-joy-rays"><span></span><span></span><span></span></span>
      <img class="home-cat-img ${catIndex ? 'popping' : ''}" src="${A.asset(`ip/ip_${cats[catIndex]}.webp`)}" alt="煤球">`;
  }
  function dailyCard(isSport, value, detail, foot) {
    const target = isSport ? 'sport' : 'sleep-report';
    return `<button class="card ring-stat-card daily-card ${isSport ? 'daily-move' : 'daily-rest'}" data-action="goto" data-page="${target}">
      <span class="ring-card-head">
        <span class="ring-card-title">${isSport ? I.runner() + '今日运动' : I.moon(true) + '昨晚记录'}</span><b aria-hidden="true">›</b>
      </span>
      <span class="daily-orbit ${value ? 'achieved' : ''}">
        ${value ? `<strong class="num">${value}</strong><small>${detail}</small>` :
          `<img src="${A.asset(isSport ? 'ui/workout_run.webp' : 'ip/ip_sleep_drowsy.webp')}" alt="">`}
      </span>
      <span class="daily-foot">${foot}</span>
    </button>`;
  }
  function renderHome() {
    const s = A.state, data = A.records(), day = A.dayKey();
    const hour = Number(A.timeText(A.now()).slice(0,2));
    const entry = data.journals[day];
    const morning = hour >= 4 && hour < 12 && !entry && s.skippedDay !== day;
    const evening = hour < 4 || hour >= 18;
    const greeting = evening ? (hour < 4 ? '夜深了' : '晚上好') : hour < 12 ? '早安' : hour < 14 ? '中午好' : '下午好';
    const today = data.workouts.filter(r => A.dayKey(r.startAt) === day);
    const seconds = today.reduce((sum,r) => sum + r.seconds,0);
    const heading = morning ? '昨晚休息得<br>怎么样？' : evening ? '放松一下，<br>准备好眠' :
      entry?.mood === 'poor' ? '慢一点，<br>也没关系' : seconds ? '今天动过啦，<br>真棒！' : '一起出去<br>走走吧！';
    const desc = morning ? facts(day) || '选个感受，记下这一晚' :
      evening ? '听雨声和煤球的呼噜声' : seconds ? '休息一下，喝口水吧' : '起身透透气，换个心情';
    const workoutFoot = today.some(r => r.pending) ? '待同步' : seconds ? `今天已运动 ${today.length} 次` : data.workouts.length ? '今天动一动' : '开始第一次运动';
    const recordFoot = entry ? (entry.pending ? '待同步' : entry.wakeAt ? '卧床 ' + bedDuration(entry) : '查看晨记') : '记一下昨晚';
    return `<div class="page-shell theme-day daily-home ${evening ? 'at-dusk' : ''}">
      ${A.renderCapsule()}
      <div class="page-scroll has-tabbar page-pad">
        <header class="home-header">
          <div class="home-greeting">${greeting} ${evening ? I.moon(true) : I.sun()}</div>
          <div class="home-date">${A.dateLabel(day)}　周${A.weekday(day)}</div>
        </header>
        <section class="vitality-hero-card daily-hero">
          <div class="daily-hero-top">
            <div class="vitality-left">
              <span class="daily-kicker">${morning ? '晨间问候' : evening ? '睡前时光' : seconds ? '煤球的鼓励' : '今日建议'}</span>
              <h1>${heading}</h1><p>${desc}</p>
              ${morning ? '' : `<button class="daily-suggest" data-action="${evening ? 'night-open' : seconds ? 'goto' : 'daily-walk'}" data-page="sport">${evening ? '去听雨声' : seconds ? '查看本周' : '轻松走 10 分钟'} <span>›</span></button>`}
            </div>
            <button class="vitality-right" data-evening="${evening}" data-action="poke-home-cat" aria-label="摸摸煤球">${companion(evening)}</button>
          </div>
          ${morning ? `<div class="home-feelings">${choices(null,true)}<button class="daily-skip" data-action="journal-skip">今天先跳过</button></div>` : ''}
        </section>
        <section class="rings-grid">
          ${dailyCard(true, seconds ? minutes(seconds) : '', '分钟', workoutFoot)}
          ${dailyCard(false, entry ? A.moodLabel(entry.mood) : '', '醒来感受', recordFoot)}
        </section>
        <div class="home-cta-row">
          <button class="home-cta-btn home-cta-sport" data-action="goto" data-page="sport"><span class="cta-btn-left">${I.runner()}开始运动</span><span>→</span></button>
          <button class="home-cta-btn home-cta-sleep" data-action="goto" data-page="sleep"><span class="cta-btn-left">${I.moon(true)}睡前放松</span><span>→</span></button>
        </div>
        ${!morning ? `<button class="daily-recap card" data-action="goto" data-page="sleep-report">
          <span class="recap-icon">${entry ? face(entry.mood) : I.sparkle(21)}</span>
          <span><b>${entry ? '煤球的回信' : '近七天晨记'}</b><small>${entry ? feedback(entry) : '回看或补记醒来时的感受'}</small></span><span>›</span></button>` : ''}
      </div>
      ${A.renderTabbar('home')}
    </div>`;
  }

  function calendar(key) {
    const days = A.recentDays(), entries = A.records().journals;
    const count = days.filter(d => entries[d]).length;
    return `<section class="card journal-card journal-week">
      <div class="journal-bar"><strong>近七天晨记</strong><small>已记录 ${count} 晚</small></div>
      ${A.trends.bed(days,entries,key)}
      <div class="journal-days">${days.map(d => `<button data-action="journal-day" data-day="${d}" aria-label="${A.dateLabel(d)} ${entries[d] ? A.moodLabel(entries[d].mood) : '未记录'}" aria-pressed="${key === d}">
        <small>${d === A.dayKey() ? '今' : A.weekday(d)}</small><b class="num">${Number(d.slice(-2))}</b>
        ${entries[d] ? face(entries[d].mood) : '<i></i>'}
      </button>`).join('')}</div>
    </section>`;
  }
  function timeFields(key, entry) {
    const today = A.dayKey(), days = A.recentDays();
    const row = (id,title,stamp) => {
      const isBed = id === 'bed';
      return `<div class="journal-field"><b>${title}</b>
        <input aria-label="${title}日期" id="${id}-date" type="date" max="${today}" ${isBed ? '' : `min="${days[0]}"`}
          value="${stamp ? A.dayKey(stamp) : isBed ? A.shiftDay(key,-1) : key}">
        <input aria-label="${title}时间" id="${id}-time" type="time" value="${stamp ? A.timeText(stamp) : ''}"></div>`;
    };
    return `<section class="card journal-card">
      <div class="journal-bar"><strong>补充时间</strong><button data-action="journal-cancel-time">取消</button></div>
      <p>按起床日期归档，时间差记作卧床时长。</p>
      ${row('bed','上床',entry.bedAt)}${row('wake','起床',entry.wakeAt)}
      <p class="field-problem" role="alert" id="time-error"></p>
      <button class="journal-submit" data-action="journal-save-time">保存时间</button>
      ${entry.wakeAt ? '<button class="journal-text" data-action="journal-clear-time">仅保留感受</button>' : ''}
    </section>`;
  }
  function renderJournal() {
    const today = A.dayKey(), key = selectedDay || today;
    const entry = A.records().journals[key];
    const isToday = today === key;
    const prompt = entry ? '醒来时的感受' : isToday ? '醒来感觉怎么样？' : '那天醒来感觉怎么样？';
    return `<div class="page-shell theme-night journal-page">
      ${A.renderCapsule()}
      <div class="report-top-nav">
        <button class="back-btn glass-circle" data-action="journal-back" aria-label="返回">${I.back()}</button>
        <span class="report-nav-title">${isToday ? '昨晚记录' : '晨记回顾'}</span>
      </div>
      <div class="page-scroll">
        <section class="report-hero">
          <video class="report-hero-media" src="${A.asset('motion/scene_sleep_deep.mp4')}" poster="${A.asset('scenes/scene_sleep_deep.webp')}" ${matchMedia('(prefers-reduced-motion: reduce)').matches ? '' : 'autoplay'} loop muted playsinline preload="metadata" disablepictureinpicture aria-label="熟睡的煤球"></video>
          <div class="night-hero-fade"></div>
          <div class="journal-hero-text">
            <span>${A.dateLabel(key)}　周${A.weekday(key)} · ${isToday ? '今天' : '起床日'}</span>
            <h1>${prompt}</h1>
          </div>
        </section>
        <div class="report-body">
          <section class="card journal-card journal-choice">
            <p id="journal-facts">${facts(key)}</p>
            ${choices(entry)}
          </section>
          ${entry && editing ? timeFields(key,entry) : entry ? `<button class="card journal-card journal-bed" data-action="journal-add-time">
            <span class="bed-clock">${I.clock()}</span><span><b>${entry.wakeAt ? `卧床 ${bedDuration(entry)}` : '补充上床和起床时间'}</b>
            <small>${entry.wakeAt ? `${A.timeText(entry.bedAt)} 上床 · ${A.timeText(entry.wakeAt)} 起床` : '选填，稍后也可以补记'}</small></span><em>${entry.wakeAt ? '编辑' : '添加'} ›</em>
          </button>` : ''}
          ${calendar(key)}
          <section class="card journal-card journal-tip">
            <div>${I.sparkle(18)}<strong>${entry ? '煤球的回信' : '这晚还没记'}</strong></div>
            <p>${entry ? feedback(entry) : '只记感受也可以。听雨的时间不会算成睡眠时长。'}</p>
          </section>
          ${entry ? `<button class="journal-text" data-action="journal-delete">删除这条晨记</button>` : isToday ? `<button class="journal-text" data-action="journal-skip">今天先跳过</button>` : ''}
        </div>
      </div>
      <div class="home-indicator"></div>
    </div>`;
  }

  function rerender() {
    const prev = document.querySelector('.journal-page .page-scroll')?.scrollTop || 0;
    A.renderActivePage();
    if (prev) document.querySelector('.journal-page .page-scroll').scrollTop = prev;
  }
  function selectMood(mood,key) {
    const before = A.records().journals[key];
    A.account.requestSave(() => {
      const entry = A.records().journals[key];
      if (!before && entry) {
        if (A.state.activePage === 'home') A.navigateTo('sleep-report');
        A.showToast('这晚已有晨记，点感受可以修改');
        return;
      }
      if (!A.saveJournal(key,{...entry,mood})) return A.showToast('未能保存，请重试');
      if (A.state.activePage === 'home') A.navigateTo('sleep-report');
      else {
        // 编辑时间时切换感受，保留尚未提交的日期和时间。
        if (editing) {
          const fields = [...document.querySelectorAll('.journal-field input')].map(input => [input.id,input.value]);
          rerender();
          fields.forEach(([id,value]) => { document.getElementById(id).value = value; });
        } else rerender();
      }
    });
  }
  function saveTime(key,entry,clear) {
    const value = id => document.getElementById(id).value;
    const error = msg => { document.getElementById('time-error').textContent = msg; };
    const target = clear ? key : value('wake-date');
    const bedAt = clear ? null : A.atTime(value('bed-date'),value('bed-time'));
    const wakeAt = clear ? null : A.atTime(target,value('wake-time'));
    if (!clear) {
      if (!Number.isFinite(bedAt) || !Number.isFinite(wakeAt)) return error('请填全两组日期和时间');
      if (!A.recentDays().includes(target)) return error('请选择近七天内的起床日期');
      if (wakeAt <= bedAt) return error('起床时间要晚于上床时间，请检查日期');
      if (wakeAt > A.now()) return error('起床时间不能晚于现在');
      if (target !== key && A.records().journals[target]) return error('这天已有晨记，请在下方日历选中后编辑');
    }
    function commit() {
      if (!A.saveJournal(target,{mood:entry.mood,bedAt,wakeAt},key)) return error('保存失败，请稍后再试');
      selectedDay = target;
      editing = false;
      rerender();
    }
    if (target === key) return commit();
    A.showModal(`<div class="modal-card dark-modal journal-dialog">
      <h3>移动这条晨记？</h3><p>起床日期已改变，晨记将从 ${A.dateLabel(key)} 移至 ${A.dateLabel(target)}。</p>
      <button class="journal-submit" data-action="journal-confirm-time">确认移动</button>
      <button class="journal-text" data-action="close-modal">取消</button></div>`);
    document.querySelector('[data-action="journal-confirm-time"]').onclick = () => { A.closeModal(); commit(); };
  }
  function action(name,el) {
    const key = A.state.activePage === 'home' ? A.dayKey() : selectedDay || A.dayKey();
    const entry = A.records().journals[key];
    switch (name) {
      case 'poke-home-cat':
        catIndex = (catIndex+1)%3;
        el.innerHTML = companion(el.dataset.evening === 'true');
        break;
      case 'daily-walk':
        A.showModal(`<div class="modal-card walk-intro">
          <img width="115" height="115" src="${A.asset('ip/ip_sport_warmup.webp')}" alt="准备散步的煤球">
          <h3>轻松走 10 分钟</h3><p>选一段平坦的路，按舒服的步子走。<br>如有不适，随时停下来。</p>
          <button class="modal-primary-btn" data-action="train-start" data-id="walk">开始轻松走 · 10 分钟</button>
          <button class="journal-text" data-action="close-modal">再等等</button></div>`);
        break;
      case 'journal-day':
        if (A.state.activePage !== 'sleep-report') {
          A.navigateTo('sleep-report',el.dataset.day);
          break;
        }
        selectedDay = el.dataset.day;
        editing = false;
        rerender();
        break;
      case 'journal-mood': selectMood(el.dataset.mood,key); break;
      case 'journal-skip':
        A.state.skippedDay = A.dayKey();
        A.saveState();
        if (A.state.activePage === 'sleep-report') A.goBack();
        else A.renderActivePage();
        break;
      case 'journal-back':
        if (editing) { editing = false; rerender(); }
        else A.goBack();
        break;
      case 'journal-add-time':
        A.account.requestSave(() => {
          editing = true;
          rerender();
          document.querySelector('.journal-field').scrollIntoView({block:'center'});
        });
        break;
      case 'journal-cancel-time': editing = false; rerender(); break;
      case 'journal-save-time': saveTime(key,entry,false); break;
      case 'journal-clear-time': saveTime(key,entry,true); break;
      case 'journal-delete':
        A.showModal(`<div class="modal-card dark-modal journal-dialog"><h3>删除 ${A.dateLabel(key)} 的晨记？</h3>
          <p>这次记录的感受和时间会一并删除。运动和助眠记录不受影响。</p>
          <button class="journal-submit" data-action="journal-confirm-delete">确认删除</button>
          <button class="journal-text" data-action="close-modal">取消</button></div>`);
        break;
      case 'journal-confirm-delete':
        A.closeModal();
        if (!A.deleteActivity('journals',key)) return A.showToast('删除失败，请重试');
        editing = false;
        rerender();
        break;
      default: return false;
    }
    return true;
  }
  A.journal = {render:page => page === 'home' ? renderHome() : renderJournal(),
    action, reset, refreshSummary, isEditing: () => A.state.activePage === 'sleep-report' && editing};
})(window.MochiApp);
