# 运动睡眠助手小程序：从「煤球 IP」到商业级 UI 交付全流程实战手册

> 本手册专为 **0 基础 UI 新手** 打造，基于本目录中的「煤球小黑猫」视觉基因，全程结合 **Lovart.art** 与专业互联网 UI/UX 设计师的提示词拆解工作流，带你从一张参考图一路推进到 **商业级 IP 资产包 + 微信小程序高保真 UI 交付物**。
>
> **当前进度**：阶段 0 ～ 阶段 3（全套 16 项 IP 与睡眠场景资产 + 微信小程序瘦身包）已 **100% 完成验收**，随时可推进阶段 4（核心 UI 页面交付）。

---

## 全流程总览：从参考图到可上线小程序

```mermaid
flowchart LR
    A["阶段 0：参考图诊断与去重<br/>提取视觉DNA + 规避版权坑"] --> B["阶段 1-2：Lovart.art IP 定稿<br/>主形象 + 三视图 + 状态矩阵 + 场景图"]
    B --> C["阶段 3：设计系统与资产工程化<br/>昼夜双色板 + 透明切图 + WebP瘦身"]
    C --> D["阶段 4：核心 4 页高保真 UI<br/>9:16 竖屏提示词 + ChatCanvas 精修"]
    D --> E["阶段 5：工程化落地与交付<br/>微信小程序代码 / Figma 标注"]
```

---

## 阶段 0：商业级 IP 视觉诊断与「避坑去重」

### 1. 「煤球小黑猫」视觉基因分析
| 视觉基因 | 原参考图特征 | 在「运动睡眠助手」中的商业价值 |
| :--- | :--- | :--- |
| **核心剪影** | 超大蓬松爆炸头毛球 + 尖耳小黑猫 | 剪影辨识度极高，缩小到微信头像或加载图标也一眼认出 |
| **标志眼神** | 半眯、带点起床气的**琥珀橙大眼** | **天然反差萌人设**：白天「傲娇营业打卡运动」，晚上「自带暖光治愈助眠」 |
| **材质质感** | 柔雾植绒 / 泰迪绒盲盒质感（Soft Flocked Plush） | 温暖解压、轮廓干净，兼顾毛绒治愈感与移动端小屏清晰度 |
| **品牌锚点** | 发光琥珀弯月项圈 + 运动发带/手表 + 发光弯月抱枕 | 完成原创版权去重，将 IP 与「运动 + 睡眠」强绑定 |

### 2. 3 个已规避的商业大坑
1. **版权去重红线**：原参考图带工作室水印与海报文字，不可直接抠图商用；通过 **2 头身盲盒比例重构 + 发光弯月项圈专属锚点** 完成了 100% 原创化改造。
2. **小尺寸糊成一团黑**：收整毛发蓬松度为柔雾植绒，并在脸部保留炭灰微提亮渐变，保证在 `48px–120px` 小屏中五官依旧锐利。
3. **深色模式“黑猫隐身”痛点**：所有透明切图边缘均带**暖琥珀轮廓光（Rim Light）**，且两张睡眠场景图自带深蓝星空与柔光被窝，在深色 UI 中立体感极强。

---

## 阶段 1：专业 UI/UX 设计师的「提示词拆解公式」

避免写模糊的“愿望型提示词”（如“帮我画个好看的运动睡眠首页”），所有产出均套用以下两套结构化骨架：

### 公式 A：商业级 IP 角色资产提示词（6 要素）
```text
[1. 角色核心DNA与去重锚点] + [2. 头身比与具体动作情绪（必要时明确打破端坐骨架）]
+ [3. 专属道具(发带/跳绳/弯月抱枕/奖杯)] + [4. 材质与轮廓光规范]
+ [5. 视角与构图规范] + [6. 交付背景与商业约束]
```

### 公式 B：专业级小程序 UI 页面提示词（7 要素）
```text
[1. 平台与尺寸规范(微信小程序 375x812 竖屏 9:16 + 右上角胶囊避让)]
+ [2. 视觉风格基准(Apple Health / Headspace / Calm 极简治愈风)]
+ [3. 色彩体系(60%底色 + 30%卡片色 + 10%IP琥珀强调色)]
+ [4. 自上而下的信息架构(按区块精确指定内容，不让AI自由发挥)]
+ [5. IP 情感融入位置与状态(明确放哪张IP图、做什么交互)]
+ [6. 排版、大圆角与组件质感]
+ [7. 交付视角与禁止项(正视图 Flat UI Mockup、禁止3D斜放手机壳、禁止乱码)]
```

---

## 阶段 2：Lovart.art 实操规范与「尺寸速查表」

