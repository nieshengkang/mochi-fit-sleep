/* 01 按需登录、05 我的与本机记录、09 煤球装扮 */
(function (A) {
  'use strict';

  const accountName = () => A.state.demo ? '演示账号' : '本机体验账号';
  const trophyId = 'star_trophy';
  const kinds = { workouts: '运动', sessions: '助眠', journals: '晨记' };
  const recordName = kind => kind === 'journals' ? '晨记' : kinds[kind] + '记录';
  let authFlow = null;
  let afterConfirm = null;

  function reset() {
    afterConfirm = null;
    authFlow = null;
    A.state.agreedTerms = false;
  }

  function sheet(title, body) {
    A.showModal(`
      <section class="sheet-card account-sheet" role="dialog" aria-label="${title}">
        <div class="sheet-handle"></div>
        <div class="sheet-title-row">
          <strong class="sheet-title">${title}</strong>
          <button class="modal-close-x" data-action="close-modal" aria-label="关闭">×</button>
        </div>
        ${body}
      </section>`, { sheet: true });
  }

  // 取消包括点遮罩退出。登录和后续的保存授权是独立的两次选择。
  function confirmAction(title, body, label, onConfirm, options = {}) {
    afterConfirm = onConfirm;
    A.showModal(`
      <section class="modal-card account-confirm" role="dialog" aria-label="${title}">
        <h3>${title}</h3>
        <p>${body}</p>
        <button class="modal-primary-btn${options.danger ? ' account-danger' : ''}"
          data-action="account-confirm">${label}</button>
        <button class="modal-secondary-btn" data-action="close-modal">${options.cancelText || '取消'}</button>
      </section>`, {
      onClose() {
        afterConfirm = null;
        options.onCancel?.();
      }
    });
  }

  function login(callback, onCancel) {
    if (A.state.isLoggedIn) {
      callback?.();
      return;
    }
    authFlow = { callback, onCancel };
    A.state.agreedTerms = false;
    A.closeModal();
    A.navigateTo('login');
  }

  function finishLogin(accept) {
    if (accept && !A.state.isLoggedIn) {
      if (!A.state.agreedTerms) {
        document.getElementById('agreement-row')?.classList.add('shake');
        A.showToast('请先阅读并勾选用户协议和隐私政策');
        return;
      }
      if (!A.loginLocal()) {
        A.showToast('登录失败，请检查浏览器存储权限');
        return;
      }
    }
    const flow = authFlow;
    reset();
    A.goBack();
    if (accept) {
      if (flow?.callback) flow.callback();
      else A.showToast('已登录' + accountName());
    } else {
      flow?.onCancel?.();
    }
  }

  function requestSave(callback, onCancel) {
    if (!A.state.isLoggedIn) {
      login(() => requestSave(callback, onCancel), onCancel);
    } else if (A.state.saveEnabled) {
      callback?.();
    } else {
      confirmAction('开启记录保存？',
        '运动和助眠满 5 分钟后会自动保存。晨记在你选择感受时保存。' +
          (A.state.demo ? '记录仅在演示中可见，退出演示即清除。' : '记录只保存在本机浏览器，可在「我的」关闭保存或删除记录。'),
        '同意并开启', () => {
          if (!A.setSaving(true)) {
            A.showToast('开启失败，请检查浏览器存储权限');
            onCancel?.();
            return;
          }
          A.renderActivePage();
          callback?.();
        }, { cancelText: '暂不开启', onCancel });
    }
  }

  function renderLogin() {
    const I = A.Icons;
    const checked = A.state.agreedTerms;
    const logged = A.state.isLoggedIn;
    return `
      <div class="page-shell theme-day account-welcome">
        ${A.renderCapsule()}
        <div class="login-page">
          <div class="login-top-bar">
            <button class="skip-link" data-action="account-cancel">${I.back()}${logged ? '返回' : '先逛逛'}</button>
          </div>
          <div class="login-hero">
            <div class="login-halo-stage">
              <div class="login-halo-circle"></div>
              <span class="login-deco-icon login-deco-moon">${I.moon(false)}</span>
              <span class="login-deco-icon login-deco-bolt">${I.leaf()}</span>
              <span class="login-deco-icon login-deco-star">${I.sparkle(26)}</span>
              <span class="login-deco-dot login-dot-amber"></span>
              <span class="login-deco-dot login-dot-purple"></span>
              <img class="login-cat-img" src="${A.asset('ip/ip_master.webp')}" alt="煤球">
            </div>
            <h1 class="login-title">煤球运动睡眠助手</h1>
            <p class="login-subtitle">白天轻盈运动，夜晚安心好眠</p>
          </div>
          <div class="login-actions">
            <p class="account-local-note">${logged ? '已登录' + accountName() : '模拟登录体验，不读取微信资料'}</p>
            <button class="wechat-login-btn" data-action="${logged ? 'account-cancel' : 'account-sign-in'}">
              ${logged ? '返回' : I.wechatBubbles() + ' 微信一键登录'}
            </button>
            ${logged ? '' : `
              <div id="agreement-row" class="agreement-row">
                <button type="button" class="agree-checkbox${checked ? ' checked' : ''}"
                  role="checkbox" aria-checked="${checked}" data-action="account-agree"
                  aria-label="同意用户协议和隐私政策">${checked ? I.check() : ''}</button>
                <span>我已阅读并同意 <button class="agree-link" data-action="account-terms">《用户协议》</button>与<button class="agree-link" data-action="account-privacy">《隐私政策》</button></span>
              </div>`}
          </div>
        </div>
        <div class="home-indicator"></div>
      </div>`;
  }

  function legal(privacy) {
    const paragraphs = privacy ? [
      '本原型使用本机体验账号，不读取微信账号、步数或手表数据，不向服务器发送个人记录。',
      '登录后可以在本机保存装扮。另行同意保存记录后，会保留有效运动、音频播放的时间和时长，以及你填写的晨记、上床与起床时间，用于回顾和解锁装扮。',
      '记录保留在当前浏览器，直至手动删除、注销账号或清除浏览器数据。退出后，用同一浏览器再次登录仍能看到历史记录，请勿在公用设备上填写私人信息。演示账号的记录独立存放，退出演示即清除。',
      '在「我的」可随时关闭后续保存、查看或删除记录。关闭保存不会清除已有记录。'
    ] : [
      '煤球陪你计时、听雨声和记录醒来的感受。可先体验，登录后再选择是否保存记录。',
      '这是本机演示原型。请根据身体情况选择运动项目，如感到不适请停止。播放时长不代表睡眠时长，晨记仅作个人回顾。',
      '衣橱装扮仅供本机体验，无需付费。注销账号会立即清除本机账号的记录、穿搭和已解锁奖励。'
    ];
    sheet(privacy ? '隐私政策' : '用户协议',
      paragraphs.map(t => `<p>${t}</p>`).join('') +
      '<button class="modal-secondary-btn" data-action="close-modal">返回</button>');
  }

  function row(action, icon, label, info = '') {
    return `<button class="setting-row" data-action="account-${action}">
      <span class="setting-left">${icon}${label}</span>
      <span class="setting-right">${info}${A.Icons.back()}</span>
    </button>`;
  }

  function settingToggle() {
    const on = A.state.saveEnabled;
    return `<button class="setting-row" data-action="account-toggle" role="switch" aria-checked="${on}">
      <span class="setting-left">${A.Icons.draw('saved')}记录保存</span>
      <span class="toggle-switch${on ? ' on' : ''}"><span class="toggle-knob"></span></span>
    </button>`;
  }

  function stat(action, icon, label, value, unit, theme) {
    return `<button class="profile-stat-col ${theme}" data-action="account-${action}">
      <span class="profile-stat-label">${icon}${label}</span>
      <span class="profile-stat-num num">${value} <small>${unit}</small></span>
    </button>`;
  }

  function renderProfile() {
    const I = A.Icons;
    const r = A.records();
    const logged = A.state.isLoggedIn;
    const equipped = A.getOutfitById(r.equippedOutfit);
    const today = A.dayKey();
    const nights = A.recentDays().filter(day => r.journals[day]).length;
    const waiting = pendingCount();
    return `
      <div class="page-shell theme-day account-profile">
        ${A.renderCapsule()}
        <div class="page-scroll has-tabbar page-pad">
          <header class="profile-header-block">
            <h1 class="profile-title">我的</h1>
            <div class="profile-date">${A.dateLabel(today)} 周${A.weekday(today)}</div>
          </header>
          <section class="card profile-user-card">
            <button class="profile-user-left" data-action="account-${logged ? 'settings' : 'enable'}">
              <span class="profile-avatar-ring">
                <span class="profile-avatar-inner" data-outfit="${equipped.id}"><img src="${equipped.avatarImg}" alt="煤球头像 · ${equipped.name}"></span>
              </span>
              <span>
                <strong class="profile-name">${logged ? '我和煤球' : '登录保存记录'}</strong>
                <span class="profile-id">${logged ? accountName() : '游客模式'}</span>
              </span>
            </button>
            <button class="wardrobe-entry-btn" data-action="account-wardrobe">${I.draw('hanger',20)}煤球装扮</button>
          </section>
          <section class="card profile-stats-card">
            ${stat('workouts', I.draw('step',36), '累计运动', r.workouts.length, '次', 'acc-amber')}
            ${stat('journals', I.draw('morning',36), '近七天晨记', nights, '晚', 'acc-mint')}
            ${stat('wardrobe', I.draw('tee',36), '已解锁装扮', A.outfitCount(r), '/ ' + A.OUTFITS_DATA.length, 'acc-violet')}
          </section>
          <section class="card account-award">
            <div>
              <span class="account-award-label">${r.trophy ? I.sparkle() + ' 已解锁' : I.lock(14) + ' 待解锁'}</span>
              <h2>冠军星光奖杯</h2>
              <p>${r.trophy ? '这颗星星送给你！煤球为你举起了奖杯。' : '首次保存满 5 分钟的运动或助眠记录，就能解锁。'}</p>
              <div class="account-award-actions">
                ${r.trophy ? '<button data-action="account-trophy">去衣橱看看</button>' :
                  '<button data-action="goto" data-page="sport">去运动</button><button data-action="goto" data-page="sleep">去助眠</button>'}
              </div>
            </div>
            <img src="${A.asset('ip/ip_sport_win.webp')}" alt="举星光奖杯的煤球">
          </section>
          <section class="card settings-card">
            ${row('workouts', I.draw('book'), '我的记录', waiting ? waiting + ' 条待同步' : '运动 · 助眠 · 晨记')}
            ${logged ? settingToggle() : ''}
            ${row('theme', I.draw('dayNight'), '主题模式', '<span data-theme-label>' + A.theme.label() + '</span>')}
            ${row('settings', I.draw('shield'), '账号与隐私')}
            ${row('terms', I.draw('terms'), '用户协议')}
          </section>
        </div>
        ${A.renderTabbar('profile')}
      </div>`;
  }

  function pendingCount() {
    const r = A.records();
    return [...r.sessions, ...r.workouts, ...Object.values(r.journals)].filter(entry => entry.pending).length;
  }

  function pendingNotice() {
    const n = pendingCount();
    return n ? `还有 ${n} 条记录待同步，此操作将丢弃这些记录。` : '';
  }

  function settings() {
    const I = A.Icons;
    const logged = A.state.isLoggedIn;
    sheet('账号与隐私', `
      <p>${logged ? accountName() + '。关闭保存后，历史记录和已解锁装扮仍会保留。' : '现在是游客模式。登录后可以保存穿搭，也可以选择开启记录保存。'}</p>
      ${logged ? settingToggle() + row('workouts', I.draw('book'), '查看和删除记录') : ''}
      ${row('privacy', I.draw('privacy'), '隐私政策')}
      ${row('terms', I.draw('terms'), '用户协议')}
      ${logged ? row('logout', I.draw('leave'), '退出登录') + row('unregister', I.draw('remove'), '注销账号') :
        '<button class="modal-primary-btn" data-action="account-login">登录体验账号</button>'}`);
  }

  function toggleSaving() {
    if (!A.state.saveEnabled) {
      requestSave(() => A.showToast('已开启记录保存'));
      return;
    }
    confirmAction('关闭记录保存？', '以后的运动、助眠和晨记将不再自动保存。已保存的记录可以在「我的记录」中查看和删除。' + pendingNotice(),
      '确认关闭', () => {
        if (!A.setSaving(false)) return A.showToast('未能关闭保存，请重试');
        A.renderActivePage();
        A.showToast('已关闭记录保存');
      });
  }

  function logout(remove) {
    confirmAction(remove ? '注销' + accountName() + '？' : '退出登录？', remove ?
      '立即清除当前账号的运动、助眠、晨记、穿搭和装扮奖励。删除后无法恢复。' :
      '退出后将返回游客模式。已保存的记录和装扮在再次登录后可以查看。' + pendingNotice(),
      remove ? '确认注销并删除' : '确认退出', () => {
        if (!A.logoutLocal(remove)) return A.showToast('操作失败，请重试');
        reset();
        A.renderActivePage();
        A.showToast(remove ? '账号已注销' : '已退出登录');
      }, { danger: remove });
  }

  function recordList(kind) {
    if (!A.state.isLoggedIn) {
      sheet('我的记录', `
        <p>游客体验不保留历史。登录并开启保存后，就能在这里回看运动、助眠和晨记。</p>
        <button class="modal-primary-btn" data-action="account-enable">登录保存记录</button>`);
      return;
    }
    const records = A.records()[kind];
    const isJournal = kind === 'journals';
    const items = isJournal
      ? Object.keys(records).filter(day => /^\d{4}-\d{2}-\d{2}$/.test(day)).sort().reverse().map(day => {
          const entry = records[day];
          const times = entry.bedAt && entry.wakeAt ? ` · ${A.timeText(entry.bedAt)} 至 ${A.timeText(entry.wakeAt)}` : '';
          return { id: day, title: A.moodLabel(entry.mood), desc: day + times, pending: entry.pending };
        })
      : [...records].sort((a, b) => b.startAt - a.startAt).map(entry => {
          const title = kind === 'sessions' ? '雨声与猫呼噜' : A.QUICK_WORKOUTS.find(w => w.id === entry.type)?.name || '运动';
          return {
            id: entry.id, title: `${title} · ${A.formatTime(entry.seconds)}`,
            desc: `${A.dayKey(entry.startAt)} ${A.timeText(entry.startAt)}${entry.interrupted ? ' · 中断' : ''}`,
            pending: entry.pending
          };
        });
    const empty = `
      <div class="account-empty">
        <img src="${A.asset('ip/ip_state_empty.webp')}" alt="">
        <p>还没有保存过${recordName(kind)}</p>
        ${!A.state.saveEnabled ? '<button class="modal-primary-btn" data-action="account-enable">开启记录保存</button>' : ''}
      </div>`;
    sheet('我的记录', `
      <div class="account-record-types">
        ${Object.entries(kinds).map(([key, name]) => `
          <button aria-pressed="${key === kind}" data-action="account-${key}">${name}</button>`).join('')}
      </div>
      ${items.length ? items.map(item => `
        <div class="account-record">
          <div>
            <strong>${item.title}</strong>
            ${item.pending ? '<span class="account-pending">待同步</span>' : ''}
            <small>${item.desc}</small>
          </div>
          <button data-action="account-delete" data-kind="${kind}" data-key="${encodeURIComponent(item.id)}"
            aria-label="删除 ${item.desc} ${item.title}">删除</button>
        </div>`).join('') : empty}`);
  }

  function askDelete(kind, key) {
    confirmAction(`删除这条${recordName(kind)}？`,
      '删除后，相关统计和回顾会随之更新。此操作无法撤销。', '确认删除', () => {
        const removed = A.deleteActivity(kind, key);
        A.renderActivePage();
        recordList(kind);
        if (removed === false) A.showToast('删除失败，请重试');
      }, { danger: true, onCancel: () => recordList(kind) });
  }

  function outfitTile(item, current, preview, records) {
    const selected = item.id === preview;
    const locked = !A.ownsOutfit(item, records);
    let status = '已拥有';
    let style = 'owned';
    if (locked) {
      status = '待解锁';
      style = 'locked';
    } else if (current === item.id) {
      status = '已穿戴';
      style = 'wearing';
    } else if (selected) {
      status = '试穿中';
      style = 'trying';
    }
    return `
      <button class="outfit-item-card${selected ? ' selected' : ''}${locked ? ' locked-card' : ''}"
        aria-pressed="${selected}" data-action="account-try" data-outfit-id="${item.id}">
        ${locked ? `<span class="outfit-lock-badge">${A.Icons.lock(15)}</span>` : ''}
        <span class="outfit-thumb-box" aria-hidden="true">${A.getOutfitThumbHtml(item, locked)}</span>
        <span class="outfit-name">${item.name}</span>
        <span class="outfit-status-pill ${style}">${status}</span>
      </button>`;
  }

  function renderWardrobe() {
    const r = A.records();
    const I = A.Icons;
    const item = A.getOutfitById(A.state.previewOutfit || r.equippedOutfit);
    const changed = item.id !== r.equippedOutfit;
    const scene = item.stageType === 'scene';
    return `
      <div class="page-shell theme-day account-wardrobe">
        ${A.renderCapsule()}
        <header class="subpage-header">
          <button class="back-btn" data-action="account-back" aria-label="返回">${I.back()}</button>
          <span class="subpage-title">煤球装扮</span>
        </header>
        <div class="page-scroll">
          <div class="wardrobe-body">
            <section class="wardrobe-stage-card${scene ? ' sleep-scene' : ''}" data-outfit="${item.id}" aria-live="polite">
              ${scene ? '' : `
                <div class="wardrobe-podium"></div>
                <span class="wardrobe-star">${item.id === 'cloud_cap' ? I.moon() : item.id === 'aurora_phones' ? I.musicNote() : I.sparkle(21)}</span>
                <span class="wardrobe-star">${I.sparkle(15)}</span>
                <span class="wardrobe-star">${I.sparkle(24)}</span>
                <span class="wardrobe-star">${I.sparkle(16)}</span>`}
              <img class="${scene ? 'wardrobe-stage-scene' : 'wardrobe-stage-cat'}" src="${item.stageImg}" alt="煤球 · ${item.name}">
              <span class="wardrobe-current-tag">${changed ? '试穿中' : '已穿戴'} · ${item.name}</span>
            </section>
            <div class="section-header-row">
              <span class="section-heading">我的衣橱</span>
              <span class="account-collection">已解锁 ${A.outfitCount(r)} / ${A.OUTFITS_DATA.length}</span>
            </div>
            <section class="wardrobe-grid">
              ${A.OUTFITS_DATA.map(o => outfitTile(o, r.equippedOutfit, item.id, r)).join('')}
            </section>
            <p class="account-local-note">${changed ? '保存后，「我的」头像也会换上这套装扮' : '选一件装扮，给煤球试穿吧'}</p>
          </div>
        </div>
        <div class="wardrobe-bottom-bar">
          <button class="wardrobe-save-btn" data-action="account-save-outfit" ${changed ? '' : 'disabled'}>
            ${changed ? '保存当前装扮' : '已穿戴'}
          </button>
          <div class="home-indicator"></div>
        </div>
      </div>`;
  }

  function tryOutfit(id) {
    const item = A.OUTFITS_DATA.find(o => o.id === id);
    if (!item) return;
    if (!A.ownsOutfit(item, A.records())) {
      sheet('冠军星光奖杯', `
        <img class="account-trophy-img" src="${A.asset('ip/ip_sport_win.webp')}" alt="举着奖杯的煤球">
        <p>首次保存满 5 分钟的运动或助眠记录，奖杯就会出现在你的衣橱里。</p>
        <button class="modal-secondary-btn" data-action="close-modal">继续挑选</button>`);
      return;
    }
    A.state.previewOutfit = id;
    A.renderActivePage();
  }

  function saveOutfit() {
    const id = A.state.previewOutfit;
    // 保存穿搭只需要登录，不连带打开个人记录保存。
    login(() => {
      A.state.previewOutfit = id;
      const saved = A.equip(id);
      A.renderActivePage();
      A.showToast(saved ? '已保存装扮并更新头像' : '未能保存装扮，请重试');
    }, () => tryOutfit(id));
  }

  function beforeLeave(target) {
    if (A.state.activePage === 'login' && target !== 'login') reset();
    if (A.state.activePage !== 'wardrobe' || target === 'login') return true;
    const r = A.records();
    if (!A.state.previewOutfit || A.state.previewOutfit === r.equippedOutfit) return true;
    confirmAction('放弃这次试穿？', '装扮尚未保存。放弃后，头像和穿搭保持原样。', '放弃试穿', () => {
      A.state.previewOutfit = r.equippedOutfit;
      if (typeof target === 'function') target();
      else if (target) A.navigateTo(target);
      else A.goBack();
    }, { cancelText: '继续试穿' });
    return false;
  }

  function render(pageId) {
    switch (pageId) {
      case 'login': return renderLogin();
      case 'profile': return renderProfile();
      case 'wardrobe': return renderWardrobe();
      default: return '';
    }
  }

  function action(name, el) {
    switch (name) {
      case 'account-login': login(); break;
      case 'account-agree':
        A.state.agreedTerms = !A.state.agreedTerms;
        el.setAttribute('aria-checked', String(A.state.agreedTerms));
        el.classList.toggle('checked', A.state.agreedTerms);
        el.innerHTML = A.state.agreedTerms ? A.Icons.check() : '';
        break;
      case 'account-cancel': finishLogin(false); break;
      case 'account-sign-in': finishLogin(true); break;
      case 'account-terms': legal(false); break;
      case 'account-privacy': legal(true); break;
      case 'account-settings': settings(); break;
      case 'account-enable': requestSave(() => A.showToast('已开启记录保存')); break;
      case 'account-toggle': toggleSaving(); break;
      case 'account-logout': logout(false); break;
      case 'account-unregister': logout(true); break;
      case 'account-confirm': {
        const callback = afterConfirm;
        afterConfirm = null;
        A.closeModal();
        callback?.();
        break;
      }
      case 'account-workouts':
      case 'account-sessions':
      case 'account-journals': recordList(name.slice('account-'.length)); break;
      case 'account-delete': askDelete(el.dataset.kind, decodeURIComponent(el.dataset.key)); break;
      case 'account-wardrobe':
        A.state.previewOutfit = A.records().equippedOutfit;
        A.navigateTo('wardrobe');
        break;
      case 'account-trophy':
        A.navigateTo('wardrobe');
        tryOutfit(trophyId);
        break;
      case 'account-back':
        if (beforeLeave()) A.goBack();
        break;
      case 'account-try': tryOutfit(el.dataset.outfitId); break;
      case 'account-save-outfit': saveOutfit(); break;
      default: return false;
    }
    return true;
  }

  A.account = { render, action, requestSave, login, beforeLeave, reset };
})(window.MochiApp);
