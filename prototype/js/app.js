/* 原型路由和统一的前后台生命周期。各模块只处理自己的操作。 */
(function (A) {
  const byId = id => document.getElementById(id);
  const controller = {
    home: A.journal, 'sleep-report': A.journal,
    sport: A.training, 'sport-timer': A.training,
    sleep: A.night, 'sleep-player': A.night,
    profile: A.account, login: A.account, wardrobe: A.account
  };
  let toastTimer, lastPeriod;

  function scaleFrame() {
    const scale = Math.min(1, (innerHeight - 28) / 836, (innerWidth - 36) / 399);
    byId('phone-frame-wrapper').style.setProperty('--phone-scale', String(scale));
  }
  A.showToast = msg => {
    const toast = byId('toast-pill');
    toast.textContent = msg;
    toast.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toast.classList.remove('show'), 2100);
  };
  A.syncConsole = () => {
    const s = A.state;
    byId('dev-console').classList.toggle('collapsed', s.consoleCollapsed);
    byId('console-toggle-btn').textContent = s.consoleCollapsed ? '›' : '‹';
    byId('console-status').textContent = `${s.demo ? '演示' : '本机'} · ${s.isLoggedIn ? '已登录' : '游客'}`;
    byId('demo-tools').innerHTML = A.demoTools();
    document.querySelector('#dev-console [data-action="toggle-network"]').textContent = s.offline ? '恢复网络' : '模拟断网';
    document.querySelectorAll('.console-nav-btn').forEach(btn => btn.classList.toggle('active',btn.dataset.page === s.activePage));
    byId('phone-screen').classList.toggle('demo-mode', s.demo);
  };
  const period = () => {
    const hour = Number(A.timeText(A.now()).slice(0,2));
    return A.dayKey() + '-' + [4,12,18].filter(n => hour >= n).length;
  };
  A.renderActivePage = () => {
    lastPeriod = period();
    A.theme.sync();
    const page = A.state.activePage;
    const root = byId('page-root');
    root.innerHTML = controller[page].render(page);
    if (page === 'sleep-report') {
      const scroller = root.querySelector('.page-scroll');
      scroller.addEventListener('scroll', () => {
        scroller.parentElement.classList.toggle('scrolled', scroller.scrollTop > 18);
      }, {passive:true});
    }
    root.querySelectorAll('video[autoplay]').forEach(video => {
      video.muted = true;
      video.play()?.catch(() => {});
    });
    A.syncConsole();
  };
  function display(page) {
    A.closeModal();
    byId('toast-pill').classList.remove('show');
    A.state.activePage = page;
    A.saveState();
    A.renderActivePage();
  }
  A.navigateTo = (page, journalDay) => {
    const meta = A.PAGES_META.find(p => p.id === page);
    const s = A.state;
    if (!meta || page === s.activePage) return;
    if (!A.training.beforeLeave(page) || !A.account.beforeLeave(page)) return;
    if (page === 'wardrobe') s.previewOutfit = A.records().equippedOutfit;
    if (page === 'sleep-report') A.journal.reset(journalDay);
    if (meta.isTab) s.historyStack = [page];
    else s.historyStack.push(page);
    display(page);
  };
  A.goBack = () => {
    const stack = A.state.historyStack;
    if (stack.length > 1) stack.pop();
    display(stack[stack.length - 1] || 'home');
  };
  function scenario(slot, chartPage) {
    A.closeModal();
    if (!A.account.beforeLeave(() => scenario(slot, chartPage))) return;
    if (A.training.isActive() || A.night.isActive()) {
      A.showToast('请先结束计时或播放，再切换时段');
      return;
    }
    A.training.reset();
    A.account.reset();
    A.night.reset();
    A.journal.reset();
    if (slot === 'reset') A.resetDemo();
    else A.useScenario(slot);
    if (slot === 'week' && ['sleep','sleep-report'].includes(chartPage)) {
      A.state.historyStack = chartPage === 'sleep' ? ['sleep'] : ['sleep',chartPage];
      display(chartPage);
    } else display(A.state.activePage);
    if (location.hash === '#trends') history.replaceState(null,'',location.href.split('#')[0]);
  }
  function network(offline) {
    A.state.offline = offline;
    if (!offline && !A.syncPending()) return A.showToast('暂时无法保存，请检查浏览器存储');
    A.syncConsole();
    if (!byId('page-root').inert && !A.journal.isEditing()) A.renderActivePage();
    A.showToast(offline ? '模拟断网，记录将标为待同步' : '已恢复网络 · 本地模拟同步');
  }
  function quickOpen(page) {
    if (A.state.activePage === page) return;
    if (page !== 'sport-timer') return A.navigateTo(page);
    if (!A.account.beforeLeave(() => quickOpen(page))) return;
    A.navigateTo('sport');
    A.training.start('walk');
  }
  function handle(e) {
    if (e.target === byId('modal-overlay')) return A.dismissModal();
    const el = e.target.closest('[data-action]');
    if (!el || el.disabled) return;
    const {action, page, slot} = el.dataset;
    switch (action) {
      case 'goto':
        return el.closest('#dev-console') ? quickOpen(page) : A.navigateTo(page);
      case 'go-back': return A.goBack();
      case 'close-modal': return A.dismissModal();
      case 'open-capsule-menu': return A.openCapsuleMenu();
      case 'account-theme': return A.theme.open();
      case 'set-theme': return A.theme.change(el.dataset.mode, !!el.closest('#modal-overlay'));
      case 'toggle-console':
        A.state.consoleCollapsed = !A.state.consoleCollapsed;
        return A.syncConsole();
      case 'scenario': return scenario(slot,el.dataset.chartPage);
      case 'reset-demo': return scenario('reset');
      case 'fast-forward':
        if (!A.state.demo) return;
        A.closeModal();
        if (A.training.isActive()) A.training.fastForward();
        else if (A.night.isActive()) A.night.fastForward();
        return A.syncConsole();
      case 'toggle-network':
        if (!el.closest('#dev-console')) A.closeModal();
        return network(!A.state.offline);
    }
    for (const part of [A.training,A.night,A.account,A.journal]) if (part.action(action, el, e)) return;
  }
  function tick() {
    if (A.timeText(A.now()) !== lastMinute) {
      lastMinute = A.timeText(A.now());
      A.theme.sync();
    }
    A.training.tick();
    A.night.tick();
    if (period() !== lastPeriod && !byId('page-root').inert && !A.journal.isEditing()) {
      if (A.state.activePage === 'sleep-report') A.journal.reset();
      if (A.state.activePage !== 'sport-timer') A.renderActivePage();
    }
  }
  function checkpoint() {
    A.training.checkpoint();
    A.night.checkpoint();
    A.saveState();
  }
  byId('page-links').innerHTML = A.PAGES_META.map(p => `
    <button class="console-nav-btn" data-action="goto" data-page="${p.id}">
      <span>${p.name}</span><span class="console-nav-tag ${p.theme === 'dark' ? 'dark-tag' : ''}">${p.isTab ? 'Tab '+(Number(p.code)-1) : p.code === '01' ? '登录' : '二级'}</span>
    </button>`).join('');
  document.addEventListener('click', handle);
  document.addEventListener('keydown', e => {
    if (e.key === 'Escape' && byId('page-root').inert) A.dismissModal();
  });
  window.addEventListener('resize', scaleFrame);
  window.addEventListener('pagehide', checkpoint);
  document.addEventListener('visibilitychange', () => document.hidden ? checkpoint() : tick());
  let lastMinute = A.timeText(A.now());
  if (navigator.onLine === false) A.state.offline = true;
  window.addEventListener('offline', () => network(true));
  window.addEventListener('online', () => network(false));
  scaleFrame();
  A.syncPending();
  A.renderActivePage();
  A.night.recover();
  A.training.recover();
  if (location.hash === '#trends' && !A.training.isActive()) scenario('week');
  window.setInterval(tick, 250);
})(window.MochiApp);