### 1. Lovart.art 按用途选尺寸铁律（兼顾超清与省积分）
| 交付物 | 内容 | 推荐比例 | 推荐分辨率 | 选型原因 |
| :--- | :--- | :---: | :---: | :--- |
| **交付物 1** | 主形象定稿（单张） | `1:1` | `2048 × 2048`（2K） | 全项目母版、头像与启动页源图 |
| **交付物 2** | 标准三视图（正/侧/背） | `16:9` | `2048 × 1152`（2K 宽） | 3 个视角横排不拥挤 |
| **交付物 3 · 拼图** | 2×2 四宫格（运动/日常） | `1:1` | `2048 × 2048`（2K） | 一分为四后每只猫仍有 `1024×1024`，细节不糊 |
| **交付物 3 · 双图** | 1×2 横排（系统空状态） | `16:9` | `2048 × 1152`（2K 宽） | 左右拆分后每只猫约 `1024×1024` |
| **交付物 3 · 单图** | 单张动作 / 场景氛围图 | `1:1` 或 `3:4` | `1024` 级（或 `768×1024`） | 小程序内实际显示宽度有限，1K 已足够超清 |
| **阶段 4 · UI 页面** | 微信小程序核心界面稿 | **`9:16`** | **`1152 × 2048`（2K 竖）** | 贴合 `375×812` 手机竖屏，确保小图标与数字清晰 |

### 2. Lovart 画布实用操作与避坑要点
* **多选快捷键（Windows）**：先按 `V` 切到选择工具 → 按住 `Shift` 单击多选（或 `Ctrl` 穿透选编组内子图层）；按住 `空格 + 左键拖拽` 平移画布。
* **防“坐姿锁死”技巧**：生成大动态动作（抱枕头、趴睡、跳绳、伸懒腰）时，在提示词中明确加入「打破原本端坐姿势」与具体道具尺寸，避免 AI 只微调五官。
* **精细抠图与拆层**：对多合一拼图优先使用 Lovart 的 **拆分层 / 提取元素（Extract Layer）**，既能得到零白边的 RGBA 透明 PNG，又能自然剥离平台角落的「AI 生成」水印。
* **省积分策略（微动效替代方案）**：把 Lovart 额度留给 **UI 页面设计**；IP 呼吸微动效可下载单张无水印图，用 **即梦 AI（Seedance）/ 可灵 AI（Kling）/ 海螺 / Vidu** 的每日免费额度制作——**将同一张黑猫图同时放进「首帧 + 尾帧」**，即可得到 100% 丝滑无缝循环动效，分辨率选 `720p` 即可。

### 3. 核心可复用 IP 提示词存档

#### 主形象定稿（Master IP）
```text
[角色DNA] An original cute 3D chibi black cat mascot character ("Mochi-Ball" silhouette), 2-head-tall blind box toy proportion, oversized fluffy round Afro-like charcoal-black fur ball head with two tiny pointed cat ears, chubby compact body, soft curled fluffy tail.
[面部与辨识度] Signature half-lidded sleepy-cute almond eyes in warm glowing amber-orange (#F59E0B), subtle charcoal-grey velvet gradient on the face so facial features stay super clear, tiny glossy black nose.
[专属锚点] Wearing a sleek minimalist amber-orange glowing crescent moon charm collar.
[材质与光影] Soft flocked plush texture mixed with clean matte vinyl finish, studio softbox lighting, subtle warm rim light around the black silhouette.
[构图与交付] Full body front view, sitting cutely, centered on pure solid off-white background (#F7F8FA), Pop Mart & Apple wellness aesthetic, 8k octane render, no text, no watermark.
```

#### 标准三视图（Turnaround Sheet）
```text
Character turnaround reference sheet of the exact same 3D chibi fluffy black cat mascot, showing 3 consistent orthographic views side by side: Front view, Side profile view, and Back view (showing the fluffy round tail and back of the crescent collar). Same soft flocked plush + matte vinyl texture, consistent lighting and proportions across all 3 views, subtle rim light, pure light grey neutral background (#F0F2F5), commercial IP bible layout, no text.
```

#### 运动 4 态（2×2 四宫格，`2048×2048`）
```text
请严格保持定稿黑猫 IP 的外观一致性，生成一张 2x2 网格的「运动打卡场景」IP 动作集，每个动作独立居中、留白充足：
1. (Top-left) 热身准备：Wearing a sporty amber-orange sweatband on its forehead, clenching tiny paws with a determined cute expression.
2. (Top-right) 燃脂运动：Jumping rope energetically, cute tiny motion lines and a single glossy sweat drop, determined amber eyes.
3. (Bottom-left) 打卡达标：Celebrating happily holding a small minimalist glowing golden-star trophy, sparkly happy eyes.
4. (Bottom-right) 久坐提醒：Hands on hips tapping one tiny foot, wearing a mini smartwatch, cute urging expression.
Consistent 3D soft flocked plush + matte vinyl style, bright energetic studio lighting, crisp silhouette, pure solid white background, easy cutout, no text.
```

#### 系统空状态 2 态（1×2 横排，`16:9` 2K）
```text
请严格保持定稿黑猫 IP 的外观一致性，生成 1x2 两个用于小程序系统提示的轻量动作：
1. (Left) 空状态/数据探索：Tilting head curiously while looking through a tiny translucent amber magnifying glass.
2. (Right) 网络异常/重新加载：Slightly startled with extra-poofy static fur ball head and tiny spinning stars above its ears, comical cute expression.
Same 3D flocked plush style, pure solid white background, clean isolated characters, no text.
```

