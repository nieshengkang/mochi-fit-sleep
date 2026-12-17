/* 四个主入口和小程序胶囊 */
(function (A) {
  A.renderCapsule = () => `<button class="wx-capsule" data-action="open-capsule-menu" aria-label="小程序菜单">${A.Icons.capsule()}</button>`;

  A.renderTabbar = function (activeId, isNight = false) {
    const tabs = [
      ['home','今日','home'],['sport','运动','step'],['sleep','助眠','moon'],['profile','我的',null]
    ].map(([id,label,name])=>({id,label,icon:id==='profile' ? A.Icons.portrait('fine') : A.Icons.draw(name,26)}));
    return `
      <nav class="bottom-tabbar" aria-label="主导航">
        ${tabs
          .map(
            (t) => `
          <button class="tab-item ${activeId === t.id ? 'active' : ''}" data-action="goto" data-page="${t.id}" aria-current="${activeId === t.id ? 'page' : 'false'}">
            ${t.icon}
            <span>${t.label}</span>
            <i class="tab-dot"></i>
          </button>`
          )
          .join('')}
      </nav>
      <div class="home-indicator"></div>
    `;
  };
})(window.MochiApp);
