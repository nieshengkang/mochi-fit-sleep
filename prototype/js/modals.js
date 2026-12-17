/* 可取消弹层和原型演示工具。 */
(function (A) {
  const overlay = document.getElementById('modal-overlay');
  const root = document.getElementById('page-root');
  let previousFocus, onDismiss;
  A.showModal = (html, options = {}) => {
    if (!root.inert) previousFocus = document.activeElement;
    root.inert = true;
    onDismiss = options.onClose;
    overlay.className = 'modal-overlay open' + (options.sheet ? ' sheet-mode' : '');
    overlay.innerHTML = html;
    overlay.querySelector('button:not(:disabled)')?.focus({preventScroll:true});
  };
  A.closeModal = () => {
    root.inert = false;
    overlay.className = 'modal-overlay';
    overlay.replaceChildren();
    onDismiss = null;
    previousFocus?.focus({preventScroll:true});
    previousFocus = null;
  };
  A.dismissModal = () => {
    const cb = onDismiss;
    A.closeModal();
    cb?.();
  };
  A.demoTools = () => {
    const s = A.state;
    const target = A.training.isActive() ? '运动' : A.night.isActive() ? '播放' : '';
    return `<section class="scenario">
      <div class="scenario-title"><strong>一日体验</strong>
      ${s.demo ? '<button data-action="scenario" data-slot="live">退出演示</button>' : '<small>独立演示账号</small>'}</div>
      <div class="scenario-times">
        ${[['day','午间','12:30'],['night','睡前','22:30'],['morning','次晨','07:30']].map(([k,n,t])=>
          `<button data-action="scenario" data-slot="${k}" aria-pressed="${s.slot === k}">${n}<small>${t}</small></button>`).join('')}
      </div>
      ${s.demo && target ? `<button class="demo-finish" data-action="fast-forward">快进至${target}结束 <span>››</span></button>` :
        `<p>${s.demo ? {week:'一周示例 · 可在运动、助眠和晨记查看趋势。',day:'先试一次运动，计时可以快进。',night:'试试睡前拉伸，再听一段雨声。',morning:'查看昨晚的活动，记下醒来感受。'}[s.slot] : '选择时段可快进计时，记录仅在演示中可见。'}</p>`}
      ${s.demo ? '<button class="demo-reset" data-action="reset-demo">重新体验</button>' :
        '<button class="demo-week" data-action="scenario" data-slot="week"><span>一周示例</span>查看三张趋势图 ›</button>'}
    </section>${A.theme.options()}`;
  };
  A.openCapsuleMenu = () => {
    A.showModal(`<div class="sheet-card">
      <div class="sheet-handle"></div>
      <div class="sheet-title-row"><span class="sheet-title">煤球 · 原型体验</span>
        <button class="modal-close-x" data-action="close-modal" aria-label="关闭">×</button></div>
      ${A.demoTools()}
      <div class="console-meta-bar">
        <span>${A.state.demo ? '演示' : '本机'} · ${A.state.offline ? '模拟断网中' : '网络正常'}</span>
        <button class="console-reset-btn" data-action="toggle-network">${A.state.offline ? '恢复网络' : '模拟断网'}</button>
      </div>
      <button type="button" class="mq-show" data-mq-preview>图标一览 <b>↗</b></button><p class="prototype-note">本原型只在浏览器运行。微信登录、数据同步和切换时段均为演示，锁屏播放效果取决于浏览器。</p>
    </div>`, {sheet:true});
  };
})(window.MochiApp);