#### 微动效提示词（用于即梦 / 可灵 首尾帧无缝循环）
* **深蓝趴睡图（`scene_sleep_deep`）**：
  ```text
  Subtle seamless looping animation, the fluffy black cat sleeping on the dark blue quilted blanket breathes slowly with gentle body rise and fall, eyes stay peacefully closed, the warm glowing crescent charm and tiny stars outside the window softly twinkle, static locked camera, cozy calm atmosphere.
  ```
* **深蓝抱弯月枕头图（`scene_sleep_pillow`）**：
  ```text
  Subtle seamless looping animation, the fluffy black cat hugging the glowing crescent moon pillow breathes gently and blinks slowly with sleepy amber eyes, the crescent moon pillow pulses with soft warm nightlight glow, static locked camera, keep dark starry blanket background unchanged.
  ```
* **白底热身猫（`ip_sport_warmup`）**：
  ```text
  Subtle seamless looping animation, the cute fluffy black cat wearing the orange headband bounces gently in place warming up, clenching its little fists rhythmically with an energetic determined blink, glowing crescent charm pulses slightly, static locked camera, pure solid white background, clean edges.
  ```

---

## 阶段 3：已入库 IP 资产清点 & 昼夜双主题设计系统

### 1. 本项目已验收资产清单（共 16 项，小程序总包仅 `692.2 KB`）

> 原始 2K 高清母版保存在 `产品形象ip/`，微信小程序专用压缩版（透明 IP 统一为 `512×512` 底部基线居中对齐 WebP；场景图统一为 `750×1000` 满屏 2x 宽 WebP）保存在 `assets/`，原始 `36.64 MB` 已成功瘦身至 **`692.2 KB`**，完全符合微信小程序 `2 MB` 主包规范。

#### A. 透明底交互贴纸资产（14 项，索引见 `assets/ip/manifest.json`）
| 资产 ID | 分类 | 业务使用场景 | 母版路径 | 小程序 WebP（体积） |
| :--- | :---: | :--- | :--- | :--- |
| `ip_master` | 主形象 | 启动页 / 头像 / 品牌展示 | `产品形象ip/raw_transparent/ip_master.png` | `assets/ip/ip_master.webp` (31.5KB) |
| `ip_turnaround_front` | 三视图 | 正面设定基准 | `产品形象ip/raw_transparent/ip_turnaround_front.png` | `assets/ip/ip_turnaround_front.webp` (45.4KB) |
| `ip_turnaround_side` | 三视图 | 侧面设定基准 | `产品形象ip/raw_transparent/ip_turnaround_side.png` | `assets/ip/ip_turnaround_side.webp` (34.9KB) |
| `ip_turnaround_back` | 三视图 | 背面设定基准 | `产品形象ip/raw_transparent/ip_turnaround_back.png` | `assets/ip/ip_turnaround_back.webp` (37.4KB) |
| `ip_sleep_drowsy` | 睡眠态 | 犯困打盹 / 熬夜轻弹窗提醒 | `产品形象ip/raw_transparent/ip_sleep_drowsy.png` | `assets/ip/ip_sleep_drowsy.webp` (37.9KB) |
| `ip_mood_greet` | 日常态 | 举爪打招呼 / 首页日间欢迎 | `产品形象ip/raw_transparent/ip_mood_greet.png` | `assets/ip/ip_mood_greet.webp` (37.2KB) |
| `ip_mood_happy` | 日常态 | 闭眼开心笑 / 打卡好评反馈 | `产品形象ip/raw_transparent/ip_mood_happy.png` | `assets/ip/ip_mood_happy.webp` (38.3KB) |
| `ip_mood_victory` | 日常态 | 比耶鼓励 / 连续坚持激励 | `产品形象ip/raw_transparent/ip_mood_victory.png` | `assets/ip/ip_mood_victory.webp` (38.0KB) |
| `ip_sport_warmup` | 运动态 | 戴发带热身 / 开始运动前 | `产品形象ip/raw_transparent/ip_sport_warmup.png` | `assets/ip/ip_sport_warmup.webp` (44.8KB) |
| `ip_sport_rope` | 运动态 | 燃脂跳绳 / 运动进行中 | `产品形象ip/raw_transparent/ip_sport_rope.png` | `assets/ip/ip_sport_rope.webp` (50.3KB) |
| `ip_sport_win` | 运动态 | 举星奖杯 / 运动目标达标 | `产品形象ip/raw_transparent/ip_sport_win.png` | `assets/ip/ip_sport_win.webp` (40.2KB) |
| `ip_sport_remind` | 运动态 | 叉腰看手表 / 久坐提醒 | `产品形象ip/raw_transparent/ip_sport_remind.png` | `assets/ip/ip_sport_remind.webp` (44.5KB) |
| `ip_state_empty` | 系统态 | 放大镜 / 无数据或搜索空状态 | `产品形象ip/raw_transparent/ip_state_empty.png` | `assets/ip/ip_state_empty.webp` (39.2KB) |
| `ip_state_error` | 系统态 | 炸毛转星星 / 断网或加载异常 | `产品形象ip/raw_transparent/ip_state_error.png` | `assets/ip/ip_state_error.webp` (46.8KB) |

