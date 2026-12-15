/* ==========================================================================
   全链路业务弹窗与底部半屏抽屉（协议、课程、徽章、结算、海报、解锁、空状态/异常状态）
   ========================================================================== */
(function (global) {
  const MochiApp = (global.MochiApp = global.MochiApp || {});

  MochiApp.showModal = function (html, options = {}) {
    const overlay = document.getElementById('modal-overlay');
    if (!overlay) return;
    overlay.className = 'modal-overlay open' + (options.sheet ? ' sheet-mode' : '');
    overlay.innerHTML = html;
  };

  MochiApp.closeModal = function () {
    const overlay = document.getElementById('modal-overlay');
    if (!overlay) return;
    overlay.className = 'modal-overlay';
    overlay.innerHTML = '';
  };

  /* 1. 《用户协议》与《隐私政策》半屏弹窗 */
  MochiApp.openLegalModal = function (docKey) {
    const doc = MochiApp.LEGAL_DOCS[docKey] || MochiApp.LEGAL_DOCS.agreement;
    MochiApp.showModal(
      `
      <div class="sheet-card">
        <div class="sheet-handle"></div>
        <div class="sheet-title-row">
          <span class="sheet-title">${doc.title}</span>
          <button class="modal-close-x" data-action="close-modal">×</button>
        </div>
        <div style="font-size:13px;line-height:1.65;color:#52525B;display:flex;flex-direction:column;gap:10px;margin-bottom:18px;">
          ${doc.paragraphs.map((p) => `<p style="margin:0">${p}</p>`).join('')}
        </div>
        <button class="modal-primary-btn" data-action="accept-legal">已阅读并同意</button>
      </div>
    `,
      { sheet: true }
    );
  };

  /* 2. 03 快捷训练「全部 >」底部课程列表抽屉 */
  MochiApp.openAllCoursesSheet = function () {
    const all = [...MochiApp.QUICK_WORKOUTS, ...MochiApp.EXTRA_COURSES];
    MochiApp.showModal(
      `
      <div class="sheet-card">
        <div class="sheet-handle"></div>
        <div class="sheet-title-row">
          <span class="sheet-title">全部燃脂训练课程</span>
          <button class="modal-close-x" data-action="close-modal">×</button>
        </div>
        <div style="display:flex;flex-direction:column;gap:10px;">
          ${all
            .map(
              (c) => `
            <button class="quick-workout-card" style="width:100%" data-action="start-workout" data-workout-id="${c.id}">
              <div class="qw-icon-circle" style="background:${c.iconBg};color:${c.iconColor}">
                ${c.iconImg ? `<img src="${c.iconImg}" alt="${c.name}">` : MochiApp.Icons[c.iconType === 'moon' ? 'moon' : c.iconType](true)}
              </div>
              <div class="qw-meta">
                <div class="qw-name">${c.name} · <span class="num">${c.minutes}分钟</span></div>
                <div class="qw-dur">${c.desc}</div>
              </div>
              <span style="font-size:12px;font-weight:700;color:#F59E0B">去训练 &gt;</span>
            </button>`
            )
            .join('')}
        </div>
      </div>
    `,
      { sheet: true }
    );
  };

  /* 3. 04 & 05 智能就寝时间选择器 */
  MochiApp.openBedtimePickerSheet = function () {
    const times = ['22:00', '22:30', '23:00', '23:30', '00:00'];
    const cur = MochiApp.state.bedtime;
    const isDarkPage = MochiApp.state.activePage === 'sleep';
    MochiApp.showModal(
      `
      <div class="sheet-card ${isDarkPage ? 'dark-modal' : ''}">
        <div class="sheet-handle"></div>
        <div class="sheet-title-row">
          <span class="sheet-title">设置智能就寝提醒时间</span>
          <button class="modal-close-x" data-action="close-modal">×</button>
        </div>
        <p style="margin:0 0 14px;font-size:12.5px;color:${isDarkPage ? '#94A3B8' : '#71717A'}">煤球会在到点前 15 分钟发出温柔入睡提醒</p>
        <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:10px;margin-bottom:14px;">
          ${times
            .map(
              (t) => `
            <button class="wardrobe-tab-pill num ${cur === t ? 'active' : ''}" style="padding:12px 0;font-size:15px" data-action="pick-bedtime" data-time="${t}">
              ${t}
            </button>`
            )
            .join('')}
        </div>
      </div>
    `,
      { sheet: true }
    );
  };

  /* 4. 05 智能手表同步抽屉 */
  MochiApp.openWatchSyncSheet = function () {
    const s = MochiApp.state;
    MochiApp.showModal(
      `
      <div class="sheet-card">
        <div class="sheet-handle"></div>
        <div class="sheet-title-row">
          <span class="sheet-title">智能手表设备同步</span>
          <button class="modal-close-x" data-action="close-modal">×</button>
        </div>
        <div style="display:flex;flex-direction:column;gap:10px;margin-bottom:14px;">
          ${MochiApp.WATCH_DEVICES.map((d) => {
            const active = s.watchConnected && s.watchDevice === d.name;
            return `
              <button class="quick-workout-card" style="width:100%;border-color:${active ? '#F59E0B' : 'rgba(24,24,27,0.06)'}" data-action="select-watch" data-device="${d.name}">
                <div class="qw-icon-circle" style="background:${active ? '#FEF3C7' : '#F4F4F5'};color:${active ? '#D97706' : '#52525B'}">${MochiApp.Icons.watch()}</div>
                <div class="qw-meta">
                  <div class="qw-name">${d.name}</div>
                  <div class="qw-dur">${d.brand}</div>
                </div>
                <span style="font-size:11.5px;font-weight:700;color:${active ? '#10B981' : '#71717A'}">${active ? '已连接' : '连接'}</span>
              </button>`;
          }).join('')}
        </div>
      </div>
    `,
      { sheet: true }
    );
  };

  /* 5. 05 主题模式选择抽屉 */
  MochiApp.openThemePickerSheet = function () {
    const cur = MochiApp.state.themePref;
    const opts = [
      { id: 'auto', name: '自动昼夜（推荐）', desc: '白天活力浅色 · 夜晚助眠午夜星蓝' },
      { id: 'light', name: '全天浅色活力', desc: '全页面保持通透明亮日间视觉' },
      { id: 'dark', name: '全天深邃夜间', desc: '全局切换为午夜星蓝护眼深色' }
    ];
    MochiApp.showModal(
      `
      <div class="sheet-card">
        <div class="sheet-handle"></div>
        <div class="sheet-title-row">
          <span class="sheet-title">界面主题偏好</span>
          <button class="modal-close-x" data-action="close-modal">×</button>
        </div>
        <div style="display:flex;flex-direction:column;gap:10px;">
          ${opts
            .map(
              (o) => `
            <button class="quick-workout-card" style="width:100%;border-color:${cur === o.id ? '#F59E0B' : 'rgba(24,24,27,0.06)'}" data-action="pick-theme" data-theme="${o.id}">
              <div class="qw-meta">
                <div class="qw-name">${o.name}</div>
                <div class="qw-dur">${o.desc}</div>
              </div>
              <span style="font-size:12px;font-weight:700;color:${cur === o.id ? '#F59E0B' : '#A1A1AA'}">${cur === o.id ? '✓ 使用中' : '选择'}</span>
            </button>`
            )
            .join('')}
        </div>
      </div>
    `,
      { sheet: true }
    );
  };

  /* 6. 05 3D 徽章荣誉详情弹窗 & 全部徽章 */
  MochiApp.openBadgeDetailModal = function (badgeId) {
    const b = MochiApp.BADGES_DATA.find((x) => x.id === badgeId) || MochiApp.BADGES_DATA[0];
    MochiApp.showModal(`
      <div class="modal-card" style="text-align:center;">
        <div style="display:flex;justify-content:flex-end;">
          <button class="modal-close-x" data-action="close-modal">×</button>
        </div>
        <div class="badge-medal ${b.medalStyle}" style="width:92px;height:92px;margin:0 auto 14px;box-shadow:0 12px 28px rgba(245,158,11,0.32)">
          ${b.unlocked ? `<img src="${b.img}" alt="${b.name}" style="width:80px;height:80px">` : MochiApp.Icons.lock(32)}
        </div>
        <div style="display:inline-block;padding:4px 10px;border-radius:999px;background:${b.unlocked ? '#FEF3C7' : '#F4F4F5'};color:${b.unlocked ? '#B45309' : '#71717A'};font-size:11.5px;font-weight:700;margin-bottom:8px;">
          ${b.unlocked ? '★ 已荣获荣誉徽章' : '🔒 尚未解锁'}
        </div>
        <h3 style="margin:0 0 6px;font-size:20px;font-weight:800;">${b.name}</h3>
        <div style="font-size:12px;color:#71717A;margin-bottom:12px;">${b.date} · ${b.reward}</div>
        <p style="margin:0 0 18px;font-size:13.5px;line-height:1.55;color:#52525B;">${b.desc}</p>
        <button class="modal-primary-btn" data-action="close-modal">${b.unlocked ? '继续保持活力' : '去完成挑战'}</button>
      </div>
    `);
  };

  MochiApp.openAllBadgesModal = function () {
    MochiApp.showModal(
      `
      <div class="sheet-card">
        <div class="sheet-handle"></div>
        <div class="sheet-title-row">
          <span class="sheet-title">煤球荣誉徽章馆（12/20）</span>
          <button class="modal-close-x" data-action="close-modal">×</button>
        </div>
        <div class="badges-grid" style="width:100%;gap:14px 8px;margin-bottom:14px;">
          ${MochiApp.BADGES_DATA.map(
            (b) => `
            <button class="badge-tile" data-action="open-badge-detail" data-badge-id="${b.id}">
              <div class="badge-medal ${b.medalStyle}">
                ${b.unlocked ? `<img src="${b.img}" alt="${b.name}">` : MochiApp.Icons.lock(20)}
              </div>
              <span class="badge-title">${b.name}</span>
            </button>`
          ).join('')}
        </div>
        <p style="margin:0;text-align:center;font-size:12px;color:#71717A">点击任意徽章可查看 3D 荣誉详情与解锁条件</p>
      </div>
    `,
      { sheet: true }
    );
  };

  /* 7. 06 运动打卡结算恭喜弹窗 */
  MochiApp.openWorkoutFinishModal = function (summary) {
    MochiApp.showModal(`
      <div class="modal-card" style="text-align:center;background:radial-gradient(circle at 50% 18%,#FFFBEB 0%,#FFFFFF 62%);">
        <img src="../assets/ip/ip_sport_win.webp" alt="运动达标举星奖杯黑猫" style="width:154px;height:154px;object-fit:contain;margin:-6px auto 6px;filter:drop-shadow(0 12px 20px rgba(245,158,11,0.28));">
        <div style="display:inline-block;padding:4px 12px;border-radius:999px;background:#D1FAE5;color:#047857;font-size:12px;font-weight:700;margin-bottom:8px;">✓ 打卡成功 · 太棒啦！</div>
        <h3 style="margin:0 0 6px;font-size:21px;font-weight:800;">${summary.name} 已完成</h3>
        <p style="margin:0 0 14px;font-size:13px;color:#71717A;">煤球为你举起闪亮星光奖杯！</p>
        <div style="display:grid;grid-template-columns:1fr 1fr;gap:10px;background:#FFFFFF;border:1px solid rgba(24,24,27,0.06);border-radius:18px;padding:12px;margin-bottom:14px;">
          <div>
            <div style="font-size:11.5px;color:#71717A">本次燃脂消耗</div>
            <div class="num" style="font-size:22px;font-weight:800;color:#F59E0B">${summary.kcal} 千卡</div>
          </div>
          <div>
            <div style="font-size:11.5px;color:#71717A">获得奖励</div>
            <div class="num" style="font-size:22px;font-weight:800;color:#10B981">+50 活力豆</div>
          </div>
        </div>
        <div style="font-size:12px;color:#B45309;font-weight:600;margin-bottom:14px;" class="num">当前活力豆余额：✦ ${MochiApp.state.beans.toLocaleString()}</div>
        <button class="modal-primary-btn" data-action="confirm-workout-finish">收下奖励并返回运动页</button>
      </div>
    `);
  };

  /* 8. 07 助眠定时器选项抽屉 */
  MochiApp.openSleepTimerSheet = function () {
    const mins = [15, 30, 60];
    const cur = MochiApp.state.sleepPlayer.timerMin;
    MochiApp.showModal(
      `
      <div class="sheet-card dark-modal">
        <div class="sheet-handle"></div>
        <div class="sheet-title-row">
          <span class="sheet-title">设置助眠播放定时</span>
          <button class="modal-close-x" data-action="close-modal">×</button>
        </div>
        <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:10px;">
          ${mins
            .map(
              (m) => `
            <button class="wardrobe-tab-pill num ${cur === m ? 'active' : ''}" style="padding:14px 0;font-size:14.5px;background:${cur === m ? '' : '#243052'};color:${cur === m ? '' : '#E2E8F0'}" data-action="pick-sleep-timer" data-min="${m}">
              ${m} 分钟
            </button>`
            )
            .join('')}
        </div>
      </div>
    `,
      { sheet: true }
    );
  };

  /* 9. 08 晚安睡眠海报分享预览弹窗 */
  MochiApp.openSleepPosterModal = function () {
    const rep = MochiApp.SLEEP_WEEK_REPORTS[MochiApp.state.selectedSleepDayIdx] || MochiApp.SLEEP_WEEK_REPORTS[6];
    MochiApp.showModal(`
      <div class="modal-card dark-modal" style="padding:16px;">
        <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:10px;">
          <span style="font-size:15px;font-weight:700;">晚安睡眠分享海报</span>
          <button class="modal-close-x" data-action="close-modal">×</button>
        </div>
        <div style="border-radius:20px;overflow:hidden;border:1px solid #2A385E;background:#0D1324;margin-bottom:14px;">
          <div style="position:relative;height:185px;">
            <img src="../assets/scenes/scene_sleep_deep.webp" alt="晚安海报" style="width:100%;height:100%;object-fit:cover;object-position:center 40%;">
            <div style="position:absolute;inset:0;background:linear-gradient(to bottom,transparent 45%,#0D1324 100%)"></div>
            <div style="position:absolute;left:14px;bottom:10px;">
              <div style="font-size:11px;color:#CBD5E1">${rep.dateLabel}</div>
              <div style="font-size:20px;font-weight:800;color:#FBBF24" class="num">睡眠评分 ${rep.score} · ${rep.quality}</div>
            </div>
          </div>
          <div style="padding:12px 14px 14px;">
            <div style="display:flex;justify-content:space-between;font-size:12px;color:#94A3B8;margin-bottom:8px;">
              <span>深睡 <strong style="color:#A78BFA">${rep.deepStr}</strong></span>
              <span>浅睡 <strong style="color:#60A5FA">${rep.lightStr}</strong></span>
              <span>REM <strong style="color:#FBBF24">${rep.remStr}</strong></span>
            </div>
            <div style="padding-top:8px;border-top:1px solid rgba(148,163,184,0.16);display:flex;align-items:center;justify-content:space-between;font-size:11px;color:#CBD5E1;">
              <span>煤球运动睡眠助手 · 陪你安心好眠</span>
              <span style="color:#FBBF24">✦ 小程序码</span>
            </div>
          </div>
        </div>
        <button class="modal-primary-btn" data-action="save-poster-toast">保存到相册并分享给好友</button>
      </div>
    `);
  };

  /* 10. 09 装扮解锁确认弹窗 */
  MochiApp.openUnlockOutfitModal = function (outfitId) {
    const item = MochiApp.getOutfitById(outfitId);
    const canAfford = MochiApp.state.beans >= item.price;
    MochiApp.showModal(`
      <div class="modal-card" style="text-align:center;">
        <div style="display:flex;justify-content:flex-end;">
          <button class="modal-close-x" data-action="close-modal">×</button>
        </div>
        <div style="margin:0 auto 10px;width:76px;height:76px;border-radius:20px;background:#FFFBEB;display:flex;align-items:center;justify-content:center;">
          ${MochiApp.getOutfitThumbSvg(item.id)}
        </div>
        <h3 style="margin:0 0 6px;font-size:19px;font-weight:800;">解锁「${item.name}」</h3>
        <p style="margin:0 0 12px;font-size:13px;color:#52525B;line-height:1.5;">${item.desc}</p>
        <div style="padding:10px;border-radius:14px;background:#F4F4F5;font-size:12.5px;margin-bottom:16px;" class="num">
          消耗 <strong style="color:#D97706">✦ ${item.price} 活力豆</strong>（当前余额：${MochiApp.state.beans.toLocaleString()}）
        </div>
        <div style="display:flex;flex-direction:column;gap:8px;">
          ${
            canAfford
              ? `<button class="modal-primary-btn" data-action="confirm-unlock-outfit" data-outfit-id="${item.id}">确认兑换并立即穿戴</button>`
              : `<button class="modal-primary-btn" style="background:#9CA3AF;box-shadow:none" data-action="close-modal">活力豆不足，去运动赚豆</button>`
          }
          <button class="modal-secondary-btn" data-action="close-modal">再想想</button>
        </div>
      </div>
    `);
  };

  /* 11. 微信胶囊安全区菜单 */
  MochiApp.openCapsuleMenu = function () {
    MochiApp.showModal(
      `
      <div class="sheet-card">
        <div class="sheet-handle"></div>
        <div class="sheet-title-row">
          <span class="sheet-title">煤球运动睡眠助手 · 快捷菜单</span>
          <button class="modal-close-x" data-action="close-modal">×</button>
        </div>
        <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:10px;margin-bottom:12px;">
          <button class="quick-workout-card" style="flex-direction:column;justify-content:center;padding:12px 6px" data-action="preview-state" data-state="empty">
            <span style="font-size:18px">🔍</span>
            <span style="font-size:12px;font-weight:700">空状态预览</span>
          </button>
          <button class="quick-workout-card" style="flex-direction:column;justify-content:center;padding:12px 6px" data-action="preview-state" data-state="error">
            <span style="font-size:18px">⚡</span>
            <span style="font-size:12px;font-weight:700">网络异常预览</span>
          </button>
          <button class="quick-workout-card" style="flex-direction:column;justify-content:center;padding:12px 6px" data-action="reset-demo">
            <span style="font-size:18px">↺</span>
            <span style="font-size:12px;font-weight:700">重置演示数据</span>
          </button>
        </div>
        <button class="modal-secondary-btn" data-action="close-modal">取消</button>
      </div>
    `,
      { sheet: true }
    );
  };

  /* 12. 系统空状态 (ip_state_empty.webp) & 网络异常 (ip_state_error.webp) 预览弹窗 */
  MochiApp.openSystemStateModal = function (type) {
    const isError = type === 'error';
    MochiApp.showModal(`
      <div class="modal-card" style="text-align:center;">
        <div style="display:flex;justify-content:flex-end;">
          <button class="modal-close-x" data-action="close-modal">×</button>
        </div>
        <img src="../assets/ip/${isError ? 'ip_state_error.webp' : 'ip_state_empty.webp'}" alt="${isError ? '网络异常' : '暂无记录'}"
          style="width:162px;height:162px;object-fit:contain;margin:-6px auto 8px;filter:drop-shadow(0 12px 20px rgba(24,24,27,0.14));">
        <div style="display:inline-block;padding:3px 10px;border-radius:999px;background:${isError ? '#FEE2E2' : '#FEF3C7'};color:${isError ? '#B91C1C' : '#B45309'};font-size:11px;font-weight:700;margin-bottom:8px;">
          ${isError ? '系统异常态 · ip_state_error' : '系统空状态 · ip_state_empty'}
        </div>
        <h3 style="margin:0 0 6px;font-size:18px;font-weight:800;">
          ${isError ? '哎呀，信号掉进星云里啦' : '暂时还没有找到相关记录'}
        </h3>
        <p style="margin:0 0 16px;font-size:13px;line-height:1.5;color:#71717A;">
          ${isError ? '网络开小差了，请检查 Wi-Fi 或移动网络后轻点重试。' : '去完成一次轻量运动或夜间助眠记录，煤球会为你点亮数据档案哦！'}
        </p>
        <button class="modal-primary-btn" data-action="retry-system-state" data-state="${type}">
          ${isError ? '重新加载数据' : '去开启今日活力'}
        </button>
      </div>
    `);
  };
})(window);
