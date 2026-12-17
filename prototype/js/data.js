/* 共享的页面、训练及可穿戴素材。不在原型数据中预置用户历史。 */
(function (A) {
  // 开发时直接访问项目资源，单文件交付版从内嵌清单读取。
  A.asset = key => A.embedded?.[key] ?? '../assets/' + key;

  A.PAGES_META = [
    { id: 'login', code: '01', name: '01 欢迎登录', route: '/pages/login/index', theme: 'light', isTab: false },
    { id: 'home', code: '02', name: '02 今日', route: '/pages/home/index', theme: 'light', isTab: true },
    { id: 'sport', code: '03', name: '03 运动', route: '/pages/sport/index', theme: 'light', isTab: true },
    { id: 'sleep', code: '04', name: '04 助眠总览', route: '/pages/sleep/index', theme: 'dark', isTab: true },
    { id: 'profile', code: '05', name: '05 我的', route: '/pages/profile/index', theme: 'light', isTab: true },
    { id: 'sport-timer', code: '06', name: '06 运动计时页', route: '/pages/sport-timer/index', theme: 'light', isTab: false },
    { id: 'sleep-player', code: '07', name: '07 助眠播放器', route: '/pages/sleep-player/index', theme: 'dark', isTab: false },
    { id: 'sleep-report', code: '08', name: '08 昨晚记录', route: '/pages/sleep-report/index', theme: 'dark', isTab: false },
    { id: 'wardrobe', code: '09', name: '09 煤球装扮衣橱', route: '/pages/wardrobe/index', theme: 'light', isTab: false }
  ];

  A.QUICK_WORKOUTS = [
    { id: 'walk', name: '轻松走', minutes: 10, iconImg: A.asset('ip/ip_sport_warmup.webp'),
      timerImg: A.asset('ip/ip_sport_warmup.webp'), desc: '选一段平坦的路，按舒服的步子走' },
    { id: 'stretch', name: '睡前拉伸', minutes: 10, iconImg: A.asset('ui/workout_stretch.webp'),
      timerImg: A.asset('ui/workout_stretch.webp'), desc: '放松肩颈，缓慢伸展' },
    { id: 'run', name: '户外慢跑', minutes: 20, iconImg: A.asset('ui/workout_run.webp'),
      timerImg: A.asset('ui/workout_run.webp'), desc: '选安全开阔的路线，保持舒适的配速' },
    { id: 'rope', name: '跳绳', minutes: 15, iconImg: A.asset('ui/workout_rope.webp'),
      timerImg: A.asset('ip/ip_sport_rope.webp'), desc: '在平整空地上轻轻落地' },
    { id: 'strength', name: '力量训练', minutes: 20, iconImg: A.asset('ip/ip_sport_strength.webp'),
      timerImg: A.asset('ip/ip_sport_strength.webp'), desc: '选合适的重量，慢慢发力' },
    { id: 'kettlebell', name: '壶铃训练', minutes: 10, iconImg: A.asset('ip/ip_sport_kettlebell.webp'),
      timerImg: A.asset('ip/ip_sport_kettlebell.webp'), desc: '双手握稳壶铃，保持动作平稳' }
  ];

  A.OUTFITS_DATA = [
    {
      id: 'moon_collar',
      name: '发光弯月项圈',
      category: 'collar',
      stageType: 'ip',
      thumbImg: A.asset('ui/outfit_moon_collar.webp'),
      stageImg: A.asset('ip/ip_master.webp'),
      avatarImg: A.asset('ip/ip_mood_greet.webp'),
      desc: '煤球专属暖琥珀夜光项圈，夜间助眠时发出温柔微光。'
    },
    {
      id: 'amber_headband',
      name: '活力橙运动发带',
      category: 'head',
      stageType: 'ip',
      thumbImg: A.asset('ui/outfit_amber_headband.webp'),
      stageImg: A.asset('ip/ip_sport_warmup.webp'),
      avatarImg: A.asset('ip/ip_sport_warmup.webp'),
      desc: '柔雾植绒吸汗运动发带，戴上它立刻进入燃脂状态！'
    },
    {
      id: 'moon_pillow',
      name: '发光弯月抱枕',
      category: 'prop',
      stageType: 'scene',
      thumbImg: A.asset('ui/outfit_moon_pillow.webp'),
      stageImg: A.asset('scenes/scene_sleep_pillow.webp'),
      avatarImg: A.asset('scenes/scene_sleep_pillow.webp'),
      desc: '软绵绵的暖光弯月抱枕，抱着它一秒坠入午夜星空梦境。'
    },
    {
      id: 'cloud_cap',
      name: '云朵睡帽',
      category: 'head',
      stageType: 'ip',
      lockedThumbImg: A.asset('ui/outfit_cloud_cap.webp'),
      lockedStageImg: A.asset('ip/ip_cloud_cap.webp'),
      thumbImg: A.asset('ui/outfit_cloud_cap_unlocked.webp'),
      stageImg: A.asset('ip/ip_cloud_cap_unlocked.webp'),
      avatarImg: A.asset('ip/ip_cloud_cap_unlocked.webp'),
      desc: '绒绒的云朵帽檐，给煤球一个晚安。'
    },
    {
      id: 'aurora_phones',
      name: '猫耳耳机',
      category: 'head',
      stageType: 'ip',
      lockedThumbImg: A.asset('ui/outfit_aurora_phones.webp'),
      lockedStageImg: A.asset('ip/ip_aurora_phones.webp'),
      thumbImg: A.asset('ui/outfit_aurora_phones_unlocked.webp'),
      stageImg: A.asset('ip/ip_aurora_phones_unlocked.webp'),
      avatarImg: A.asset('ip/ip_aurora_phones_unlocked.webp'),
      desc: '戴上猫耳耳机，和煤球一起听雨。'
    },
    {
      id: 'star_trophy',
      requiresTrophy: true,
      name: '冠军星光奖杯',
      category: 'prop',
      stageType: 'ip',
      thumbImg: A.asset('ui/outfit_star_trophy.webp'),
      stageImg: A.asset('ip/ip_sport_win.webp'),
      avatarImg: A.asset('ip/ip_sport_win.webp'),
      desc: '首次保存有效运动或助眠记录，解锁星光奖杯。'
    }
  ];

  A.getOutfitById = id => A.OUTFITS_DATA.find(item => item.id === id) || A.OUTFITS_DATA[0];
  A.ownsOutfit = (item, records) => !!item && (!item.requiresTrophy || records.trophy);
  A.outfitCount = records => A.OUTFITS_DATA.filter(item => A.ownsOutfit(item, records)).length;
})(window.MochiApp = window.MochiApp || {});