#### B. 沉浸式睡眠氛围场景图（2 项，保留完整背景，索引见 `assets/scenes/manifest.json`）
| 资产 ID | 业务使用场景 | 原图归档 | 小程序 WebP（体积） |
| :--- | :--- | :--- | :--- |
| `scene_sleep_pillow` | 助眠白噪音播放器封面 / 睡前仪式卡 | `产品形象ip/scenes_raw/scene_sleep_pillow.jpg` | `assets/scenes/scene_sleep_pillow.webp` (72.1KB) |
| `scene_sleep_deep` | 睡眠报告页 / 深色模式顶部沉浸头图 | `产品形象ip/scenes_raw/scene_sleep_deep.jpg` | `assets/scenes/scene_sleep_deep.webp` (53.6KB) |

---

### 2. 昼夜双主题视觉设计系统（Design Tokens）

> **融合秘诀**：针对两张深蓝星空睡眠场景图，深色睡眠模式底色采用同色系 **午夜星蓝 `#0D1324`**，场景图底部叠加垂直渐隐遮罩（`transparent -> #0D1324`），实现画面与 UI 界面无缝融为一体。

| 角色层级 | 白天 · 运动模式（Energetic Day） | 夜晚 · 睡眠模式（Cozy Night） | 设计意图 |
| :--- | :--- | :--- | :--- |
| **60% 页面底色** | 柔雾暖灰白 `#F6F7F9` | **午夜星蓝 `#0D1324`** | 白天清爽通透，夜晚与睡眠场景图无缝融合 |
| **30% 卡片容器** | 纯白 `#FFFFFF`（柔和弥散阴影） | 深蓝玻璃卡片 `#161E35`（`1px` 微弱描边 `#263254`） | 现代 Bento Grid 网格层次 |
| **10% 品牌主色** | **琥珀活力橙 `#F59E0B`** | **暖琥珀夜灯光 `#FBBF24`** | 直接提取自黑猫眼眸与弯月项圈，统一品牌血统 |
| **辅助功能色** | 运动达标薄荷绿 `#10B981` | 深度助眠薰衣草紫 `#8B5CF6` | 明确区分「运动消耗」与「睡眠修复」双维指标 |
| **主 / 次文字色** | 炭黑 `#18181B` / 暖灰 `#71717A` | 月光白 `#F4F4F5` / 星雾灰 `#94A3B8` | 确保文字对比度满足 WCAG ≥ 4.5:1 |

* **圆角体系**：大卡片 `24px`、中等卡片 `16px`、核心 CTA 按钮全圆角胶囊 `999px`（呼应毛球猫的圆润亲和感）。
* **间距网格**：严格遵循 `8px` 基准网格（页面左右边距 `16px`，卡片间距 `12px–16px`）。
* **字体规范**：核心数据指标（步数、卡路里、睡眠评分）使用 `SF Pro Rounded` / `DIN Alternate` 大号粗体（`32px–44px`）；正文使用系统默认 `PingFang SC` / `HarmonyOS Sans`。

---

## 阶段 4：小程序「核心 5 页高保真 UI」全中文提示词与原地汉化指南

**微信小程序专属安全区铁律**：
* 画布比例：**`9:16` 竖屏**（逻辑尺寸 `375 × 812`，Lovart 生成选 `1152 × 2048` 2K 竖图）。
* **顶部右上角**：必须给微信官方胶囊按钮（`··· | ◉`）预留空白安全区，不要放置设置/通知图标。
* **底部导航栏**：4 个精简 Tab —— `今日` / `运动` / `助眠` / `我的`，底部预留 iPhone Home 指示条安全区。
* **微信小程序登录规范**：严禁打开即强制登录！第 5 页登录页用于「未登录点击头像 / 点击同步微信步数 / 保存打卡」时触发，左上角需提供 `先逛逛` 跳过入口。

---

### A. 已有 5 张英文高保真稿 ➔「原地无损汉化」专属提示词（强烈推荐！）

> **操作方式**：在 Lovart.art 中**逐张单独选中**你已经生成的英文高保真 UI 图作为参考（保持 **`9:16` 2K**，优先选用中文文字渲染精准的模型如 Nano Banana Pro / Seedream / GPT-Image），直接复制下面对应页面的**逐字替换指令**，即可 **100% 锁死现有神级排版、配色、黑猫形象和图标**，只做精准简体中文替换。

