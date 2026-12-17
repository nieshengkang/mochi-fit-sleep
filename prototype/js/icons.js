window.MochiApp.Icons = {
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
};
window.MochiApp.getOutfitThumbHtml = (item, locked = false) => {
  const useLockedArt = locked && item.lockedThumbImg;
  return `<img class="outfit-thumb-img${useLockedArt ? ' locked-art' : ''}" src="${useLockedArt || item.thumbImg}" alt="${item.name}">`;
};
window.MochiApp.portraits={ip_mood_happy:window.MochiApp.asset("ip/ip_mood_happy.webp"),ip_master:window.MochiApp.asset("ip/ip_master.webp"),ip_sleep_drowsy:window.MochiApp.asset("ip/ip_sleep_drowsy.webp")};
/* 煤球 · 线描图标。32 单位网格，独立墨线、纸面和局部填色，适配深浅背景。 */
(function(A){
  'use strict';
  const I = A.Icons;
  const ink = 'var(--mq-ink,#322d31)';
  const paper = 'var(--mq-paper,#fffdf8)';
  const amber = 'var(--mq-honey,#ffbd53)';
  const lilac = 'var(--mq-iris,#c8b7fa)';
  const mint = 'var(--mq-mint,#87d9be)';
  const tint = 'var(--mq-sky,#a9d1f6)';
  const p = (d,fill='none',stroke=ink,w) =>
    `<path d="${d}" fill="${fill}" stroke="${stroke}"${w ? ` stroke-width="${w}"` : ''}/>`;
  const flat = (d,fill) => p(d,fill,'none');
  const dot = (x,y,r,fill=ink) =>
    `<circle cx="${x}" cy="${y}" r="${r}" fill="${fill}" stroke="none"/>`;
  const star = (x,y,r,fill=amber) =>
    `<g transform="translate(${x} ${y}) scale(${r})">${flat('M0 -1C.13 -.32 .27 -.19 1 0 .26 .17 .13 .29 0 1-.14 .31-.28 .17-1 0-.31-.17-.13-.3 0-1',fill)}</g>`;
  const art = {};
  // 同一枚日月图案用于自动昼夜选项和设置入口。
  art.dayNight = () =>
    p('M16 2v3m0 22v3M2 16h3m22 0h3M6 6l2.2 2.2M23.8 23.8 26 26M6 26l2.2-2.2M23.8 8.2 26 6')+
    p('M25 16a9 9 0 1 1-18 0 9 9 0 0 1 18 0Z',amber)+
    p('M16.6 7a9 9 0 0 1 0 18c-5.2-3.2-5.2-14.8 0-18Z',lilac,ink,1.7)+
    star(18.9,15.7,3.9,paper);

  // 运动鞋。斜向的后跟、双孔鞋带和琥珀色橡胶鞋底。
  art.step = () =>
    p('M5.3 10.1q.4-1.8 2.2-.8c2.8 2.1 5.7 2.1 7.3-1l.8-1.6q.7-1.6 2.1.1l4.3 5.1c1.6 1.7 3.4 2.2 5.6 2.9q2.7.9 2.7 4.4l-2.7 2-23.3 3.7Z',paper)+
    flat('M6.1 10.9c2 1.6 3.2 2 4.5 2.2l3.6 5.1 3.6 2.1L5.2 23Z',amber)+
    p('m19.2 9.2-3 2.5m6.1.9-2.9 2.5M1.6 15.2l6.7-.9M2 19l4.3-.6')+
    p('M4 23q3.1-.2 8.1-1.7c5.9-1.6 11.2-1.6 18-3 .6 3.1-.5 5.3-4.5 5.9L6.1 27.3Q3 28 3.1 25q0-1.5.9-2Z',amber);
  // 晨记。装订页与水平线上的朝阳，日出在 24px 仍能读出。
  art.morning = () =>
    p('M4.2 10.4q.1-4.1 4.2-4.1h15.2q4.1.1 4.1 4v13q0 4.3-4.1 4.3H8.4q-4.2 0-4.2-4.2Z',paper)+
    flat('M5.3 11.9V10q.1-2.6 3.2-2.6h15.1q3 0 3 3v1.5Z',mint)+
    p('M10 3.6v5.3m12-5.3v5.3M4.6 12.3h22.7')+
    p('M11 22.5a5 5 0 0 1 10 0',amber)+
    p('M8.4 22.8h15.2M16 15.1v.35m-6.4 2.1.4.4m12.4-.4-.4.4','none',ink,1.65);
  // 一件带有煤球金色弯月标记的短袖。
  art.tee = () =>
    p('M11.2 5.1q4.7 1.1 9.6 0l4.7 2.1q1.2.5 1.9 1.8l2.5 5.1q.5 1.1-.6 1.6l-5.4 2.1.2 8.1q0 1.5-1.6 1.6H9.6q-1.6 0-1.6-1.6l.2-8.1-5.4-2.1q-1.1-.5-.6-1.6L4.8 9q.7-1.3 1.9-1.8z',lilac)+
    p('M11 5.2c.4 6.6 9.7 6.6 10 0-3.1.8-6.8.8-10 0Z',paper)+
    p('M8.2 17.8v-3.1m15.7 3.1v-3.1')+
    p('M17 14.1a4.1 4.1 0 1 0 3.4 5.6c-3.1.3-4.9-3-3.4-5.6Z',amber,ink,1.35);
  art.hanger = () =>
    p('M12.6 8.3a3.45 3.45 0 1 1 5.6 2.6c-1.1 1-2.2 1.1-2.2 3.9m0 0L3.7 22.1q-2.8 2 .7 2.5h23q3.5-.2.9-2.5z')+
    star(24.8,8,4.5,'var(--mq-hanger,#df850d)');
  // 设置行均为 24px 光学尺寸。左边为纸张装订孔，右上角露出书签。
  art.book = () =>
    p('M6.5 7.6a3.6 3.6 0 0 1 3.6-3.7h14q2.2 0 2.2 2.3v19.3q0 2.4-2.2 2.4H10q-3.5 0-3.5-3.8Z',paper)+
    flat('M7.6 7.4Q7.8 5 10.3 5h3v21.8h-3q-2.7 0-2.7-2.7z',amber)+
    p('M18 4v9.5l2.7-1.9 2.7 1.9V4Z',amber)+
    p('M3.2 10h6m-6 6h6m-6 6h6m6.6-3.9h6.1m-6.1 4h3.7');
  art.saved = () =>
    p('M6.5 8.3q0-4.2 4.3-4.2h10.4q4.3 0 4.3 4.2v18.4q0 2.1-1.9.9L16 22.7l-7.6 4.9q-1.9 1.2-1.9-.9Z',mint)+
    p('m11.2 13.6 3.2 3.5 6.5-6.5','none',ink,2.45);
  art.shield = () =>
    p('M16 2.9q-5 3.2-11.5 4.5c-.4 11.7 3.3 17.5 11.5 21.5 8.2-4 11.9-9.8 11.5-21.5Q21 6.1 16 2.9Z',paper)+
    flat('M16 4.2v23.4c7.5-3.8 10.5-9.2 10.5-19.3Q20 6.9 16 4.2Z',lilac)+
    p('M13.4 14.6v-1.9a2.6 2.6 0 0 1 5.2 0v1.9')+
    p('M12.5 14.7h7a1.3 1.3 0 0 1 1.3 1.3v4a1.3 1.3 0 0 1-1.3 1.3h-7a1.3 1.3 0 0 1-1.3-1.3v-4a1.3 1.3 0 0 1 1.3-1.3Z',lilac,'var(--mq-ink,#322d31)',1.75);
  art.terms = () =>
    p('M22.6 10V6.8q0-3.1-3.1-3.1H8.1q-3.1 0-3.1 3.1v18.3q0 3.1 3.1 3.1H20q2.6 0 2.6-2.9',paper)+
    p('M9.6 9.7H18m-8.4 5h5.5M9.6 23h2')+
    p('m15.1 23.3 1.1-5 9.1-9.5q1.2-1.2 2.5 0l1.1 1.1q1.2 1.2-.1 2.5l-9 9.3Z',amber)+
    p('m23.7 10.6 3.2 3.1','none',ink,1.7);
  art.privacy = () =>
    p('M9 13V9.8a7 7 0 0 1 14 0V13')+p('M5 15.7q0-3.4 3.4-3.4h15.2q3.4 0 3.4 3.4v8.6q0 3.4-3.4 3.4H8.4Q5 27.7 5 24.3Z',tint)+dot(16,19,2)+p('M16 19v3.3');
  art.leave = () =>
    p('M17 4H8q-3.3 0-3.3 3.5v17Q4.7 28 8 28h9V4Z',paper)+
    p('M4.7 6.5 13 9v19.4L4.7 26Z',tint)+p('M17 16h12m-5.4-5.3L29 16l-5.4 5.3');
  art.remove = () =>
    p('m6.8 8.5 1.6 16.7Q8.7 28 12 28h8q3.3 0 3.6-2.8l1.6-16.7Z','var(--mq-alert,#ffcdc0)')+
    p('M3.7 8.5h24.6M11.4 8.5V6q0-2.5 2.5-2.5h4.2q2.5 0 2.5 2.5v2.5M13 14l.4 8m5.6-8-.4 8');


  art.home = () =>
    p('M5.4 13.2v12c0 1.5.9 2.4 2.6 2.4h16c1.7 0 2.6-.9 2.6-2.4v-12L16 5.5Z',paper)+
    p('M12 27.6v-6a4 4 0 0 1 8 0v6Z',amber)+
    p('M2.4 12.9 13.7 4q2.3-1.8 4.6 0l11.3 8.9-2.5 3.2L16 7.5 4.9 16.1Z',amber);
  art.moon = () =>
    p('M24.9 21.5C15 23.7 8.1 14.3 13.2 4 6 5 1.8 12.9 4 19.5c3.4 10.1 16.4 11.3 20.9 2Z',amber)+
    p('M22.5 3.4c.7 4.7 1.8 6 6.2 6.8-4.4.8-5.5 2.1-6.2 6.8-.7-4.7-1.8-6-6.2-6.8 4.4-.8 5.5-2.1 6.2-6.8Z',lilac,ink,1.7);
  art.sun = () =>
    p('M23.8 16a7.8 7.8 0 1 1-15.6 0 7.8 7.8 0 0 1 15.6 0Z',amber)+
    p('M16 2v2.5M16 27.5V30M2 16h2.5M27.5 16H30M6 6l1.9 1.9M24.1 24.1l1.9 1.9M26 6l-1.9 1.9M7.9 24.1 6 26');
  art.timer = () =>
    p('M27.5 17.5a11.5 11.5 0 1 1-23 0 11.5 11.5 0 0 1 23 0Z',paper)+
    p('M16 10.6v7.2l5.3 3.1')+dot(16,17.6,2,amber);
  art.note = () => p('M10 23V8l16-4v15M10 13l16-4','none',ink,2.6)+
    p('M10 22c-1-4-9-1-8 3s9 2 8-3ZM26 18c-1-4-9-1-8 3s9 2 8-3Z',lilac);
  art.alarm = () => art.timer()+p('M3 7.3 7.8 3M24.2 3 29 7.3M8 26l-1.7 2.6M24 26l1.7 2.6');
  art.sprout = () =>
    p('M16 27Q13.8 7 28.4 4C29 16 24 21 16 21M15 23Q3 23 3 10q10 1 12 13Z',mint);
  art.stars = () => star(13.3,17.4,13,amber)+star(24.7,7.6,6,ink)+dot(25.5,24,1.85,ink);

  function draw(name, size=24) {
    const width = size>=32 ? 1.85 : size>=23 ? 2.05 : 2.25;
    return `<svg class="mq-icon mq-${name}" viewBox="0 0 32 32" width="${size}" height="${size}" aria-hidden="true" focusable="false" fill="none" stroke-width="${width}" stroke-linecap="round" stroke-linejoin="round">${art[name]()}</svg>`;
  }
  // 直接引用 IP 原图，用裁切窗口保留耳尖、毛边和不同的眼神。
  const faces = {
    good:['ip_mood_happy','M0 0H512V276L402 312Q377 357 348 365Q310 369 291 318Q255 326 215 316Q200 370 160 362Q124 352 115 310L0 264Z'],
    fine:['ip_master','M0 0H512V326L367 351Q319 353 276 346H238Q182 358 132 348L0 308Z'],
    poor:['ip_sleep_drowsy','M0 0H512V304L369 333Q295 345 250 347Q184 350 148 355L0 299Z']
  };
  // 仅在小尺寸沿原画眼线补琥珀色，缩放后仍可分辨笑眼、睁眼与垂眼。
  const eyeMarks = {
    good: 'M164 245Q191 231 216 253M288 255Q318 231 347 251',
    fine: 'M166 265Q191 299 222 278M298 280Q335 301 352 261',
    poor: 'M175 292q24 17 54 2M297 285q34 12 58-19'
  };
  let id = 0;
  function portrait(mood) {
    const [asset,outline]=faces[mood] || faces.fine;
    const key='mqHead'+ ++id;
    const detail = mood==='good'
      ? `<g class="mq-expression">${star(64,94,54,'#ffbb37')}${star(438,44,33,'#ffcc56')}</g>`
      : mood==='poor' ? '<path class="mq-expression" d="M47 68h60L45 130h63" stroke="var(--mq-zzz,#7163a2)" fill="none" stroke-width="17" stroke-linejoin="round" stroke-linecap="round"/>' : '';
    return `<svg class="mq-face mq-face-${mood}" viewBox="15 0 476 386" width="48" height="39" aria-hidden="true" focusable="false"><defs><clipPath id="${key}"><path d="${outline}"/></clipPath></defs><image width="512" height="512" href="${A.portraits[asset]}" clip-path="url(#${key})"/><path class="mq-eyeline" d="${eyeMarks[mood]}" stroke="#ffb34b" stroke-width="12" stroke-linecap="round" fill="none"/>${detail}</svg>`;
  }
  Object.assign(I, {
    draw, portrait, musicNote:()=>draw('note',24),
    home:()=>draw('home',26),runner:()=>draw('step',24),shirt:()=>draw('tee',24),
    moon:()=>draw('moon',22), sun:()=>draw('sun',22), user:()=>portrait('fine'),
    leaf:()=>draw('sprout'), lock:(s=18)=>draw('privacy',s), sparkle:(s=20)=>draw('stars',s),
    clock:()=>draw('timer',22), alarm:()=>draw('alarm',22)
  });
})(window.MochiApp);
