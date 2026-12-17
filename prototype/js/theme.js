/* 设备上的外观偏好独立于账号。切换只更新样式，保留计时、音频和未提交的输入。 */
(function (A) {
  const key = 'meiqiu_theme_v1';
  const screen = document.getElementById('phone-screen');
  const modes = [
    ['auto','自动昼夜','06:00 切换白天，18:00 切换夜间','dayNight'],
    ['light','白天','浅灰底色与暖白卡片','sun'],
    ['dark','夜间','深蓝底色与柔和星光','moon']
  ];
  let preference = 'auto';
  const valid = mode => modes.some(([id]) => id === mode);
  try {
    const saved = localStorage.getItem(key);
    if (valid(saved)) preference = saved;
  } catch { /* 此设备禁用本地存储。 */ }

  const label = () => modes.find(([id]) => id === preference)[1];
  function sync() {
    const hour = Number(A.timeText(A.now()).slice(0,2));
    const dark = preference === 'auto' ? hour < 6 || hour >= 18 : preference === 'dark';
    screen.classList.toggle('force-dark',dark);
    screen.classList.toggle('force-light',!dark);
    screen.dataset.theme = preference;
    document.querySelectorAll('[data-theme-label]').forEach(el => {
      if (el.textContent !== label()) el.textContent = label();
    });
    document.querySelectorAll('[data-action="set-theme"]').forEach(el => {
      el.setAttribute('aria-pressed',String(el.dataset.mode === preference));
    });
  }
  function options(compact = true) {
    return `<div class="theme-options ${compact ? 'theme-short' : 'theme-list'}" role="group" aria-label="主题模式">
      ${modes.map(([id,title,desc,icon]) => `
        <button data-action="set-theme" data-mode="${id}" aria-pressed="${preference === id}">
          ${A.Icons.draw(icon,compact ? 18 : 25)}
          <span>${title}${compact ? '' : `<small>${desc}</small>`}</span>
          ${compact ? '' : `<i>${A.Icons.check()}</i>`}
        </button>`).join('')}
    </div>`;
  }
  function open() {
    A.showModal(`<section class="sheet-card theme-sheet">
      <div class="sheet-handle"></div>
      <div class="sheet-title-row"><strong class="sheet-title">主题模式</strong>
        <button class="modal-close-x" data-action="close-modal" aria-label="关闭">×</button></div>
      ${options(false)}
    </section>`,{sheet:true});
  }
  function change(mode, closeSheet) {
    if (!valid(mode)) return;
    preference = mode;
    sync();
    if (closeSheet) A.closeModal();
    try { localStorage.setItem(key,mode); }
    catch { A.showToast('本次已切换，浏览器未能保存偏好'); }
  }
  A.theme = { label, options, sync, open, change };
  sync();
})(window.MochiApp);