#### ① 首页 · 今日状态舱（选中英文首页图，直接复制）
```text
请严格保留参考图中 100% 相同的 UI 排版布局、配色、卡片圆角、图标、数字样式和黑猫 IP 形象，【仅将画面中的所有英文文字精准汉化为清晰、工整、无乱码的现代简体中文（苹方无衬线风格）】，对照替换如下：
- "Good Morning" → "早安"
- "Tue, Dec 15" → "12月15日 周二"
- "A healthier you, brighter tomorrow." → "动得轻盈，睡得香甜"
- "You got this!" → "今天也要加油呀！"
- "Daily Vitality Score" → "今日活力分"（大数字 86 保持不变）
- 三个小圆图标下方标签 → "轻运动"、"好心情"、"深睡眠"
- "Steps" → "今日步数"，右上角 "Today >" → "今日 >"
- "/ 8,000 steps" → "/ 8,000 步"，"320 kcal" → "320 千卡"
- "Sleep" → "昨晚睡眠"，右上角 "Today >" → "今日 >"
- "7h 45m" → "7小时45分"，"Sleep Score 88" → "睡眠评分 88"
- 底部两个胶囊按钮："Start Workout →" → "开始运动 →"，"Wind Down →" → "睡前放松 →"
- 底部导航栏 4 个标签："Home / Sport / Sleep / Profile" → "今日 / 运动 / 助眠 / 我的"
要求：所有中文字体锐利清晰、字号层级与原图严格对齐，禁止出现任何残留英文单词或错别字乱码。
```

#### ② 助眠与睡眠报告页（选中英文深色助眠页，直接复制）
```text
请严格保留参考图中 100% 相同的深蓝星空背景、抱弯月黑猫场景、玻璃拟态卡片、声波条、阶梯睡眠图和配色，【仅将所有英文文字精准汉化为清晰工整的简体中文（苹方无衬线风格）】，对照替换如下：
- "Better Sleep" → "安心好眠"
- "A kinder tomorrow" → "今晚好好休息"
- 删除背景两侧多余的零碎英文小字（如 "REST RECHARGE"、"GOOD NIGHT"），保持星空纯净
- "Rain & Cat Purr · 30 min" → "雨声与猫呼噜 · 30分钟"
- "A calmer mind, a sweeter night" → "放松思绪，伴你入梦"
- "Sleep Stages" → "睡眠阶段"，右侧 "Details >" → "详情 >"
- "8h 10m Total" → "8小时10分" 与下方小字 "总时长"
- "92% Efficiency" → "92%" 与下方小字 "睡眠效率"
- 图表下方 3 个图例："Deep Sleep / Light Sleep / REM" → "深睡 / 浅睡 / 快速眼动"
- "Smart Bedtime · 23:00" → "智能就寝提醒 · 23:00"
- "A better you tomorrow" → "到点准时提醒入睡"
- 底部导航栏 4 个标签："Home / Sport / Sleep / Profile" → "今日 / 运动 / 助眠 / 我的"
要求：中文字体清晰细腻无错别字，保留原有高级暗夜发光质感，无残留英文。
```

#### ③ 运动打卡与训练页（选中英文运动页，直接复制）
```text
请严格保留参考图中 100% 相同的排版、橙色打卡圆点、戴发带黑猫、进度条、柱状图和卡片布局，【仅将所有英文文字精准汉化为清晰工整的简体中文（苹方无衬线风格）】，对照替换如下：
- "Workout Hub" → "运动打卡"
- 星期栏 "Mon Tue Wed Thu Fri Sat Sun" → "一 二 三 四 五 六 日"
- "Weekly Calories Goal" → "本周燃脂目标"
- "420 / 600 kcal" → "420 / 600 千卡"
- 激励副文案 → "坚持住！离本周目标只差一点点啦"
- 橙色大按钮："Start 15-Min Fat Burn →" → "开始 15 分钟燃脂 →"
- "Quick Workout Mode" → "快捷训练"，右侧 "See All >" → "全部 >"
- 4 个训练卡片：
  - "Running / 20 min" → "户外慢跑 / 20 分钟"
  - "Rope Skipping / 15 min" → "燃脂跳绳 / 15 分钟"
  - "Home HIIT / 12 min" → "居家 HIIT / 12 分钟"
  - "Bedtime Stretch / 10 min" → "睡前拉伸 / 10 分钟"
- "Weekly Activity" → "本周运动趋势"，右侧 "4,320 kcal This Week" → "4,320 千卡 / 本周累计"
- 柱状图底部横坐标 → "一 二 三 四 五 六 日"
- 底部导航栏 4 个标签："Home / Sport / Sleep / Profile" → "今日 / 运动 / 助眠 / 我的"
要求：所有中文锐利清晰无错别字，不改动原有卡片与 IP 形象。
```

