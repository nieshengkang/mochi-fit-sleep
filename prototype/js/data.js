/* ==========================================================================
   业务静态数据源（页面索引、课程、7日趋势、徽章、衣橱道具、鼓励气泡与协议正文）
   ========================================================================== */
(function (global) {
  const MochiApp = (global.MochiApp = global.MochiApp || {});

  MochiApp.PAGES_META = [
    { id: 'login', code: '01', name: '01 欢迎登录', route: '/pages/login/index', theme: 'light', isTab: false },
    { id: 'home', code: '02', name: '02 今日状态舱', route: '/pages/home/index', theme: 'light', isTab: true },
    { id: 'sport', code: '03', name: '03 运动打卡中心', route: '/pages/sport/index', theme: 'light', isTab: true },
    { id: 'sleep', code: '04', name: '04 助眠总览', route: '/pages/sleep/index', theme: 'dark', isTab: true },
    { id: 'profile', code: '05', name: '05 我的与徽章馆', route: '/pages/profile/index', theme: 'light', isTab: true },
    { id: 'sport-timer', code: '06', name: '06 运动计时页', route: '/pages/sport-timer/index', theme: 'light', isTab: false },
    { id: 'sleep-player', code: '07', name: '07 助眠混音器', route: '/pages/sleep-player/index', theme: 'dark', isTab: false },
    { id: 'sleep-report', code: '08', name: '08 睡眠深度报告', route: '/pages/sleep-report/index', theme: 'dark', isTab: false },
    { id: 'wardrobe', code: '09', name: '09 煤球装扮衣橱', route: '/pages/wardrobe/index', theme: 'light', isTab: false }
  ];

  MochiApp.MOOD_QUOTES = [
    { img: '../assets/ip/ip_mood_greet.webp', text: '今天也要加油呀！' },
    { img: '../assets/ip/ip_mood_happy.webp', text: '干得漂亮，活力满满！' },
    { img: '../assets/ip/ip_mood_victory.webp', text: '坚持第 21 天，超厉害！' }
  ];

  MochiApp.QUICK_WORKOUTS = [
    {
      id: 'run',
      name: '户外慢跑',
      minutes: 20,
      kcalPerMin: 11,
      unitLabel: '累计步频',
      unitUnit: '步',
      ratePerSec: 2.6,
      iconBg: '#FEF3C7',
      iconColor: '#F59E0B',
      iconType: 'runner',
      desc: '温和有氧配速，唤醒心肺活力'
    },
    {
      id: 'rope',
      name: '燃脂跳绳',
      minutes: 15,
      kcalPerMin: 12.4,
      unitLabel: '累计跳绳',
      unitUnit: '次',
      ratePerSec: 1.95,
      iconBg: '#FFF7ED',
      iconColor: '#F59E0B',
      iconImg: '../assets/ip/ip_sport_rope.webp',
      desc: '高效间歇燃脂，15 分钟快速流汗'
    },
    {
      id: 'hiit',
      name: '居家 HIIT',
      minutes: 12,
      kcalPerMin: 13.5,
      unitLabel: '动作次数',
      unitUnit: '组',
      ratePerSec: 0.45,
      iconBg: '#D1FAE5',
      iconColor: '#10B981',
      iconType: 'dumbbell',
      desc: '零器械全身燃脂，激活核心肌群'
    },
    {
      id: 'stretch',
      name: '睡前拉伸',
      minutes: 10,
      kcalPerMin: 4.5,
      unitLabel: '舒缓呼吸',
      unitUnit: '次',
      ratePerSec: 0.25,
      iconBg: '#EDE9FE',
      iconColor: '#8B5CF6',
      iconType: 'moon',
      desc: '放松肩颈与腿部，帮身体切换入眠状态'
    }
  ];

  MochiApp.EXTRA_COURSES = [
    {
      id: 'walk',
      name: '饭后轻快走',
      minutes: 25,
      kcalPerMin: 6.2,
      unitLabel: '累计步数',
      unitUnit: '步',
      ratePerSec: 1.9,
      iconBg: '#ECFDF5',
      iconColor: '#10B981',
      iconType: 'runner',
      desc: '消食助消化，轻松完成今日步数目标'
    },
    {
      id: 'core',
      name: '晨间核心唤醒',
      minutes: 8,
      kcalPerMin: 8.0,
      unitLabel: '保持时长',
      unitUnit: '秒',
      ratePerSec: 1.0,
      iconBg: '#FEF3C7',
      iconColor: '#F59E0B',
      iconType: 'dumbbell',
      desc: '8 分钟快速开机，改善久坐驼背疲劳'
    }
  ];

  MochiApp.WEEKLY_SPORT_DATA = [
    { day: '一', kcal: 560, color: 'amber', done: true },
    { day: '二', kcal: 780, color: 'mint', done: true },
    { day: '三', kcal: 430, color: 'amber', done: true },
    { day: '四', kcal: 920, color: 'mint', done: true },
    { day: '五', kcal: 610, color: 'amber', done: false, isToday: true },
    { day: '六', kcal: 590, color: 'mint', done: false },
    { day: '日', kcal: 430, color: 'amber', done: false }
  ];

  MochiApp.SLEEP_WEEK_REPORTS = [
    {
      day: '一', dateLabel: '12月9日 周一睡眠', score: 78, quality: '良好',
      onsetMin: 22, onsetTag: '稍慢入睡',
      deepStr: '1小时48分', deepPct: '24%',
      lightStr: '4小时12分', lightPct: '56%',
      remStr: '1小时30分', remPct: '20%',
      tip: '周一睡前思虑稍多，建议在 22:30 打开「窗外细雨」白噪音放空 10 分钟。'
    },
    {
      day: '二', dateLabel: '12月10日 周二睡眠', score: 82, quality: '良好',
      onsetMin: 18, onsetTag: '平稳入睡',
      deepStr: '2小时02分', deepPct: '26%',
      lightStr: '4小时08分', lightPct: '53%',
      remStr: '1小时38分', remPct: '21%',
      tip: '整体节律稳定，若能在睡前减少咖啡因摄入，深睡还能再提升。'
    },
    {
      day: '三', dateLabel: '12月11日 周三睡眠', score: 76, quality: '一般',
      onsetMin: 28, onsetTag: '略微熬夜',
      deepStr: '1小时35分', deepPct: '22%',
      lightStr: '4小时20分', lightPct: '60%',
      remStr: '1小时18分', remPct: '18%',
      tip: '周中有些晚睡哦！煤球提醒你开启「23:00 智能就寝提醒」，别让小黑眼圈找上门。'
    },
    {
      day: '四', dateLabel: '12月12日 周四睡眠', score: 85, quality: '达标',
      onsetMin: 16, onsetTag: '较快入睡',
      deepStr: '2小时12分', deepPct: '28%',
      lightStr: '4小时05分', lightPct: '52%',
      remStr: '1小时33分', remPct: '20%',
      tip: '刚好站上 85 分黄金基准线！保持固定的起床时间能让生物钟更稳。'
    },
    {
      day: '五', dateLabel: '12月13日 周五睡眠', score: 88, quality: '优秀',
      onsetMin: 15, onsetTag: '较快入睡',
      deepStr: '2小时18分', deepPct: '29%',
      lightStr: '4小时02分', lightPct: '51%',
      remStr: '1小时36分', remPct: '20%',
      tip: '白天的燃脂跳绳明显提升了夜间深睡质量，继续保持动静平衡！'
    },
    {
      day: '六', dateLabel: '12月14日 周六睡眠', score: 90, quality: '极佳',
      onsetMin: 12, onsetTag: '快速入睡',
      deepStr: '2小时22分', deepPct: '29%',
      lightStr: '4小时12分', lightPct: '52%',
      remStr: '1小时34分', remPct: '19%',
      tip: '周末也没有报复性熬夜，身体恢复得超棒，煤球为你点赞！'
    },
    {
      day: '日', dateLabel: '12月15日 昨晚睡眠', score: 92, quality: '极佳',
      onsetMin: 14, onsetTag: '较快入睡',
      deepStr: '2小时25分', deepPct: '30%',
      lightStr: '4小时10分', lightPct: '51%',
      remStr: '1小时35分', remPct: '19%',
      tip: '昨晚深睡比例很理想！建议今晚继续在 23:00 前放下手机，配合 10 分钟睡前拉伸。'
    }
  ];

  MochiApp.BADGES_DATA = [
    {
      id: 'early_bird',
      name: '早起达人',
      unlocked: true,
      medalStyle: 'unlocked-gold',
      img: '../assets/ip/ip_mood_happy.webp',
      date: '2026-12-08 解锁',
      desc: '连续 7 天在 07:30 前完成起床晨间活力打卡，迎着晨光和煤球说早安。',
      reward: '+100 活力豆'
    },
    {
      id: 'rope_king',
      name: '跳绳王者',
      unlocked: true,
      medalStyle: 'unlocked-mint',
      img: '../assets/ip/ip_sport_rope.webp',
      date: '2026-12-12 解锁',
      desc: '累计跳绳突破 10,000 次，心肺耐力与爆发力双双跃升！',
      reward: '+150 活力豆'
    },
    {
      id: 'deep_sleep_champ',
      name: '深睡冠军',
      unlocked: true,
      medalStyle: 'unlocked-purple',
      img: '../assets/scenes/scene_sleep_deep.webp',
      date: '2026-12-15 解锁',
      desc: '单晚深度睡眠占比达到 30% 以上，睡眠评分 ≥ 90 分。',
      reward: '+150 活力豆'
    },
    {
      id: 'runner',
      name: '自律跑者',
      unlocked: false,
      medalStyle: 'locked',
      img: '../assets/ip/ip_sport_warmup.webp',
      date: '进度 3/5 次',
      desc: '完成 5 次「户外慢跑」20 分钟训练，解锁专属自律跑者金章。',
      reward: '待解锁 · +200 活力豆'
    },
    {
      id: 'burn_star',
      name: '燃脂新星',
      unlocked: false,
      medalStyle: 'locked',
      img: '../assets/ip/ip_sport_win.webp',
      date: '进度 420/600 千卡',
      desc: '单周累计燃脂消耗达到 600 千卡目标，点亮燃脂新星。',
      reward: '待解锁 · +120 活力豆'
    },
    {
      id: 'zen_cat',
      name: '冥想猫猫',
      unlocked: false,
      medalStyle: 'locked',
      img: '../assets/ip/ip_sleep_drowsy.webp',
      date: '进度 2/7 晚',
      desc: '连续 7 晚使用「4-7-8 呼吸引导」伴眠超过 15 分钟。',
      reward: '待解锁 · +180 活力豆'
    }
  ];

  MochiApp.WARDROBE_TABS = [
    { id: 'all', label: '全部' },
    { id: 'head', label: '运动头饰' },
    { id: 'collar', label: '助眠项圈' },
    { id: 'prop', label: '随身道具' }
  ];

  MochiApp.OUTFITS_DATA = [
    {
      id: 'moon_collar',
      name: '发光弯月项圈',
      category: 'collar',
      price: 0,
      defaultOwned: true,
      stageType: 'ip',
      stageImg: '../assets/ip/ip_master.webp',
      avatarImg: '../assets/ip/ip_mood_greet.webp',
      desc: '煤球专属暖琥珀夜光项圈，夜间助眠时发出温柔微光。'
    },
    {
      id: 'amber_headband',
      name: '活力橙运动发带',
      category: 'head',
      price: 0,
      defaultOwned: true,
      stageType: 'ip',
      stageImg: '../assets/ip/ip_sport_warmup.webp',
      avatarImg: '../assets/ip/ip_sport_warmup.webp',
      desc: '柔雾植绒吸汗运动发带，戴上它立刻进入燃脂状态！'
    },
    {
      id: 'moon_pillow',
      name: '发光弯月抱枕',
      category: 'prop',
      price: 0,
      defaultOwned: true,
      stageType: 'scene',
      stageImg: '../assets/scenes/scene_sleep_pillow.webp',
      avatarImg: '../assets/scenes/scene_sleep_pillow.webp',
      desc: '软绵绵的暖光弯月抱枕，抱着它一秒坠入午夜星空梦境。'
    },
    {
      id: 'star_trophy',
      name: '冠军星光奖杯',
      category: 'prop',
      price: 0,
      defaultOwned: true,
      stageType: 'ip',
      stageImg: '../assets/ip/ip_sport_win.webp',
      avatarImg: '../assets/ip/ip_sport_win.webp',
      desc: '本周坚持运动打卡的荣耀见证，星光在手信心加倍。'
    },
    {
      id: 'cloud_cap',
      name: '云朵助眠睡帽',
      category: 'head',
      price: 500,
      defaultOwned: false,
      stageType: 'ip',
      stageImg: '../assets/ip/ip_sleep_drowsy.webp',
      avatarImg: '../assets/ip/ip_sleep_drowsy.webp',
      desc: '软糯蓬松的云朵睡帽，戴上瞬间睡意袭来、眼皮打架。'
    },
    {
      id: 'aurora_phones',
      name: '极光运动耳机',
      category: 'prop',
      price: 800,
      defaultOwned: false,
      stageType: 'ip',
      stageImg: '../assets/ip/ip_sport_remind.webp',
      avatarImg: '../assets/ip/ip_sport_remind.webp',
      desc: '配对智能手表的自律装备，跟着节拍一起挥洒汗水。'
    }
  ];

  MochiApp.WATCH_DEVICES = [
    { id: 'apple', name: 'Apple Watch Series 10', status: '已连接 · 电量 86%', brand: '实时心率与睡眠分期已开启' },
    { id: 'huawei', name: 'HUAWEI Watch GT 5', status: '可连接', brand: '支持高原血氧与科学睡眠监测' },
    { id: 'xiaomi', name: '小米手环 9 Pro', status: '可连接', brand: '轻盈无感佩戴 · 21 天超长续航' }
  ];

  MochiApp.LEGAL_DOCS = {
    agreement: {
      title: '用户服务协议',
      paragraphs: [
        '欢迎使用「煤球运动睡眠助手」微信小程序（以下简称“本小程序”）。本小程序由煤球健康实验室提供，致力于通过轻量运动陪伴与科学睡眠引导，帮你建立可持续的健康作息。',
        '1. 服务内容：本小程序提供步数同步、居家/户外训练计时、白噪音助眠混音、睡眠阶段可视化报告及煤球装扮互动等服务。',
        '2. 虚拟道具说明：「活力豆」与装扮道具仅限本小程序内互动解锁使用，不具备现实货币价值，不支持兑换现金。',
        '3. 健康提示：运动计时与睡眠评分仅作为日常健康管理参考，不构成任何医疗诊断或临床建议。'
      ]
    },
    privacy: {
      title: '隐私保护政策',
      paragraphs: [
        '我们深知个人健康数据的重要性，并严格遵循《个人信息保护法》及微信小程序平台隐私规范：',
        '1. 最小必要原则：仅在您主动开启「同步微信运动步数」或「智能手表同步」时，读取步数、心率区间与睡眠时长数据。',
        '2. 本地优先存储：白噪音偏好、就寝提醒时间与煤球穿搭记录默认安全保存在本地设备，不会向无关第三方出售或共享。',
        '3. 您的权利：您可随时在「我的」页面关闭微信步数同步或切换设备授权。'
      ]
    }
  };
})(window);
