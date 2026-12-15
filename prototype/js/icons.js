/* ==========================================================================
   统一风格矢量 SVG 图标库 & 09 煤球衣橱 3D 盲盒质感 SVG 道具插画
   ========================================================================== */
(function (global) {
  const MochiApp = (global.MochiApp = global.MochiApp || {});

  MochiApp.Icons = {
    home: (active) => `
      <svg viewBox="0 0 24 24" fill="${active ? 'currentColor' : 'none'}" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
        <path d="M3 10.5L12 3l9 7.5V20a1.5 1.5 0 0 1-1.5 1.5h-4.8v-6.2a1.2 1.2 0 0 0-1.2-1.2h-3a1.2 1.2 0 0 0-1.2 1.2v6.2H4.5A1.5 1.5 0 0 1 3 20v-9.5z"/>
      </svg>`,
    runner: () => `
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
        <circle cx="14.5" cy="4.5" r="2"/>
        <path d="M8.5 9.5l3.2-1.2 2.8 2.4 3.5-.6"/>
        <path d="M11.7 8.3l-1.5 5.2-4.2 3.8"/>
        <path d="M10.2 13.5l3.8 2.5 1.2 4.8"/>
      </svg>`,
    moon: (filled) => `
      <svg viewBox="0 0 24 24" fill="${filled ? 'currentColor' : 'none'}" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
        <path d="M20.5 14.5A8.5 8.5 0 0 1 9.5 3.5a8.5 8.5 0 1 0 11 11z"/>
      </svg>`,
    user: (active) => `
      <svg viewBox="0 0 24 24" fill="${active ? 'currentColor' : 'none'}" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
        <circle cx="12" cy="7.5" r="3.8"/>
        <path d="M4.8 20.2c.9-3.6 3.7-5.5 7.2-5.5s6.3 1.9 7.2 5.5"/>
      </svg>`,
    back: () => `
      <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round">
        <path d="M15 18l-6-6 6-6"/>
      </svg>`,
    capsule: () => `
      <div class="wx-capsule-btn" aria-hidden="true">
        <svg width="18" height="6" viewBox="0 0 18 6" fill="currentColor">
          <circle cx="3" cy="3" r="1.5"/>
          <circle cx="9" cy="3" r="1.9"/>
          <circle cx="15" cy="3" r="1.5"/>
        </svg>
      </div>
      <span class="wx-capsule-divider"></span>
      <div class="wx-capsule-btn" aria-hidden="true">
        <svg width="16" height="16" viewBox="0 0 16 16" fill="none">
          <circle cx="8" cy="8" r="6.2" stroke="currentColor" stroke-width="1.5"/>
          <circle cx="8" cy="8" r="2.7" fill="currentColor"/>
        </svg>
      </div>`,
    wechatBubbles: () => `
      <svg width="24" height="24" viewBox="0 0 24 24" fill="currentColor">
        <path d="M9.5 4C5.36 4 2 6.79 2 10.22c0 1.95 1.09 3.69 2.79 4.83l-.7 2.08 2.42-1.22c.94.29 1.94.45 2.99.45.28 0 .56-.01.83-.04A5.5 5.5 0 0 1 10 14.5c0-3.04 2.91-5.5 6.5-5.5.42 0 .83.04 1.23.1C16.95 6.13 13.56 4 9.5 4zm-2.4 4.8a.95.95 0 1 1 0 1.9.95.95 0 0 1 0-1.9zm4.8 0a.95.95 0 1 1 0 1.9.95.95 0 0 1 0-1.9z"/>
        <path d="M16.5 10.2c-3.04 0-5.5 2.04-5.5 4.55 0 2.51 2.46 4.55 5.5 4.55.77 0 1.51-.13 2.18-.37l1.82.92-.52-1.56c1.22-.9 2.02-2.16 2.02-3.54 0-2.51-2.46-4.55-5.5-4.55zm-1.8 4.4a.75.75 0 1 1 0-1.5.75.75 0 0 1 0 1.5zm3.6 0a.75.75 0 1 1 0-1.5.75.75 0 0 1 0 1.5z"/>
      </svg>`,
    check: () => `
      <svg width="12" height="12" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round">
        <path d="M3.5 8.5l3 3 6-7"/>
      </svg>`,
    sun: () => `
      <svg width="20" height="20" viewBox="0 0 24 24" fill="#F59E0B">
        <circle cx="12" cy="12" r="4.5"/>
        <g stroke="#F59E0B" stroke-width="2" stroke-linecap="round">
          <path d="M12 2.5v2.2M12 19.3v2.2M4.9 4.9l1.6 1.6M17.5 17.5l1.6 1.6M2.5 12h2.2M19.3 12h2.2M4.9 19.1l1.6-1.6M17.5 6.5l1.6-1.6"/>
        </g>
      </svg>`,
    heart: () => `
      <svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor">
        <path d="M12 20.5s-7-4.4-9.2-8.4C1.2 9.1 2.8 5.2 6.5 4.6c2.2-.3 4.2.8 5.5 2.6 1.3-1.8 3.3-2.9 5.5-2.6 3.7.6 5.3 4.5 3.7 7.5-2.2 4-9.2 8.4-9.2 8.4z"/>
      </svg>`,
    leaf: () => `
      <svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor">
        <path d="M19.5 4.5c-6.8.2-11.9 3.6-13.7 9.1-.4 1.3-.3 2.7.2 3.8L3.5 20l1.4 1.4 2.5-2.5c1.1.5 2.5.6 3.9.2 5.5-1.8 8.9-6.9 8.2-14.6z"/>
      </svg>`,
    sparkle: (size = 16) => `
      <svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="currentColor">
        <path d="M12 2l2.1 6.7L21 11l-6.9 2.3L12 20l-2.1-6.7L3 11l6.9-2.3L12 2z"/>
      </svg>`,
    shoe: () => `
      <svg width="18" height="18" viewBox="0 0 24 24" fill="#F59E0B">
        <path d="M4 15.5c0-1.1.9-2 2-2h2.2l1.8-4.2c.4-.9 1.6-1.1 2.3-.4 1.2 1.2 2.7 2.1 4.6 2.5 1.8.4 3.1 1.6 3.1 3.3V17c0 1.1-.9 2-2 2H6a2 2 0 0 1-2-2v-1.5z"/>
      </svg>`,
    dumbbell: () => `
      <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round">
        <path d="M6 7v10M18 7v10M3 9v6M21 9v6M6 12h12"/>
      </svg>`,
    play: (size = 20) => `
      <svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="currentColor">
        <path d="M7.5 5.2c0-.9 1-1.4 1.7-.9l10 6.8c.7.5.7 1.4 0 1.9l-10 6.8c-.7.5-1.7 0-1.7-.9V5.2z"/>
      </svg>`,
    pause: (size = 24) => `
      <svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="currentColor">
        <rect x="6.5" y="5" width="4" height="14" rx="1.6"/>
        <rect x="13.5" y="5" width="4" height="14" rx="1.6"/>
      </svg>`,
    stopSquare: () => `
      <svg width="20" height="20" viewBox="0 0 24 24" fill="currentColor">
        <rect x="6" y="6" width="12" height="12" rx="2.5"/>
      </svg>`,
    music: () => `
      <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">
        <path d="M9 18V6l11-2v12"/>
        <circle cx="6.5" cy="18" r="2.5" fill="currentColor"/>
        <circle cx="17.5" cy="16" r="2.5" fill="currentColor"/>
      </svg>`,
    alarm: () => `
      <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
        <circle cx="12" cy="13" r="7.5"/>
        <path d="M12 9.2v4l2.5 1.5M5.5 3.5L3 6M18.5 3.5L21 6"/>
      </svg>`,
    watch: () => `
      <svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round">
        <rect x="6.5" y="5.5" width="11" height="13" rx="3"/>
        <path d="M9 2.5h6M9 21.5h6M12 9.5v3l2 1"/>
      </svg>`,
    lock: (size = 18) => `
      <svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="currentColor">
        <path d="M17 9.5h-1V7a4 4 0 0 0-8 0v2.5H7A2 2 0 0 0 5 11.5v7A2 2 0 0 0 7 20.5h10a2 2 0 0 0 2-2v-7a2 2 0 0 0-2-2zm-7-2.5a2 2 0 0 1 4 0v2.5h-4V7zm2 9.2a1.6 1.6 0 1 1 0-3.2 1.6 1.6 0 0 1 0 3.2z"/>
      </svg>`,
    raindrop: () => `
      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">
        <path d="M12 3.2S6 10.3 6 14.5a6 6 0 0 0 12 0C18 10.3 12 3.2 12 3.2z"/>
      </svg>`,
    catHead: () => `
      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round">
        <path d="M5 9V4.5l3.8 2.6a7.5 7.5 0 0 1 6.4 0L19 4.5V9a6.8 6.8 0 0 1 1 3.5c0 4.1-3.6 7-8 7s-8-2.9-8-7A6.8 6.8 0 0 1 5 9z"/>
      </svg>`,
    flame: () => `
      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round">
        <path d="M12.4 3.2c.6 3-1.4 4.8-2.4 6.1-.8 1-1.3 2.2-1.1 3.5 0 0-1.4-.9-1.7-2.6-2 1.6-2.7 3.8-2.2 5.9A6.9 6.9 0 0 0 12 20.8a6.8 6.8 0 0 0 6.8-6.8c0-4.3-3.1-7.4-6.4-10.8z"/>
      </svg>`,
    eye: () => `
      <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round">
        <path d="M2.5 12s3.5-6 9.5-6 9.5 6 9.5 6-3.5 6-9.5 6-9.5-6-9.5-6z"/>
        <circle cx="12" cy="12" r="2.6" fill="currentColor"/>
      </svg>`,
    clock: () => `
      <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round">
        <circle cx="12" cy="12" r="8.5"/>
        <path d="M12 7.5V12l3 2"/>
      </svg>`,
    waveLine: () => `
      <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round">
        <path d="M4 15c2-4 4-4 6 0s4 4 6 0 3-4 4-2"/>
      </svg>`,
    share: () => `
      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round">
        <circle cx="18" cy="5.5" r="2.5"/>
        <circle cx="6" cy="12" r="2.5"/>
        <circle cx="18" cy="18.5" r="2.5"/>
        <path d="M8.3 10.9l7.4-4.3M8.3 13.1l7.4 4.3"/>
      </svg>`,
    shirt: () => `
      <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">
        <path d="M16 4l4 3-2 4-2-1v10H8V10l-2 1-2-4 4-3a4 4 0 0 0 8 0z"/>
      </svg>`,
    chartMini: () => `
      <svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor">
        <rect x="4" y="12" width="3.5" height="8" rx="1.5"/>
        <rect x="10.2" y="7" width="3.5" height="13" rx="1.5"/>
        <rect x="16.5" y="4" width="3.5" height="16" rx="1.5"/>
      </svg>`,
    starOutline: () => `
      <svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor">
        <path d="M12 3l2.6 5.4 6 .8-4.3 4.2 1 6-5.3-2.8-5.3 2.8 1-6L3.4 9.2l6-.8L12 3z"/>
      </svg>`
  };

  /* 09 煤球衣橱：6 件 3D 盲盒质感精细 SVG 道具插画 */
  MochiApp.getOutfitThumbSvg = function (outfitId) {
    switch (outfitId) {
      case 'moon_collar':
        return `
          <svg width="62" height="58" viewBox="0 0 64 60">
            <defs>
              <linearGradient id="cBand" x1="0" y1="0" x2="1" y2="1">
                <stop offset="0%" stop-color="#3F3F46"/>
                <stop offset="50%" stop-color="#18181B"/>
                <stop offset="100%" stop-color="#78350F"/>
              </linearGradient>
              <linearGradient id="cGold" x1="0" y1="0" x2="0" y2="1">
                <stop offset="0%" stop-color="#FEF08A"/>
                <stop offset="100%" stop-color="#F59E0B"/>
              </linearGradient>
            </defs>
            <ellipse cx="32" cy="18" rx="22" ry="9" fill="none" stroke="url(#cBand)" stroke-width="6.5"/>
            <ellipse cx="32" cy="18" rx="22" ry="9" fill="none" stroke="#F59E0B" stroke-width="1" opacity="0.6"/>
            <circle cx="32" cy="27" r="2.6" fill="#FBBF24"/>
            <path d="M35.5 31a8.5 8.5 0 1 0 5.5 11.2 7 7 0 0 1-5.5-11.2z" fill="url(#cGold)" filter="drop-shadow(0 3px 6px rgba(245,158,11,0.45))"/>
          </svg>`;
      case 'amber_headband':
        return `
          <svg width="62" height="58" viewBox="0 0 64 60">
            <defs>
              <linearGradient id="hb" x1="0" y1="0" x2="1" y2="1">
                <stop offset="0%" stop-color="#FB923C"/>
                <stop offset="60%" stop-color="#EA580C"/>
                <stop offset="100%" stop-color="#C2410C"/>
              </linearGradient>
            </defs>
            <path d="M10 28c4-9 38-14 44-3 3 6-2 15-16 17-15 2-31-5-28-14z" fill="url(#hb)"/>
            <path d="M14 27c6-6 31-10 36-2" fill="none" stroke="#FED7AA" stroke-width="2" opacity="0.55" stroke-linecap="round"/>
            <circle cx="33" cy="31" r="2.2" fill="#FFFFFF"/>
            <circle cx="29.5" cy="28" r="1.1" fill="#FFFFFF"/>
            <circle cx="33" cy="27" r="1.1" fill="#FFFFFF"/>
            <circle cx="36.5" cy="28" r="1.1" fill="#FFFFFF"/>
          </svg>`;
      case 'moon_pillow':
        return `
          <svg width="62" height="58" viewBox="0 0 64 60">
            <defs>
              <radialGradient id="mp" cx="35%" cy="35%" r="70%">
                <stop offset="0%" stop-color="#FFFBEB"/>
                <stop offset="70%" stop-color="#FDE68A"/>
                <stop offset="100%" stop-color="#EAB308"/>
              </radialGradient>
            </defs>
            <path d="M38 9c-11 2-19 13-17 25 2 11 12 18 23 16 4-.7 7-2.6 9-5.2-7.5 1-14.5-4.3-16-12.1-1.5-8 3-15.6 10.2-18.3-2.9-3.6-6-6-9.2-5.4z" fill="url(#mp)" stroke="#F59E0B" stroke-width="0.8" stroke-opacity="0.3"/>
            <path d="M27 32c1 1.3 2.5 1.3 3.5 0M33 34c1 1.3 2.5 1.3 3.5 0" fill="none" stroke="#78350F" stroke-width="1.5" stroke-linecap="round"/>
          </svg>`;
      case 'star_trophy':
        return `
          <svg width="62" height="58" viewBox="0 0 64 60">
            <defs>
              <linearGradient id="trGold" x1="0" y1="0" x2="1" y2="1">
                <stop offset="0%" stop-color="#FEF08A"/>
                <stop offset="55%" stop-color="#F59E0B"/>
                <stop offset="100%" stop-color="#B45309"/>
              </linearGradient>
            </defs>
            <path d="M32 6l5.6 11.4 12.6 1.8-9.1 8.8 2.2 12.4L32 34.6 20.7 40.4l2.2-12.4-9.1-8.8 12.6-1.8z" fill="url(#trGold)"/>
            <path d="M32 11.5l3.4 6.8 7.5 1.1-5.4 5.3 1.3 7.5-6.8-3.6-6.8 3.6 1.3-7.5-5.4-5.3 7.5-1.1z" fill="#D1FAE5"/>
            <rect x="28" y="38" width="8" height="7" rx="1.5" fill="#D97706"/>
            <path d="M18 46h28l2 8H16z" fill="#14532D"/>
            <circle cx="32" cy="50" r="2.2" fill="#FBBF24"/>
          </svg>`;
      case 'cloud_cap':
        return `
          <svg width="62" height="58" viewBox="0 0 64 60">
            <defs>
              <linearGradient id="capG" x1="0" y1="0" x2="0" y2="1">
                <stop offset="0%" stop-color="#F1F5F9"/>
                <stop offset="100%" stop-color="#CBD5E1"/>
              </linearGradient>
            </defs>
            <path d="M16 34c2-13 13-22 26-19 7 1.5 11 8 11 14-5-3-10-1-12 5H16z" fill="url(#capG)"/>
            <circle cx="52" cy="34" r="5" fill="#E2E8F0"/>
            <ellipse cx="29" cy="36" rx="17" ry="6.5" fill="#F8FAFC" stroke="#CBD5E1" stroke-width="1"/>
            <circle cx="20" cy="36" r="5" fill="#F8FAFC"/>
            <circle cx="29" cy="35" r="5.5" fill="#FFFFFF"/>
            <circle cx="38" cy="36" r="5" fill="#F8FAFC"/>
          </svg>`;
      case 'aurora_phones':
        return `
          <svg width="62" height="58" viewBox="0 0 64 60">
            <defs>
              <linearGradient id="hpG" x1="0" y1="0" x2="1" y2="1">
                <stop offset="0%" stop-color="#F8FAFC"/>
                <stop offset="100%" stop-color="#CBD5E1"/>
              </linearGradient>
            </defs>
            <path d="M15 31c0-10 7.6-17 17-17s17 7 17 17" fill="none" stroke="#CBD5E1" stroke-width="5.5" stroke-linecap="round"/>
            <path d="M18 17l-2-8 7 5M46 17l2-8-7 5" fill="#E2E8F0" stroke="#CBD5E1" stroke-width="1.5" stroke-linejoin="round"/>
            <rect x="10" y="27" width="10" height="17" rx="5" fill="url(#hpG)" stroke="#94A3B8" stroke-width="1"/>
            <rect x="44" y="27" width="10" height="17" rx="5" fill="url(#hpG)" stroke="#94A3B8" stroke-width="1"/>
          </svg>`;
      default:
        return '';
    }
  };
})(window);