#### ④ 个人中心与煤球徽章馆（选中英文个人中心页，直接复制）
```text
请严格保留参考图中 100% 相同的布局、黑猫头像、徽章网格、举星黑猫和设置列表样式，【仅将所有英文文字精准汉化为清晰工整的简体中文（苹方无衬线风格）】，对照替换如下：
- "My Profile" → "我的"，下方日期 → "12月15日 周二"
- "Mochi Owner" → "煤球铲屎官"
- "21-Day Healthy Streak" → "连续健康打卡 21 天"
- "IP Wardrobe >" → "煤球装扮 >"
- 3 列统计标签："Total Workouts" → "累计运动"，"Avg Sleep Score" → "平均睡眠分"，"Unlocked Badges" → "已解锁徽章"（数字 48 / 86 / 12/20 保留）
- "My Cat Badges & Stickers" → "我的煤球徽章馆"，右侧 "See All >" → "全部 >"
- 6 个徽章名称依次替换为："早起达人"、"跳绳王者"、"深睡冠军"、"自律跑者"、"燃脂新星"、"冥想猫猫"
- 底部 4 行设置项依次替换为：
  - "同步微信运动步数"（右侧绿色开关保留）
  - "智能手表同步"（右侧小字 "已连接 >"）
  - "睡前提醒"（右侧 "23:00 >"）
  - "主题模式"（右侧 "自动昼夜 >"）
- 底部导航栏 4 个标签："Home / Sport / Sleep / Profile" → "今日 / 运动 / 助眠 / 我的"
要求：字体清晰无变形乱码，完全保留原图版式与质感。
```

#### ⑤ 欢迎与微信一键登录页（选中英文登录页，直接复制）
```text
请严格保留参考图中 100% 相同的极简暖白背景、居中光晕黑猫、环绕微图标、微信绿大按钮和排版结构，【仅将所有英文文字精准汉化为清晰工整的简体中文（苹方无衬线风格）】，对照替换如下：
- 左上角 "Skip / Browse First" → "先逛逛"
- 居中品牌大标题 "Mochi Fit & Sleep" → "煤球运动睡眠助手"
- 下方副标题 "Move better by day, sleep deeper by night." → "白天轻盈运动，夜晚安心好眠"
- 微信绿色大按钮："WeChat One-Tap Login" → "微信一键登录"（保留白色微信对话气泡图标）
- 底部勾选协议文字："I agree to User Agreement & Privacy Policy" → "我已阅读并同意《用户协议》与《隐私政策》"
要求：中文字体居中对齐、粗细层级优雅高级、零错别字、无残留英文。
```

---

### C. 核心二级业务页（4 页全中文 `9:16` 提示词，凑齐完整 9 页商业视觉稿）

> **⚠️ 二级页专业 UX 铁律**：所有二级子页面**底部不放 4-Tab 主导航栏**，改为**左上角 `<` 返回箭头 + 右上角微信胶囊安全区 + 底部专属主操作区**。每次生成均保持 **`9:16` 2K 竖屏**，并按标注**同时挂入「同色系主页参考 + 对应 IP 资产」**以 100% 锁定设计规范。

#### 二级页 ①：运动计时与实时伴随页
* **Lovart 参考图挂入**：`运动Hub页UI·中文版.png`（锁风格） + `ip_sport_rope.png`（跳绳煤球猫）
```text
请严格延续参考图中微信小程序的 Apple 极简活力设计系统、浅灰白底色（#F6F7F9）、纯白 24px 大圆角卡片、琥珀橙（#F59E0B）与薄荷绿（#10B981）配色，设计一个「运动计时与实时伴随」二级子页面（9:16 竖屏平面正视图，无手机边框，底部不要主 Tab 导航栏）：

[从上到下信息架构]
1. 顶部导航栏：左侧极简返回箭头 "<" + 居中标题 "燃脂跳绳 · 进行中"，右上角预留微信小程序胶囊按钮（··· | ◉）。
2. 中央核心伴随计时区：顶部柔和暖白圆角舞台中，居中展示参考图里的 3D 跳绳煤球黑猫（配轻快动感线条），猫上方有一个精致暖琥珀小气泡文字 "节奏很稳，继续加油！"；紧贴猫的下方环绕或居中展示超大号清晰数字倒计时环 "09:42"（薄荷绿渐变到琥珀橙进度圆环），小字标注 "剩余时间 / 15:00"。
3. 实时数据三列 Bento 胶囊卡（纯白圆角卡片）：
   - 左："186 千卡"（已消耗）
   - 中："128 次/分"（实时心率，配小橙色心形图标）
   - 右："980 次"（累计跳绳）
4. 底部运动控制区（大间距清晰好点）：
   - 左侧圆形浅灰按钮（音效/音乐图标）
   - 中间超大主按钮（琥珀橙渐变圆形，白色双竖线 "暂停" 图标）
   - 右侧圆形深炭黑按钮（白色方块 "结束" 图标，下方小字 "长按结束"）

所有文字必须 100% 为清晰工整的现代简体中文（苹方风格）与锐利数字，无英文单词、无错别字乱码，Figma 商业交付级质感。
```

