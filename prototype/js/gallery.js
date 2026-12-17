/* 仅在精修版原型的控制台与体验菜单提供图标对照。 */
(function(A){
  const {draw,portrait} = A.Icons;
  const board = document.createElement('dialog');
  board.className = 'mq-board';
  board.setAttribute('aria-labelledby','mq-title');
  const group = (tag, title, rows) => `<section class="mq-block mq-${tag}"><h3>${title}</h3>
    <div class="mq-cells">${rows.map(([name,label])=>`<div>${tag==='moods'?portrait(name):draw(name,tag==='stats'?36:24)}<span>${label}</span></div>`).join('')}</div>
  </section>`;
  // 灰白与彩色共用同一件装扮。此处只对照设计效果，不切换账号权益。
  const outfitPair = item => `<section class="mq-pair" data-outfit="${item.id}">
    <h3>${item.name}</h3>
    <div class="mq-looks">${[true,false].map(locked => {
      const label = locked ? '未解锁' : '已解锁';
      return `<figure class="${locked ? 'is-locked' : 'is-unlocked'}">
        <img class="mq-portrait" src="${locked ? item.lockedStageImg : item.stageImg}" alt="${label} · 煤球戴上${item.name}">
        <span class="mq-sample">${A.getOutfitThumbHtml(item,locked)}</span>
        <figcaption>${locked ? A.Icons.lock(15) : A.Icons.sparkle(16)}${label}</figcaption>
      </figure>`;
    }).join('')}</div>
  </section>`;
  board.innerHTML=`<header><div><small>煤球运动睡眠助手</small><h2 id="mq-title">图标一览</h2></div>
    <button type="button" class="mq-switch">装扮配色</button>
    <button type="button" class="mq-dismiss" aria-label="关闭预览" autofocus>×</button></header>
    <div class="mq-grid">
      ${group('stats','我的 · 个人统计',[['step','累计运动'],['morning','近七天晨记'],['tee','已解锁装扮']])}
      ${group('moods','晨记 · 醒来的感受',[['good','睡得不错'],['fine','一般'],['poor','没休息好']])}
      ${group('tools','记录与账号',[['book','我的记录'],['saved','记录保存'],['shield','账号与隐私'],['terms','用户协议'],['privacy','隐私政策'],['hanger','煤球装扮'],['leave','退出登录'],['remove','注销账号']])}
      ${group('daily','今日与助眠',[['home','今日'],['sun','早安'],['moon','助眠'],['alarm','定时停止'],['dayNight','主题模式']])}
    </div>
    <div class="mq-outfits" hidden>${A.OUTFITS_DATA.filter(item => item.lockedStageImg).map(outfitPair).join('')}</div>`;
  document.body.append(board);
  const trigger=`<button type="button" class="mq-show" data-mq-preview>${draw('tee',23)}<span>图标一览</span><b>↗</b></button>`;
  document.querySelector('.console-body').insertAdjacentHTML('afterbegin',trigger);
  const switcher = board.querySelector('.mq-switch');
  const colors = board.querySelector('.mq-outfits');
  function showColors(active) {
    board.querySelector('.mq-grid').hidden = active;
    colors.hidden = !active;
    board.querySelector('h2').textContent = active ? '装扮配色' : '图标一览';
    switcher.textContent = active ? '图标一览' : '装扮配色';
    board.scrollTop = 0;
  }
  switcher.onclick=()=>showColors(colors.hidden);
  document.addEventListener('click', e=>{
    if(e.target.closest('[data-mq-preview]')) {
      if(e.target.closest('.sheet-card')) A.closeModal();
      showColors(false);
      board.showModal();
    }
  });
  board.querySelector('.mq-dismiss').onclick=()=>board.close();
  board.addEventListener('click', e=>{
    if(e.target!==board) return;
    const b=board.getBoundingClientRect();
    if(e.clientX < b.left || e.clientX > b.right || e.clientY < b.top || e.clientY > b.bottom) board.close();
  });
  if(location.hash==='#icons') board.showModal();
  if(location.hash==='#outfits') {
    showColors(true);
    board.showModal();
  }
})(window.MochiApp);

// 仅用于浏览器原型的直达链接，不打断正在恢复的运动。
if (!MochiApp.training.isActive()) {
  if (location.hash === '#profile') MochiApp.navigateTo('profile');
  if (location.hash === '#wardrobe') {
    MochiApp.navigateTo('profile');
    MochiApp.navigateTo('wardrobe');
  }
}