#### 二级页 ②：沉浸式助眠混音播放器页
* **Lovart 参考图挂入**：`睡眠Sanctuary页UI·中文版.png`（锁风格） + `scene_sleep_pillow.jpg`（抱弯月抱枕黑猫）
```text
请严格延续参考图中深午夜星蓝（#0D1324）的极简治愈暗夜设计系统与深蓝磨砂玻璃卡片（#161E35，1px 微光描边），设计一个「沉浸式助眠混音播放器」二级子页面（9:16 竖屏平面正视图，无手机边框，底部不要主 Tab 导航栏）：

[从上到下信息架构]
1. 顶部全幅沉浸星空舞台：无缝融合参考图里的深蓝星空抱弯月抱枕煤球黑猫，底部平滑渐隐融入 #0D1324 午夜蓝底色；左上角极简半透明圆形返回箭头 "<"，右上角预留微信暗色胶囊安全区。
2. 播放标题与呼吸节奏区（叠加在渐隐区下方）：居中白色大标题 "雨声与猫呼噜"，下方柔和星雾灰副标题 "4-7-8 呼吸引导 · 伴你入眠"，以及一条精致的发光暖琥珀播放声波进度条（左右时间标注 "12:18" 与 "30:00"）。
3. 声音混音调节卡（深蓝磨砂玻璃 24px 大圆角卡片）：标题 "自定义白噪音混音"，内置 3 行极简图标 + 发光滑块：
   - 行 1：雨滴图标 + "窗外细雨" + 暖琥珀发光进度滑块（75%）
   - 行 2：猫耳图标 + "煤球呼噜" + 薰衣草紫发光进度滑块（60%）
   - 行 3：火焰图标 + "壁炉轻响" + 柔蓝发光进度滑块（30%）
4. 底部播放控制与定时栏：
   - 左：定时胶囊按钮 "定时 30分钟"（小闹钟图标）
   - 中：超大发光暖琥珀圆形 "暂停" 主按钮（带柔和夜灯光晕）
   - 右：呼吸灯切换图标 "呼吸引导"

所有文字必须 100% 清晰工整的简体中文与数字，零英文残留、零错别字，极高治愈氛围与 Figma 商业级质感。
```

#### 二级页 ③：睡眠深度分析报告页（趴被窝熟睡神图主舞台！）
* **Lovart 参考图挂入**：`睡眠Sanctuary页UI·中文版.png`（锁风格） + `scene_sleep_deep.jpg`（趴深蓝棉被熟睡配弯月星空）
```text
请严格延续参考图中深午夜星蓝（#0D1324）暗夜设计系统与深蓝玻璃卡片（#161E35），设计一个「睡眠深度分析报告」二级详情页（9:16 竖屏平面正视图，无手机边框，底部不要主 Tab 导航栏）：

[从上到下信息架构]
1. 顶部沉浸睡眠头图：采用参考图里趴在深蓝棉被上香香熟睡、窗外挂着发光弯月的煤球黑猫，底部平滑渐隐融入 #0D1324 背景；左上角白色返回箭头 "<" + 标题 "睡眠报告"，右上角预留微信胶囊安全区；头图左下角叠放极简日期与评分徽章 "12月15日 昨晚睡眠" + 发光暖琥珀大号胶囊 "睡眠评分 92 · 极佳"。
2. 核心睡眠指标 2x2 玻璃卡片网格：
   - "入睡耗时 · 14 分钟"（标签 "较快入睡"）
   - "深度睡眠 · 2小时25分"（薰衣草紫强调，占比 "30%"）
   - "浅度睡眠 · 4小时10分"（星河蓝强调，占比 "51%"）
   - "快速眼动 · 1小时35分"（暖琥珀强调，占比 "19%"）
3. 近期睡眠趋势折线/柱状图卡片（深蓝磨砂卡片）：标题 "近 7 天睡眠评分趋势"，展示周一至周日平滑发光薰衣草紫渐变柱状图与 85 分基准虚线。
4. 煤球 AI 助眠小贴士卡片（底部暖琥珀微光描边卡片）：带一个小弯月图标，标题 "煤球的睡眠建议"，两行清晰中文正文 "昨晚深睡比例很理想！建议今晚继续在 23:00 前放下手机，配合 10 分钟睡前拉伸。"
5. 底部轻量胶囊按钮："生成晚安睡眠海报分享"。

所有文字必须 100% 清晰工整的简体中文与数字，零英文残留、零错别字，顶级暗夜数据可视化质感。
```

#### 二级页 ④：煤球装扮衣橱页（高留存互动王牌！）
* **Lovart 参考图挂入**：`个人中心页UI·中文版.png`（锁风格） + `ip_master.png`（主形象黑猫，可同时附上 `ip_sport_warmup.png` 参考发带风格）
```text
请严格延续参考图中浅暖灰白（#F6F7F9）、纯白 24px 大圆角卡片与琥珀橙（#F59E0B）的 Apple 极简治愈风格，设计一个「煤球装扮衣橱」二级子页面（9:16 竖屏平面正视图，无手机边框，底部不要主 Tab 导航栏）：

[从上到下信息架构]
1. 顶部导航栏：左侧返回箭头 "<" + 居中标题 "煤球装扮"，右侧紧邻微信胶囊安全区左侧放一枚精致暖琥珀圆角积分徽章 "✦ 1,280 活力豆"。
2. 顶部大预览展示台（暖奶油渐变 24px 大圆角舞台卡片）：居中展示参考图里的 3D 蓬松煤球黑猫，周围有柔和星光光晕；右下角带一个迷你胶囊标签 "当前穿搭：发光弯月项圈"。
3. 装扮分类标签栏（横向 4 个简洁胶囊 Tab）："全部"（琥珀橙选中态）、"运动头饰"、"助眠项圈"、"随身道具"。
4. 装扮道具 3 列网格卡片区（共 6 格纯白圆角方块，每格含 3D 精致迷你道具图标 + 中文名 + 状态标签）：
   - 格 1：发光弯月项圈（琥珀边框 + "已穿戴" 标签）
   - 格 2：活力橙运动发带（"已拥有" 标签）
   - 格 3：发光弯月抱枕（"已拥有" 标签）
   - 格 4：冠军星光奖杯（"已拥有" 标签）
   - 格 5：云朵助眠睡帽（微灰解锁态 + "500 活力豆"）
   - 格 6：极光运动耳机（微灰解锁态 + "800 活力豆"）
5. 底部固定操作栏（纯白微阴影浮条）：全宽圆角大胶囊按钮（深炭黑配暖琥珀字或纯琥珀橙渐变白字）"保存当前装扮"。

所有文字必须 100% 清晰工整的现代简体中文（苹方风格），3D 道具风格与煤球猫保持高度统一的毛绒/哑光软胶盲盒质感，零英文单词、零错别字。
```

---

### D. 后续新页面直接生成「原生简体中文 UI」通用约束模板

后续如果你还要在 Lovart 新增其他中文页面（如：**运动计时页、白噪音选声页、煤球装扮衣橱页、周/月数据报表页**），直接在任何 UI 提示词末尾粘贴下面这段**中文排版锁死模板**即可：

```text
[中文UI排版与规范强制约束]
- 界面所有文字必须 100% 使用现代简体中文（苹方 PingFang SC / 思源黑体风格），数字使用圆润现代无衬线字体，严禁出现英文占位词或笔画黏连乱码。
- 严格遵循微信小程序 9:16 竖屏设计规范，右上角预留微信胶囊按钮安全区，底部导航栏统一为「今日 / 运动 / 助眠 / 我的」。
- 视觉规范严格延续既有设计系统：浅色页底色 #F6F7F9 + 纯白 24px 大圆角卡片；深色助眠页底色 #0D1324 午夜星蓝 + 深蓝玻璃卡片 #161E35；主强调色琥珀橙 #F59E0B，运动薄荷绿 #10B981，助眠薰衣草紫 #8B5CF6。
- 平面正视图展示（Flat straight-on UI screen），不要 3D 斜放手机模型边框。
```

---

## 阶段 5：从视觉稿到「可上线小程序」的最后一公里

### 两条落地路径
* **路径 A（极速 AI 闭环 · 强烈推荐）**：将 `assets/ip/`、`assets/scenes/` 真实资产 + 阶段 4 汉化后的 5 页视觉定调图，直接交由 AI 编程助手 1:1 编写符合微信小程序规范的 **WXML / WXSS**（或 **UniApp / Taro**）高保真可运行代码，零设计软件门槛。
* **路径 B（外包开发交付）**：在免费设计工具 **MasterGo / Figma** 中将 Lovart 页面视觉稿垫底还原为可编辑矢量组件稿，贴入 `raw_transparent/` 透明切图，导出标注链接与 `assets/` 压缩包一并移交前端工程师。

---

## 项目交付验收清单（Handoff Checklist）

- [x] **IP 原创主形象定稿**（已去重、无水印、`ip_master`）
- [x] **角色标准三视图**（正/侧/背一致性达标）
- [x] **全套业务状态透明切图**（14 张透明 PNG 母版 + `512×512` 统一基线 WebP 瘦身包 + `manifest.json`）
- [x] **电影级深蓝睡眠氛围场景图**（2 张无水印原图 + `750×1000` 满屏 2x 宽 WebP 瘦身包）
- [x] **昼夜双主题设计规范定调**（浅灰白运动模式 `#F6F7F9` + 午夜星蓝睡眠模式 `#0D1324` + 琥珀主色 `#F59E0B`）
- [x] **核心 5 页高保真 UI 中文视觉稿**（`01_welcome_login.png` ～ `05_profile_badges.png`，已规范命名入库 `产品形象ip/design_refs/`）
- [x] **核心 4 页二级业务页中文视觉稿**（`06_workout_timer.png` ～ `09_ip_wardrobe.png`，零错字满分定稿）
- [x] **全套 9 页商业视觉交付总览图 & 路由索引表**（`产品形象ip/UI视觉交付总览_9页全家桶.png` + `design_refs/manifest.json`）
- [ ] **IP 呼吸微动效**（可选：用即梦 / 可灵 首尾帧循环生成 1~2 个核心动效）
- [ ] **微信小程序前端代码 / 高保真交互原型落地**
