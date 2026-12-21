# 煤球 · 研发文件全景

自动生成于 2026-12-21 09:22:39（北京时间） · docs/APP-13-done-archive · 072363d

[打开交互画布](./%E7%85%A4%E7%90%83_AI%E7%A0%94%E5%8F%91%E6%96%87%E4%BB%B6%E5%85%A8%E6%99%AF.html) · HTML 与本索引随本地监听器更新，PNG 为手动导出快照。

**W2 分工开发**  IN_PROGRESS（APP-01～04、APP-07、APP-09、APP-11 与 APP-13 已 DONE，后端核心服务全部收口，8/16 完成 50%；APP-08 为 REVIEW 待真机 Q01/C09/C10；APP-05/06 仍卡 GH；APP-10 待 APP-08 真机闭环或人工批准并行开工）

已完成 8 · 受阻 2 · 评审中 1 · 待排期候选 5


## 任务与阻断

- APP-01 · 双端最小工程 · DONE · frontend · G0 GD GW
- APP-02 · 服务端最小工程 · DONE · backend · G0 GD GW
- APP-03 · 会话与记录契约评审 · DONE · backend · G0 GD GW
- APP-04 · 双端与后端质量门禁 · DONE · qa · APP-01 APP-02
- APP-05 · iOS 心率通道验证 · BLOCKED · frontend · APP-01 GH
- APP-06 · Android 心率通道验证 · BLOCKED · frontend · APP-01 GH
- APP-07 · 游客首页与运动计时 · DONE · frontend · APP-01
- APP-08 · 并发音频与锁屏验证 · REVIEW · frontend · APP-04 APP-07
- APP-09 · 登录与授权服务 · DONE · backend · APP-02 APP-03 APP-04 GC GI
- APP-11 · 活动保存与衣橱权益 · DONE · backend · APP-09 GC
- APP-13 · 晨记和回顾服务 · DONE · backend · APP-11 GC
- APP-05 / 06 · GH · 等待客户端工程、测试设备与授权、型号及实时阈值。禁止提前开启真实采集 · 产品 / 隐私负责人 / QA

## 持续集成配置

仅反映本地工作流定义，未查询远端执行结果。

- pull_request · 已配置 · develop, main
- push · 已配置 · develop, main
- changes · 已配置 · github.event_name == &#x27;pull_request&#x27;
- governance-check · 已配置 · ${{ !cancelled() }}
- architecture-and-isolation-gates · 已配置 · ${{ !cancelled() &amp;&amp; ( needs.changes.result == &#x27;skipped&#x27;  /  /  needs.changes.outputs.backend == &#x27;true&#x27;  /  /  needs.changes.outputs.frontend == &#x27;tru
- backend · 已配置 · ${{ !cancelled() &amp;&amp; ( needs.changes.result == &#x27;skipped&#x27;  /  /  needs.changes.outputs.backend == &#x27;true&#x27;  /  /  needs.changes.outputs.ci == &#x27;true&#x27;  /  / 
- frontend-android · 已配置 · ${{ !cancelled() &amp;&amp; ( needs.changes.result == &#x27;skipped&#x27;  /  /  needs.changes.outputs.frontend == &#x27;true&#x27;  /  /  needs.changes.outputs.ci == &#x27;true&#x27;  /  / 
- frontend-ios-unsigned · 已配置 · ${{ !cancelled() &amp;&amp; ( needs.changes.result == &#x27;skipped&#x27;  /  /  needs.changes.outputs.frontend == &#x27;true&#x27;  /  /  needs.changes.outputs.ci == &#x27;true&#x27;  /  / 
- ci-summary · 已配置 · always()
- 记录路径分类 · 已配置 · changes · 执行步骤
- 检查治理文件 · 已配置 · governance-check · 执行步骤
- 检查合并冲突标记 · 已配置 · governance-check · 执行步骤
- Run W0/W1 planning DAG and PRD coverage checks · 已配置 · governance-check · 执行步骤
- Install PyYAML for OpenAPI and gate checks · 已配置 · architecture-and-isolation-gates · 执行步骤
- Run architecture, release isolation, and OpenAPI gates · 已配置 · architecture-and-isolation-gates · 执行步骤
- Run independent positive and negative gate tests · 已配置 · architecture-and-isolation-gates · 执行步骤
- Validate backend Docker Compose configuration · 已配置 · backend · 执行步骤
- Install frozen backend dependencies · 已配置 · backend · 执行步骤
- Run backend integration tests against isolated MySQL 8.4 · 已配置 · backend · 执行步骤
- Print Flutter toolchain version · 已配置 · frontend-android · 执行步骤
- Fetch Flutter dependencies · 已配置 · frontend-android · 执行步骤
- Run Flutter static analysis · 已配置 · frontend-android · 执行步骤
- Run Flutter widget tests · 已配置 · frontend-android · 执行步骤
- Build Android debug APK · 已配置 · frontend-android · 执行步骤
- Print Flutter toolchain version · 已配置 · frontend-ios-unsigned · 执行步骤
- Fetch Flutter dependencies · 已配置 · frontend-ios-unsigned · 执行步骤
- Build unsigned iOS runner · 已配置 · frontend-ios-unsigned · 执行步骤
- Report CI execution matrix and explicit not-executed boundaries · 已配置 · ci-summary · 执行步骤

## 文件索引

收录 394 份文件。排除本图产物、忽略项、敏感路径和外部链接。缺少人工说明时按路径和文档标题归类。

### 1 产品需求与原型

明确用户路径与验收方式

| 文件 | 作用 | 最近修改（北京时间） |
|---|---|---|
| [.agents/skills/ai-ip-to-ui-pipeline/SKILL.md](../../.agents/skills/ai-ip-to-ui-pipeline/SKILL.md) | 设计制作工具，用于IP 到界面的制作流程。 | 2026-12-21 09:17:48 |
| [.agents/skills/ai-ip-to-ui-pipeline/references/prompt_templates.md](../../.agents/skills/ai-ip-to-ui-pipeline/references/prompt_templates.md) | 设计制作工具，用于形象与场景提示词模板。 | 2026-12-21 09:17:48 |
| [.agents/skills/ai-ip-to-ui-pipeline/scripts/__pycache__/build_ui_showcase.cpython-313.pyc](../../.agents/skills/ai-ip-to-ui-pipeline/scripts/__pycache__/build_ui_showcase.cpython-313.pyc) | Python 编译缓存，无独立业务职责。 | 2026-12-21 09:17:48 |
| [.agents/skills/ai-ip-to-ui-pipeline/scripts/__pycache__/optimize_miniprogram_assets.cpython-313.pyc](../../.agents/skills/ai-ip-to-ui-pipeline/scripts/__pycache__/optimize_miniprogram_assets.cpython-313.pyc) | Python 编译缓存，无独立业务职责。 | 2026-12-21 09:17:48 |
| [.agents/skills/ai-ip-to-ui-pipeline/scripts/__pycache__/qa_contact_sheet.cpython-313.pyc](../../.agents/skills/ai-ip-to-ui-pipeline/scripts/__pycache__/qa_contact_sheet.cpython-313.pyc) | Python 编译缓存，无独立业务职责。 | 2026-12-21 09:17:48 |
| [.agents/skills/ai-ip-to-ui-pipeline/scripts/build_ui_showcase.py](../../.agents/skills/ai-ip-to-ui-pipeline/scripts/build_ui_showcase.py) | 设计制作工具，用于界面总览生成。 | 2026-12-21 09:17:48 |
| [.agents/skills/ai-ip-to-ui-pipeline/scripts/optimize_miniprogram_assets.py](../../.agents/skills/ai-ip-to-ui-pipeline/scripts/optimize_miniprogram_assets.py) | 设计制作工具，用于原始素材优化。 | 2026-12-21 09:17:48 |
| [.agents/skills/ai-ip-to-ui-pipeline/scripts/qa_contact_sheet.py](../../.agents/skills/ai-ip-to-ui-pipeline/scripts/qa_contact_sheet.py) | 设计制作工具，用于素材校对拼图。 | 2026-12-21 09:17:48 |
| [README.md](../../README.md) | 查找原型、需求、协作规范和初始启动入口。当前进度以 WORK_STATE 为准。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_aurora_phones.webp](../../assets/ip/ip_aurora_phones.webp) | 原型资源 · 煤球穿戴-猫耳耳机（未解锁，灰白）。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_aurora_phones_unlocked.webp](../../assets/ip/ip_aurora_phones_unlocked.webp) | 原型资源 · 煤球穿戴-猫耳耳机（已解锁，紫罗兰与蜜桃粉）。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_cloud_cap.webp](../../assets/ip/ip_cloud_cap.webp) | 原型资源 · 煤球穿戴-云朵睡帽（未解锁，灰白）。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_cloud_cap_unlocked.webp](../../assets/ip/ip_cloud_cap_unlocked.webp) | 原型资源 · 煤球穿戴-云朵睡帽（已解锁，暮蓝与奶白）。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_master.webp](../../assets/ip/ip_master.webp) | 原型资源 · 品牌主形象定稿（启动页/头像/核心展示）。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_mood_greet.webp](../../assets/ip/ip_mood_greet.webp) | 原型资源 · 日常情绪-举爪打招呼/首页欢迎。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_mood_happy.webp](../../assets/ip/ip_mood_happy.webp) | 原型资源 · 日常情绪-闭眼开心笑/打卡好评。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_mood_victory.webp](../../assets/ip/ip_mood_victory.webp) | 原型资源 · 日常情绪-比耶鼓励/连续坚持。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_sleep_drowsy.webp](../../assets/ip/ip_sleep_drowsy.webp) | 原型资源 · 睡眠情绪-低头犯困/准备入睡。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_sport_kettlebell.webp](../../assets/ip/ip_sport_kettlebell.webp) | 原型资源 · 运动态-壶铃训练（双爪握薄荷绿壶铃）。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_sport_remind.webp](../../assets/ip/ip_sport_remind.webp) | 原型资源 · 运动态-叉腰看手表/久坐提醒。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_sport_rope.webp](../../assets/ip/ip_sport_rope.webp) | 原型资源 · 运动态-燃脂跳绳/运动进行中。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_sport_strength.webp](../../assets/ip/ip_sport_strength.webp) | 原型资源 · 运动态-力量训练（双爪举橙色哑铃）。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_sport_warmup.webp](../../assets/ip/ip_sport_warmup.webp) | 原型资源 · 运动态-戴发带热身准备。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_sport_win.webp](../../assets/ip/ip_sport_win.webp) | 原型资源 · 运动态-举星奖杯/运动目标达标。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/ip_state_empty.webp](../../assets/ip/ip_state_empty.webp) | 原型资源 · 系统态-放大镜/无数据或搜索空状态。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ip/manifest.json](../../assets/ip/manifest.json) | 登记该组资源的路径、用途与规格，供原型构建打包。 | 2026-12-21 09:17:48 |
| [assets/motion/manifest.json](../../assets/motion/manifest.json) | 登记该组资源的路径、用途与规格，供原型构建打包。 | 2026-12-21 09:17:48 |
| [assets/motion/scene_sleep_deep.mp4](../../assets/motion/scene_sleep_deep.mp4) | 原型资源 · 熟睡场景循环动效。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/scenes/manifest.json](../../assets/scenes/manifest.json) | 登记该组资源的路径、用途与规格，供原型构建打包。 | 2026-12-21 09:17:48 |
| [assets/scenes/scene_sleep_deep.webp](../../assets/scenes/scene_sleep_deep.webp) | 原型资源 · 助眠场景-趴被窝熟睡10秒原生首尾帧无缝循环微动效（全程安心闭眼·已去水印）。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/scenes/scene_sleep_pillow.webp](../../assets/scenes/scene_sleep_pillow.webp) | 原型资源 · 助眠场景-抱发光弯月抱枕（助眠白噪音播放器封面/睡前仪式卡）。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ui/manifest.json](../../assets/ui/manifest.json) | 登记该组资源的路径、用途与规格，供原型构建打包。 | 2026-12-21 09:17:48 |
| [assets/ui/outfit_amber_headband.webp](../../assets/ui/outfit_amber_headband.webp) | 原型资源 · 衣橱道具-活力橙运动发带。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ui/outfit_aurora_phones.webp](../../assets/ui/outfit_aurora_phones.webp) | 原型资源 · 衣橱道具-猫耳耳机（未解锁，灰白）。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ui/outfit_aurora_phones_unlocked.webp](../../assets/ui/outfit_aurora_phones_unlocked.webp) | 原型资源 · 衣橱道具-猫耳耳机（已解锁，紫罗兰与蜜桃粉）。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ui/outfit_cloud_cap.webp](../../assets/ui/outfit_cloud_cap.webp) | 原型资源 · 衣橱道具-云朵睡帽（未解锁，灰白）。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ui/outfit_cloud_cap_unlocked.webp](../../assets/ui/outfit_cloud_cap_unlocked.webp) | 原型资源 · 衣橱道具-云朵睡帽（已解锁，暮蓝与奶白）。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ui/outfit_moon_collar.webp](../../assets/ui/outfit_moon_collar.webp) | 原型资源 · 衣橱道具-发光弯月项圈。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ui/outfit_moon_pillow.webp](../../assets/ui/outfit_moon_pillow.webp) | 原型资源 · 衣橱道具-发光弯月抱枕。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ui/outfit_star_trophy.webp](../../assets/ui/outfit_star_trophy.webp) | 原型资源 · 衣橱道具-冠军星光奖杯。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ui/workout_rope.webp](../../assets/ui/workout_rope.webp) | 原型资源 · 快捷训练-燃脂跳绳煤球。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ui/workout_run.webp](../../assets/ui/workout_run.webp) | 原型资源 · 快捷训练-户外慢跑煤球。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [assets/ui/workout_stretch.webp](../../assets/ui/workout_stretch.webp) | 原型资源 · 快捷训练-睡前拉伸煤球。受保护的设计资产。 | 2026-12-21 09:17:48 |
| [docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md](../../docs/01-prd/01-PRD-%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B-v1.0.md) | 从用户目标到 9 个页面、数据规则和 49 条验收用例。第 14 章列出发布前待确认事项。 | 2026-12-21 09:17:48 |
| [docs/01-prd/README.md](../../docs/01-prd/README.md) | 定位 PRD 原稿，说明新增人工裁决的编号、内容与登记方法。 | 2026-12-21 09:17:48 |
| [frontend/assets/images/ip_aurora_phones_unlocked.webp](../../frontend/assets/images/ip_aurora_phones_unlocked.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/ip_cloud_cap_unlocked.webp](../../frontend/assets/images/ip_cloud_cap_unlocked.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/ip_master.webp](../../frontend/assets/images/ip_master.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/ip_mood_greet.webp](../../frontend/assets/images/ip_mood_greet.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/ip_mood_happy.webp](../../frontend/assets/images/ip_mood_happy.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/ip_mood_victory.webp](../../frontend/assets/images/ip_mood_victory.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/ip_sleep_drowsy.webp](../../frontend/assets/images/ip_sleep_drowsy.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/ip_sport_kettlebell.webp](../../frontend/assets/images/ip_sport_kettlebell.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/ip_sport_remind.webp](../../frontend/assets/images/ip_sport_remind.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/ip_sport_rope.webp](../../frontend/assets/images/ip_sport_rope.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/ip_sport_strength.webp](../../frontend/assets/images/ip_sport_strength.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/ip_sport_warmup.webp](../../frontend/assets/images/ip_sport_warmup.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/ip_sport_win.webp](../../frontend/assets/images/ip_sport_win.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/ip_state_empty.webp](../../frontend/assets/images/ip_state_empty.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/outfit_amber_headband.webp](../../frontend/assets/images/outfit_amber_headband.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/outfit_aurora_phones_unlocked.webp](../../frontend/assets/images/outfit_aurora_phones_unlocked.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/outfit_cloud_cap_unlocked.webp](../../frontend/assets/images/outfit_cloud_cap_unlocked.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/outfit_moon_collar.webp](../../frontend/assets/images/outfit_moon_collar.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/outfit_moon_pillow.webp](../../frontend/assets/images/outfit_moon_pillow.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/outfit_star_trophy.webp](../../frontend/assets/images/outfit_star_trophy.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/scene_sleep_deep.webp](../../frontend/assets/images/scene_sleep_deep.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/scene_sleep_pillow.webp](../../frontend/assets/images/scene_sleep_pillow.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/workout_rope.webp](../../frontend/assets/images/workout_rope.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/workout_run.webp](../../frontend/assets/images/workout_run.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/assets/images/workout_stretch.webp](../../frontend/assets/images/workout_stretch.webp) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json) | 结构化数据 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024%401x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@1x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20%401x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@2x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20%402x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@3x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20%403x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@1x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29%401x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@2x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29%402x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@3x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29%403x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@1x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40%401x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@2x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40%402x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@3x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40%403x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@2x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60%402x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@3x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60%403x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@1x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76%401x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@2x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76%402x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-83.5x83.5@2x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-83.5x83.5%402x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/Contents.json](../../frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/Contents.json) | 结构化数据 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage.png](../../frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@2x.png](../../frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage%402x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@3x.png](../../frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage%403x.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md](../../frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/.gitignore](../../planning/progress/2026-12-18/app-concept/.gitignore) | 原版 App 概念图集 · 本地导出 ZIP 和临时文件忽略规则。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/night/source/build.py](../../planning/progress/2026-12-18/app-concept/night/source/build.py) | 夜间 App 概念图集 · 离线图集组装脚本。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/night/source/manifest.json](../../planning/progress/2026-12-18/app-concept/night/source/manifest.json) | 夜间 App 概念图集 · 40 张单图的文件名、页面路由和哈希。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/night/source/night.css](../../planning/progress/2026-12-18/app-concept/night/source/night.css) | 夜间 App 概念图集 · 夜间配色与组件样式。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/night/source/night.js](../../planning/progress/2026-12-18/app-concept/night/source/night.js) | 夜间 App 概念图集 · 夜间场景与主题切换。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/night/source/render.py](../../planning/progress/2026-12-18/app-concept/night/source/render.py) | 夜间 App 概念图集 · 夜间图版与单图导出。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/night/夜间模式_四大主页.png](../../planning/progress/2026-12-18/app-concept/night/%E5%A4%9C%E9%97%B4%E6%A8%A1%E5%BC%8F_%E5%9B%9B%E5%A4%A7%E4%B8%BB%E9%A1%B5.png) | 夜间 App 概念图集 · 夜间模式 · 四大主页。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/night/夜间模式_核心界面.png](../../planning/progress/2026-12-18/app-concept/night/%E5%A4%9C%E9%97%B4%E6%A8%A1%E5%BC%8F_%E6%A0%B8%E5%BF%83%E7%95%8C%E9%9D%A2.png) | 夜间 App 概念图集 · 夜间模式 · 核心界面。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/night/煤球App_夜间模式.html](../../planning/progress/2026-12-18/app-concept/night/%E7%85%A4%E7%90%83App_%E5%A4%9C%E9%97%B4%E6%A8%A1%E5%BC%8F.html) | 夜间 App 概念图集 · 煤球App · 夜间模式。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/source/asset-map.json](../../planning/progress/2026-12-18/app-concept/source/asset-map.json) | 原版 App 概念图集 · 素材路径与内容摘要。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/source/band.png](../../planning/progress/2026-12-18/app-concept/source/band.png) | 原版 App 概念图集 · 手环插图。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/source/build.py](../../planning/progress/2026-12-18/app-concept/source/build.py) | 原版 App 概念图集 · 离线图集组装脚本。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/source/export.py](../../planning/progress/2026-12-18/app-concept/source/export.py) | 原版 App 概念图集 · 双端图版和单图导出。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/source/manifest.json](../../planning/progress/2026-12-18/app-concept/source/manifest.json) | 原版 App 概念图集 · 40 张单图的文件名、页面路由和哈希。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/source/pages.css](../../planning/progress/2026-12-18/app-concept/source/pages.css) | 原版 App 概念图集 · 页面专用样式。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/source/screens.js](../../planning/progress/2026-12-18/app-concept/source/screens.js) | 原版 App 概念图集 · 双端概念页内容。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/source/shell.html](../../planning/progress/2026-12-18/app-concept/source/shell.html) | 原版 App 概念图集 · 离线预览容器模板。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/source/ui.css](../../planning/progress/2026-12-18/app-concept/source/ui.css) | 原版 App 概念图集 · 公共界面样式。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/source/ui.js](../../planning/progress/2026-12-18/app-concept/source/ui.js) | 原版 App 概念图集 · 界面组件与绘制逻辑。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/source/viewer.css](../../planning/progress/2026-12-18/app-concept/source/viewer.css) | 原版 App 概念图集 · 图集侧栏与画布样式。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/source/viewer.js](../../planning/progress/2026-12-18/app-concept/source/viewer.js) | 原版 App 概念图集 · 预览导航和交互事件。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/功能建议与接入条件.md](../../planning/progress/2026-12-18/app-concept/%E5%8A%9F%E8%83%BD%E5%BB%BA%E8%AE%AE%E4%B8%8E%E6%8E%A5%E5%85%A5%E6%9D%A1%E4%BB%B6.md) | 原版 App 概念图集 · 账号和手环接入建议。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/煤球App_双端交互图集.html](../../planning/progress/2026-12-18/app-concept/%E7%85%A4%E7%90%83App_%E5%8F%8C%E7%AB%AF%E4%BA%A4%E4%BA%92%E5%9B%BE%E9%9B%86.html) | 原版 App 概念图集 · 煤球App · 双端交互图集。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/煤球App_核心界面.png](../../planning/progress/2026-12-18/app-concept/%E7%85%A4%E7%90%83App_%E6%A0%B8%E5%BF%83%E7%95%8C%E9%9D%A2.png) | 原版 App 概念图集 · 煤球App · 核心界面。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [prototype/build.py](../../prototype/build.py) | 将页面、脚本、样式及资源内嵌到单文件 HTML。 | 2026-12-21 09:17:49 |
| [prototype/css/account.css](../../prototype/css/account.css) | 浏览器原型的登录、授权和账号管理样式，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/css/components.css](../../prototype/css/components.css) | 浏览器原型的通用组件样式，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/css/daily.css](../../prototype/css/daily.css) | 浏览器原型的时段与当天场景样式，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/css/dark.css](../../prototype/css/dark.css) | 浏览器原型的深色外观覆盖样式，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/css/icons.css](../../prototype/css/icons.css) | 浏览器原型的图标绘制和角色头像样式，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/css/light.css](../../prototype/css/light.css) | 浏览器原型的浅色外观覆盖样式，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/css/night.css](../../prototype/css/night.css) | 浏览器原型的助眠总览和播放状态样式，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/css/pages.css](../../prototype/css/pages.css) | 浏览器原型的主页面内容样式，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/css/shell.css](../../prototype/css/shell.css) | 浏览器原型的设备边框和预览外壳样式，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/css/theme.css](../../prototype/css/theme.css) | 浏览器原型的昼夜主题切换样式，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/css/tokens.css](../../prototype/css/tokens.css) | 浏览器原型的配色、间距与字体变量样式，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/css/training.css](../../prototype/css/training.css) | 浏览器原型的运动周历、计时与结果样式，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/css/trends.css](../../prototype/css/trends.css) | 浏览器原型的七天趋势与感受展示样式，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/index.html](../../prototype/index.html) | 加载原型页面框架与 CSS、JS 依赖。 | 2026-12-21 09:17:49 |
| [prototype/js/account.js](../../prototype/js/account.js) | 浏览器原型的登录、授权和账号管理逻辑，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/js/app.js](../../prototype/js/app.js) | 浏览器原型的应用启动、切页与时段预览逻辑，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/js/audio.js](../../prototype/js/audio.js) | 浏览器原型的合成播放与音频进度逻辑，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/js/data.js](../../prototype/js/data.js) | 浏览器原型的运动与装扮等原型数据逻辑，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/js/gallery.js](../../prototype/js/gallery.js) | 浏览器原型的图标与配色预览逻辑，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/js/icons.js](../../prototype/js/icons.js) | 浏览器原型的图标绘制和角色头像逻辑，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/js/journal.js](../../prototype/js/journal.js) | 浏览器原型的晨记与卧床时长计算逻辑，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/js/modals.js](../../prototype/js/modals.js) | 浏览器原型的弹窗交互逻辑，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/js/night.js](../../prototype/js/night.js) | 浏览器原型的助眠总览和播放状态逻辑，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/js/pages.js](../../prototype/js/pages.js) | 浏览器原型的主页面内容逻辑，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/js/state.js](../../prototype/js/state.js) | 浏览器原型的本地状态与模拟同步逻辑，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/js/theme.js](../../prototype/js/theme.js) | 浏览器原型的昼夜主题切换逻辑，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/js/training.js](../../prototype/js/training.js) | 浏览器原型的运动周历、计时与结果逻辑，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/js/trends.js](../../prototype/js/trends.js) | 浏览器原型的七天趋势与感受展示逻辑，仅用于交互演示。 | 2026-12-21 09:17:49 |
| [prototype/start-preview.bat](../../prototype/start-preview.bat) | 本地启动原型预览。 | 2026-12-21 09:17:49 |
| [产品形象ip/motion/scene_sleep_deep.mp4](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/motion/scene_sleep_deep.mp4) | 原始设计 · 熟睡场景循环动效。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_aurora_phones.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_aurora_phones.png) | 原始设计 · 煤球穿戴-猫耳耳机（未解锁，灰白）。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_aurora_phones_unlocked.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_aurora_phones_unlocked.png) | 原始设计 · 煤球穿戴-猫耳耳机（已解锁，紫罗兰与蜜桃粉）。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_cloud_cap.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_cloud_cap.png) | 原始设计 · 煤球穿戴-云朵睡帽（未解锁，灰白）。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_cloud_cap_unlocked.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_cloud_cap_unlocked.png) | 原始设计 · 煤球穿戴-云朵睡帽（已解锁，暮蓝与奶白）。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_master.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_master.png) | 原始设计 · 品牌主形象定稿（启动页/头像/核心展示）。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_mood_greet.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_mood_greet.png) | 原始设计 · 日常情绪-举爪打招呼/首页欢迎。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_mood_happy.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_mood_happy.png) | 原始设计 · 日常情绪-闭眼开心笑/打卡好评。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_mood_victory.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_mood_victory.png) | 原始设计 · 日常情绪-比耶鼓励/连续坚持。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_sleep_drowsy.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_sleep_drowsy.png) | 原始设计 · 睡眠情绪-低头犯困/准备入睡。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_sport_kettlebell.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_sport_kettlebell.png) | 原始设计 · 运动态-壶铃训练（双爪握薄荷绿壶铃）。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_sport_remind.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_sport_remind.png) | 原始设计 · 运动态-叉腰看手表/久坐提醒。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_sport_rope.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_sport_rope.png) | 原始设计 · 运动态-燃脂跳绳/运动进行中。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_sport_strength.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_sport_strength.png) | 原始设计 · 运动态-力量训练（双爪举橙色哑铃）。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_sport_warmup.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_sport_warmup.png) | 原始设计 · 运动态-戴发带热身准备。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_sport_win.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_sport_win.png) | 原始设计 · 运动态-举星奖杯/运动目标达标。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_state_empty.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_state_empty.png) | 原始设计 · 系统态-放大镜/无数据或搜索空状态。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_state_error.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_state_error.png) | 原始设计 · 错误状态形象。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_turnaround_back.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_turnaround_back.png) | 原始设计 · 背面设定。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_turnaround_front.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_turnaround_front.png) | 原始设计 · 正面设定。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/raw_transparent/ip_turnaround_side.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_turnaround_side.png) | 原始设计 · 侧面设定。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/scenes_raw/scene_sleep_deep.jpg](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/scenes_raw/scene_sleep_deep.jpg) | 原始设计 · 助眠场景-趴被窝熟睡配弯月星空（睡眠报告页/深色沉浸头图）。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/scenes_raw/scene_sleep_pillow.jpg](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/scenes_raw/scene_sleep_pillow.jpg) | 原始设计 · 助眠场景-抱发光弯月抱枕（助眠白噪音播放器封面/睡前仪式卡）。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/ui_raw/outfit_amber_headband.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_amber_headband.png) | 原始设计 · 衣橱道具-活力橙运动发带。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/ui_raw/outfit_aurora_phones.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_aurora_phones.png) | 原始设计 · 衣橱道具-猫耳耳机（未解锁，灰白）。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/ui_raw/outfit_aurora_phones_unlocked.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_aurora_phones_unlocked.png) | 原始设计 · 衣橱道具-猫耳耳机（已解锁，紫罗兰与蜜桃粉）。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/ui_raw/outfit_cloud_cap.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_cloud_cap.png) | 原始设计 · 衣橱道具-云朵睡帽（未解锁，灰白）。受保护的设计资产。 | 2026-12-21 09:17:49 |
| [产品形象ip/ui_raw/outfit_cloud_cap_unlocked.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_cloud_cap_unlocked.png) | 原始设计 · 衣橱道具-云朵睡帽（已解锁，暮蓝与奶白）。受保护的设计资产。 | 2026-12-21 09:17:50 |
| [产品形象ip/ui_raw/outfit_moon_collar.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_moon_collar.png) | 原始设计 · 衣橱道具-发光弯月项圈。受保护的设计资产。 | 2026-12-21 09:17:50 |
| [产品形象ip/ui_raw/outfit_moon_pillow.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_moon_pillow.png) | 原始设计 · 衣橱道具-发光弯月抱枕。受保护的设计资产。 | 2026-12-21 09:17:50 |
| [产品形象ip/ui_raw/outfit_star_trophy.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_star_trophy.png) | 原始设计 · 衣橱道具-冠军星光奖杯。受保护的设计资产。 | 2026-12-21 09:17:50 |
| [产品形象ip/ui_raw/workout_rope.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/workout_rope.png) | 原始设计 · 快捷训练-燃脂跳绳煤球。受保护的设计资产。 | 2026-12-21 09:17:50 |
| [产品形象ip/ui_raw/workout_run.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/workout_run.png) | 原始设计 · 快捷训练-户外慢跑煤球。受保护的设计资产。 | 2026-12-21 09:17:50 |
| [产品形象ip/ui_raw/workout_stretch.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/workout_stretch.png) | 原始设计 · 快捷训练-睡前拉伸煤球。受保护的设计资产。 | 2026-12-21 09:17:50 |
| [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) | 图标精修版需求交付原稿，对应 docs 中的 PRD 同步副本。 | 2026-12-21 09:17:50 |
| [图标精修版/PRD_煤球运动睡眠助手_图标精修版.html](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88.html) | 带截图的离线需求阅读版，供设计和产品核对。 | 2026-12-21 09:17:50 |
| [图标精修版/UI视觉交付总览_图标精修版.png](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/UI%E8%A7%86%E8%A7%89%E4%BA%A4%E4%BB%98%E6%80%BB%E8%A7%88_%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88.png) | 对照图标、IP 与页面整体外观。 | 2026-12-21 09:17:50 |
| [图标精修版/煤球图标素材.zip](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/%E7%85%A4%E7%90%83%E5%9B%BE%E6%A0%87%E7%B4%A0%E6%9D%90.zip) | 打包的图标交付文件，供设计查阅。 | 2026-12-21 09:17:50 |
| [图标精修版/煤球运动睡眠助手.html](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B.html) | 由 prototype/build.py 打包的浏览器演示，不能作为真机证据。 | 2026-12-21 09:17:50 |

### 2 业务规则与红线

核对 V1 范围和数据边界

| 文件 | 作用 | 最近修改（北京时间） |
|---|---|---|
| [AGENTS.md](../../AGENTS.md) | 列出资料优先级、保护范围、业务红线和任务完成条件。 | 2026-12-21 09:17:48 |
| [HUMAN-CTO-GUIDE.md](../../HUMAN-CTO-GUIDE.md) | 说明技术负责人需要裁决哪些事项、如何确认合并和发布。 | 2026-12-21 09:17:48 |
| [docs/00-ssot/01-SSOT-TEMPLATE.md](../../docs/00-ssot/01-SSOT-TEMPLATE.md) | 起草单一事实来源的格式参考，不代表当前产品决策。 | 2026-12-21 09:17:48 |
| [docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md](../../docs/00-ssot/01-SSOT-%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B-v1.0.md) | 约束 300 秒门槛、北京时间、身份授权与不做范围。 | 2026-12-21 09:17:48 |
| [docs/README.md](../../docs/README.md) | 从 SSOT 到 PRD、技术、契约与测试。冲突按上级规则处理。 | 2026-12-21 09:17:48 |

### 3 需求变更与裁决

记录新提案和待确认问题

| 文件 | 作用 | 最近修改（北京时间） |
|---|---|---|
| [.ai/templates/ccr-template.md](../../.ai/templates/ccr-template.md) | 记录旧契约、变更理由、影响面、审批人和待确认事项。 | 2026-12-21 09:17:48 |
| [.github/ISSUE_TEMPLATE/contract-change-request.yml](../../.github/ISSUE_TEMPLATE/contract-change-request.yml) | 将共享契约调整提交为可追踪的变更请求。 | 2026-12-21 09:17:48 |
| [docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md](../../docs/01-prd/10-%E5%8F%8C%E7%AB%AFApp%E4%B8%8E%E6%89%8B%E7%8E%AF%E8%BE%B9%E7%95%8C%E4%BA%BA%E5%B7%A5%E8%A3%81%E5%86%B3%E8%A1%A5%E5%85%85-v1.0.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [planning/OPEN_DECISIONS.md](../../planning/OPEN_DECISIONS.md) | 跟踪技术选型与产品待裁决事项。 | 2026-12-21 09:22:30 |
| [planning/ccr/.gitkeep](../../planning/ccr/.gitkeep) | 保证空的变更申请目录进入版本控制。 | 2026-12-21 09:17:49 |
| [planning/ccr/CCR-20261218-APP-01.md](../../planning/ccr/CCR-20261218-APP-01.md) | 双端范围、身份与手环的变更提案，审批结论须核对正式台账。 | 2026-12-21 09:17:49 |
| [planning/ccr/CCR-20261218-APP-03-session-records-contract.md](../../planning/ccr/CCR-20261218-APP-03-session-records-contract.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [planning/ccr/CCR-20261220-APP-09-auth-login-contract.md](../../planning/ccr/CCR-20261220-APP-09-auth-login-contract.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |

### 4 技术选型与契约

定技术边界，列出契约缺口

| 文件 | 作用 | 最近修改（北京时间） |
|---|---|---|
| [backend/app/schemas.py](../../backend/app/schemas.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [docs/02-architecture/01-TECH-BASELINE-TEMPLATE.md](../../docs/02-architecture/01-TECH-BASELINE-TEMPLATE.md) | 撰写架构边界和质量策略的空白参考。 | 2026-12-21 09:17:48 |
| [docs/02-architecture/01-TECH-BASELINE-煤球运动睡眠助手-v1.0.md](../../docs/02-architecture/01-TECH-BASELINE-%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B-v1.0.md) | 约束身份隔离、幂等、版本并发与功能开关。 | 2026-12-21 09:17:48 |
| [docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md](../../docs/03-database/01-SCHEMA-%E4%BC%9A%E8%AF%9D%E4%B8%8E%E6%A0%B8%E5%BF%83%E8%AE%B0%E5%BD%95-v1.0.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [docs/03-database/README.md](../../docs/03-database/README.md) | 说明表结构、迁移和回滚的评审要求。 | 2026-12-21 09:17:48 |
| [docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md](../../docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [docs/04-api/README.md](../../docs/04-api/README.md) | 接口先登记、先审批，字段缺失须提变更。 | 2026-12-21 09:17:48 |
| [docs/04-api/openapi.yaml](../../docs/04-api/openapi.yaml) | 配置 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [docs/08-engineering/README.md](../../docs/08-engineering/README.md) | 预留依赖边界、分支与门禁说明。 | 2026-12-21 09:17:48 |
| [planning/progress/2026-12-18/p1-app/architecture.md](../../planning/progress/2026-12-18/p1-app/architecture.md) | 记录 Flutter、FastAPI、MySQL 的选择依据，版本和容量仍待验证。 | 2026-12-21 09:17:49 |

### 5 拆解任务与排期

主控 AI 核对依赖和阻断

| 文件 | 作用 | 最近修改（北京时间） |
|---|---|---|
| [.ai/templates/task-template.md](../../.ai/templates/task-template.md) | 填入职责、前置、允许和禁止路径、验收用例及回滚。 | 2026-12-21 09:17:48 |
| [.github/ISSUE_TEMPLATE/engineering-task.yml](../../.github/ISSUE_TEMPLATE/engineering-task.yml) | 在 GitHub 中收集工程任务的范围、责任、验收与测试。 | 2026-12-21 09:17:48 |
| [WORK_STATE.md](../../WORK_STATE.md) | IN_PROGRESS（APP-01～04、APP-07、APP-09、APP-11 与 APP-13 已 DONE，后端核心服务全部收口，8/16 完成 50%；APP-08 为 REVIEW 待真机 Q01/C09/C10；APP-05/06 仍卡 GH；APP-10 待 APP-08 真机闭环或人工批准并行开工） | 2026-12-21 09:22:30 |
| [docs/diagram/煤球_AI协作与研发进度.html](../../docs/diagram/%E7%85%A4%E7%90%83_AI%E5%8D%8F%E4%BD%9C%E4%B8%8E%E7%A0%94%E5%8F%91%E8%BF%9B%E5%BA%A6.html) | 上一版 W1 协作岗位和任务依赖图，保留历史展示。 | 2026-12-21 09:17:48 |
| [docs/diagram/煤球_AI协作与研发进度.md](../../docs/diagram/%E7%85%A4%E7%90%83_AI%E5%8D%8F%E4%BD%9C%E4%B8%8E%E7%A0%94%E5%8F%91%E8%BF%9B%E5%BA%A6.md) | 上一版 W1 协作岗位和任务依赖图，保留历史展示。 | 2026-12-21 09:17:48 |
| [docs/diagram/煤球_AI协作与研发进度.png](../../docs/diagram/%E7%85%A4%E7%90%83_AI%E5%8D%8F%E4%BD%9C%E4%B8%8E%E7%A0%94%E5%8F%91%E8%BF%9B%E5%BA%A6.png) | 上一版 W1 协作岗位和任务依赖图，保留历史展示。 | 2026-12-21 09:17:48 |
| [planning/BLOCKED_QUEUE.md](../../planning/BLOCKED_QUEUE.md) | 产品范围、协作模式、开工、环境和设备分别由谁解除。 | 2026-12-21 09:22:29 |
| [planning/DAILY_STATUS_PROMPT.md](../../planning/DAILY_STATUS_PROMPT.md) | 按主台账、阻断队列与 PR / CI 输出进度和待裁决内容。 | 2026-12-21 09:17:49 |
| [planning/ISSUE_CATALOG.csv](../../planning/ISSUE_CATALOG.csv) | 已完成 8 · 受阻 2 · 评审中 1 · 待排期候选 5 | 2026-12-21 09:22:29 |
| [planning/history/.gitkeep](../../planning/history/.gitkeep) | 将状态归档目录保留在 Git 中。 | 2026-12-21 09:17:49 |
| [planning/history/WORK_STATE-2026-12-17-v1.0.md](../../planning/history/WORK_STATE-2026-12-17-v1.0.md) | 保留 W0 初始状态，仅用于追溯，不作为当前授权。 | 2026-12-21 09:17:49 |
| [planning/issues/.gitkeep](../../planning/issues/.gitkeep) | 预留单任务卡目录。实际候选卡在 p1-app/issues.md。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/APP-01/verification.md](../../planning/progress/2026-12-18/APP-01/verification.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/APP-02/verification.md](../../planning/progress/2026-12-18/APP-02/verification.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/APP-03/verification.md](../../planning/progress/2026-12-18/APP-03/verification.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/APP-04/verification.md](../../planning/progress/2026-12-18/APP-04/verification.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/APP-07/verification.md](../../planning/progress/2026-12-18/APP-07/verification.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/canvas-sync/verification.md](../../planning/progress/2026-12-18/canvas-sync/verification.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/p1-app/ISSUE_CATALOG.csv](../../planning/progress/2026-12-18/p1-app/ISSUE_CATALOG.csv) | W0 候选范围和依赖。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) | 索引选型、设备和任务，解释 G0、GD、GW 等阻断条件。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/p1-app/issues.md](../../planning/progress/2026-12-18/p1-app/issues.md) | 各任务负责人、文件边界、验收条件和测试要求。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/wave1/README.md](../../planning/progress/2026-12-18/wave1/README.md) | 列出前三项可并行的文件边界、交接证据、后续依赖和环境缺口。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-19/APP-08/verification.md](../../planning/progress/2026-12-19/APP-08/verification.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-20/APP-08/device-test-sheet.md](../../planning/progress/2026-12-20/APP-08/device-test-sheet.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-20/APP-09/README.md](../../planning/progress/2026-12-20/APP-09/README.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-20/APP-11/README.md](../../planning/progress/2026-12-20/APP-11/README.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-20/gh/signoff-checklist.md](../../planning/progress/2026-12-20/gh/signoff-checklist.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-21/APP-13/README.md](../../planning/progress/2026-12-21/APP-13/README.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |

### 6 人工批准开工

确认范围、岗位和写权限

| 文件 | 作用 | 最近修改（北京时间） |
|---|---|---|
| [.ai/OWNERSHIP.md](../../.ai/OWNERSHIP.md) | 划定共享文件、保护基线与岗位写权限，避免并发互相覆盖。 | 2026-12-21 09:17:48 |
| [.ai/templates/task-start-prompt.md](../../.ai/templates/task-start-prompt.md) | 执行前核对身份、任务编号、依赖、读写边界和验收要求。 | 2026-12-21 09:17:48 |
| [FIRST-PROMPT.md](../../FIRST-PROMPT.md) | 指导主控做 W0 复核和排期，不能用作开发批准。 | 2026-12-21 09:17:48 |
| [START-NEW-PROJECT.md](../../START-NEW-PROJECT.md) | 初始化协作模式和项目资料，区分 LITE 与 FULL。 | 2026-12-21 09:17:48 |
| [WORK_EXECUTION_PROTOCOL.md](../../WORK_EXECUTION_PROTOCOL.md) | 定义 W0 到 W4、任务准入、人工审批、集成与独立发布的约束。 | 2026-12-21 09:17:48 |
| [planning/AI_TEAM_OPERATING_MODEL.md](../../planning/AI_TEAM_OPERATING_MODEL.md) | 定义单任务和专题分支、并行开发、审查与合入后的回归。 | 2026-12-21 09:17:49 |

### 7 隔离开发环境

按任务划分工作树和分支

| 文件 | 作用 | 最近修改（北京时间） |
|---|---|---|
| [.gitignore](../../.gitignore) | 避免本地环境、凭据、日志、构建缓存进入普通提交。 | 2026-12-21 09:17:48 |
| [backend/.gitignore](../../backend/.gitignore) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [frontend/.gitignore](../../frontend/.gitignore) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/.gitignore](../../frontend/android/.gitignore) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/.gitignore](../../frontend/ios/.gitignore) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [scripts/Init-LocalGit.ps1](../../scripts/Init-LocalGit.ps1) | 在尚未初始化时创建本地仓库和初始提交。仅展示功能，不执行脚本。 | 2026-12-21 09:17:49 |
| [scripts/List-Worktrees.ps1](../../scripts/List-Worktrees.ps1) | 列出已存在的工作树，用于核对分支与工作位置。 | 2026-12-21 09:17:49 |
| [scripts/New-TaskWorktree.ps1](../../scripts/New-TaskWorktree.ps1) | 按任务编号、分支类型和指定基线建立隔离开发目录。 | 2026-12-21 09:17:49 |

### 8 AI 岗位执行

按任务卡实现并自测

| 文件 | 作用 | 最近修改（北京时间） |
|---|---|---|
| [.ai/roles/backend.md](../../.ai/roles/backend.md) | 负责服务端边界、账号隔离、幂等和数据一致性。 | 2026-12-21 09:17:48 |
| [.ai/roles/frontend.md](../../.ai/roles/frontend.md) | 负责客户端交互、授权与状态。原角色文档仍有小程序措辞，App 执行看当期任务。 | 2026-12-21 09:17:48 |
| [.ai/roles/qa.md](../../.ai/roles/qa.md) | 负责契约、集成和端到端测试及检查脚本。 | 2026-12-21 09:17:48 |
| [backend/Dockerfile](../../backend/Dockerfile) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/README.md](../../backend/README.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/alembic.ini](../../backend/alembic.ini) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/alembic/env.py](../../backend/alembic/env.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/alembic/script.py.mako](../../backend/alembic/script.py.mako) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/alembic/versions/.gitkeep](../../backend/alembic/versions/.gitkeep) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/alembic/versions/0001_auth_consent_core.py](../../backend/alembic/versions/0001_auth_consent_core.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/alembic/versions/0002_workouts_sleep_sessions.py](../../backend/alembic/versions/0002_workouts_sleep_sessions.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/alembic/versions/0003_journals.py](../../backend/alembic/versions/0003_journals.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/__init__.py](../../backend/app/__init__.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/activity_service.py](../../backend/app/activity_service.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/auth_service.py](../../backend/app/auth_service.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/config.py](../../backend/app/config.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/db.py](../../backend/app/db.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/errors.py](../../backend/app/errors.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/journal_service.py](../../backend/app/journal_service.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/logging_utils.py](../../backend/app/logging_utils.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/main.py](../../backend/app/main.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/models.py](../../backend/app/models.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/ports.py](../../backend/app/ports.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/routes_activity.py](../../backend/app/routes_activity.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/routes_auth.py](../../backend/app/routes_auth.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/routes_journals.py](../../backend/app/routes_journals.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/security.py](../../backend/app/security.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/app/time_utils.py](../../backend/app/time_utils.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/docker-compose.yml](../../backend/docker-compose.yml) | 配置 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/pyproject.toml](../../backend/pyproject.toml) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/uv.lock](../../backend/uv.lock) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [frontend/.metadata](../../frontend/.metadata) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/README.md](../../frontend/README.md) | 文档 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/analysis_options.yaml](../../frontend/analysis_options.yaml) | 配置 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/build.gradle.kts](../../frontend/android/app/build.gradle.kts) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/src/debug/AndroidManifest.xml](../../frontend/android/app/src/debug/AndroidManifest.xml) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/src/main/AndroidManifest.xml](../../frontend/android/app/src/main/AndroidManifest.xml) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/src/main/kotlin/com/mochi/fitsleep/mochi_fit_sleep/MainActivity.kt](../../frontend/android/app/src/main/kotlin/com/mochi/fitsleep/mochi_fit_sleep/MainActivity.kt) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/src/main/kotlin/com/mochi/fitsleep/mochi_fit_sleep/SleepAudioService.kt](../../frontend/android/app/src/main/kotlin/com/mochi/fitsleep/mochi_fit_sleep/SleepAudioService.kt) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/src/main/res/drawable-v21/launch_background.xml](../../frontend/android/app/src/main/res/drawable-v21/launch_background.xml) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/src/main/res/drawable/launch_background.xml](../../frontend/android/app/src/main/res/drawable/launch_background.xml) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/src/main/res/mipmap-hdpi/ic_launcher.png](../../frontend/android/app/src/main/res/mipmap-hdpi/ic_launcher.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/src/main/res/mipmap-mdpi/ic_launcher.png](../../frontend/android/app/src/main/res/mipmap-mdpi/ic_launcher.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/src/main/res/mipmap-xhdpi/ic_launcher.png](../../frontend/android/app/src/main/res/mipmap-xhdpi/ic_launcher.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png](../../frontend/android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png](../../frontend/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png) | 图片 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/src/main/res/values-night/styles.xml](../../frontend/android/app/src/main/res/values-night/styles.xml) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/src/main/res/values/styles.xml](../../frontend/android/app/src/main/res/values/styles.xml) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/app/src/profile/AndroidManifest.xml](../../frontend/android/app/src/profile/AndroidManifest.xml) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/build.gradle.kts](../../frontend/android/build.gradle.kts) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/gradle.properties](../../frontend/android/gradle.properties) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/gradle/wrapper/gradle-wrapper.properties](../../frontend/android/gradle/wrapper/gradle-wrapper.properties) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/android/settings.gradle.kts](../../frontend/android/settings.gradle.kts) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/docker/Dockerfile.builder](../../frontend/docker/Dockerfile.builder) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/docker/gradle-init-mirrors.gradle](../../frontend/docker/gradle-init-mirrors.gradle) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Flutter/AppFrameworkInfo.plist](../../frontend/ios/Flutter/AppFrameworkInfo.plist) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Flutter/Debug.xcconfig](../../frontend/ios/Flutter/Debug.xcconfig) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner.xcodeproj/project.pbxproj](../../frontend/ios/Runner.xcodeproj/project.pbxproj) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner.xcodeproj/project.xcworkspace/contents.xcworkspacedata](../../frontend/ios/Runner.xcodeproj/project.xcworkspace/contents.xcworkspacedata) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist](../../frontend/ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings](../../frontend/ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme](../../frontend/ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner.xcworkspace/contents.xcworkspacedata](../../frontend/ios/Runner.xcworkspace/contents.xcworkspacedata) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist](../../frontend/ios/Runner.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings](../../frontend/ios/Runner.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/AppDelegate.swift](../../frontend/ios/Runner/AppDelegate.swift) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Base.lproj/LaunchScreen.storyboard](../../frontend/ios/Runner/Base.lproj/LaunchScreen.storyboard) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Base.lproj/Main.storyboard](../../frontend/ios/Runner/Base.lproj/Main.storyboard) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Info.plist](../../frontend/ios/Runner/Info.plist) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/Runner-Bridging-Header.h](../../frontend/ios/Runner/Runner-Bridging-Header.h) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/Runner/SceneDelegate.swift](../../frontend/ios/Runner/SceneDelegate.swift) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/ios/RunnerTests/RunnerTests.swift](../../frontend/ios/RunnerTests/RunnerTests.swift) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/app/mochi_app.dart](../../frontend/lib/app/mochi_app.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/core/audio/sleep_audio_controller.dart](../../frontend/lib/core/audio/sleep_audio_controller.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/core/audio/sleep_audio_engine.dart](../../frontend/lib/core/audio/sleep_audio_engine.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/core/audio/sleep_audio_models.dart](../../frontend/lib/core/audio/sleep_audio_models.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/core/session/session_auth_state.dart](../../frontend/lib/core/session/session_auth_state.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/core/storage/local_kv_store.dart](../../frontend/lib/core/storage/local_kv_store.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/core/theme/mochi_theme.dart](../../frontend/lib/core/theme/mochi_theme.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/core/theme/theme_controller.dart](../../frontend/lib/core/theme/theme_controller.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/core/time/beijing_clock.dart](../../frontend/lib/core/time/beijing_clock.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/core/widgets/mochi_asset_image.dart](../../frontend/lib/core/widgets/mochi_asset_image.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/core/widgets/mochi_floating_tabbar.dart](../../frontend/lib/core/widgets/mochi_floating_tabbar.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/core/widgets/mochi_icons.dart](../../frontend/lib/core/widgets/mochi_icons.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/core/widgets/mochi_surfaces.dart](../../frontend/lib/core/widgets/mochi_surfaces.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/features/home/home_controller.dart](../../frontend/lib/features/home/home_controller.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/features/home/home_page.dart](../../frontend/lib/features/home/home_page.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/features/home/home_slot_resolver.dart](../../frontend/lib/features/home/home_slot_resolver.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/features/profile/profile_page.dart](../../frontend/lib/features/profile/profile_page.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/features/sleep/sleep_overview_page.dart](../../frontend/lib/features/sleep/sleep_overview_page.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/features/sleep/sleep_player_page.dart](../../frontend/lib/features/sleep/sleep_player_page.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/features/sleep/sleep_report_preview_page.dart](../../frontend/lib/features/sleep/sleep_report_preview_page.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/features/sport/sport_page.dart](../../frontend/lib/features/sport/sport_page.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/features/theme/theme_mode_sheet.dart](../../frontend/lib/features/theme/theme_mode_sheet.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/features/wardrobe/wardrobe_preview_page.dart](../../frontend/lib/features/wardrobe/wardrobe_preview_page.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/features/workout/sport_timer_page.dart](../../frontend/lib/features/workout/sport_timer_page.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/features/workout/workout_controller.dart](../../frontend/lib/features/workout/workout_controller.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/features/workout/workout_models.dart](../../frontend/lib/features/workout/workout_models.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/lib/main.dart](../../frontend/lib/main.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/pubspec.lock](../../frontend/pubspec.lock) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/pubspec.yaml](../../frontend/pubspec.yaml) | 配置 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |

### 9 测试与证据归档

区分模拟、联调和真机

| 文件 | 作用 | 最近修改（北京时间） |
|---|---|---|
| [.github/ISSUE_TEMPLATE/qa-task.yml](../../.github/ISSUE_TEMPLATE/qa-task.yml) | 登记测试、契约、并发或故障注入任务。 | 2026-12-21 09:17:48 |
| [backend/tests/__init__.py](../../backend/tests/__init__.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/tests/conftest.py](../../backend/tests/conftest.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/tests/test_activity_wardrobe_app11.py](../../backend/tests/test_activity_wardrobe_app11.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/tests/test_app_scaffold.py](../../backend/tests/test_app_scaffold.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/tests/test_auth_consent_app09.py](../../backend/tests/test_auth_consent_app09.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [backend/tests/test_journals_review_app13.py](../../backend/tests/test_journals_review_app13.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [docs/07-testing/README.md](../../docs/07-testing/README.md) | 区分离线模拟、真实联调与真机结果，规定关键链路的证据归档。 | 2026-12-21 09:17:48 |
| [e2e/gates/check_architecture_and_isolation.py](../../e2e/gates/check_architecture_and_isolation.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:48 |
| [e2e/gates/policy.json](../../e2e/gates/policy.json) | 结构化数据 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [e2e/gates/test_gates.py](../../e2e/gates/test_gates.py) | Python 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/test/beijing_clock_and_home_slot_test.dart](../../frontend/test/beijing_clock_and_home_slot_test.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/test/helpers/fake_clock.dart](../../frontend/test/helpers/fake_clock.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/test/helpers/fake_sleep_audio_engine.dart](../../frontend/test/helpers/fake_sleep_audio_engine.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/test/sleep_audio_controller_test.dart](../../frontend/test/sleep_audio_controller_test.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/test/sleep_audio_widget_test.dart](../../frontend/test/sleep_audio_widget_test.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/test/theme_controller_test.dart](../../frontend/test/theme_controller_test.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/test/widget_test.dart](../../frontend/test/widget_test.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [frontend/test/workout_controller_test.dart](../../frontend/test/workout_controller_test.dart) | Dart 模块 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/E2E-REPORT.md) | 原版 App 概念图集 · 验证记录与复现命令。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md](../../planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md) | 原版 App 概念图集 · 视觉对照与页面导航。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md) | 夜间 App 概念图集 · 验证记录与复现命令。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/night/screenshots/Android_A_夜间登录与手环.png](../../planning/progress/2026-12-18/app-concept/night/screenshots/Android_A_%E5%A4%9C%E9%97%B4%E7%99%BB%E5%BD%95%E4%B8%8E%E6%89%8B%E7%8E%AF.png) | 夜间 App 概念图集 · Android · A · 夜间登录与手环。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/night/screenshots/Android_B_夜间运动与生活.png](../../planning/progress/2026-12-18/app-concept/night/screenshots/Android_B_%E5%A4%9C%E9%97%B4%E8%BF%90%E5%8A%A8%E4%B8%8E%E7%94%9F%E6%B4%BB.png) | 夜间 App 概念图集 · Android · B · 夜间运动与生活。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/night/screenshots/iOS_A_夜间登录与手环.png](../../planning/progress/2026-12-18/app-concept/night/screenshots/iOS_A_%E5%A4%9C%E9%97%B4%E7%99%BB%E5%BD%95%E4%B8%8E%E6%89%8B%E7%8E%AF.png) | 夜间 App 概念图集 · iOS · A · 夜间登录与手环。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/night/screenshots/iOS_B_夜间运动与生活.png](../../planning/progress/2026-12-18/app-concept/night/screenshots/iOS_B_%E5%A4%9C%E9%97%B4%E8%BF%90%E5%8A%A8%E4%B8%8E%E7%94%9F%E6%B4%BB.png) | 夜间 App 概念图集 · iOS · B · 夜间运动与生活。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/night/source/test_night.py](../../planning/progress/2026-12-18/app-concept/night/source/test_night.py) | 夜间 App 概念图集 · 夜间布局与主题切换测试。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/screenshots/Android_A_登录与手环.png](../../planning/progress/2026-12-18/app-concept/screenshots/Android_A_%E7%99%BB%E5%BD%95%E4%B8%8E%E6%89%8B%E7%8E%AF.png) | 原版 App 概念图集 · Android · A · 登录与手环。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/screenshots/Android_B_运动与生活.png](../../planning/progress/2026-12-18/app-concept/screenshots/Android_B_%E8%BF%90%E5%8A%A8%E4%B8%8E%E7%94%9F%E6%B4%BB.png) | 原版 App 概念图集 · Android · B · 运动与生活。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/screenshots/iOS_A_登录与手环.png](../../planning/progress/2026-12-18/app-concept/screenshots/iOS_A_%E7%99%BB%E5%BD%95%E4%B8%8E%E6%89%8B%E7%8E%AF.png) | 原版 App 概念图集 · iOS · A · 登录与手环。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/screenshots/iOS_B_运动与生活.png](../../planning/progress/2026-12-18/app-concept/screenshots/iOS_B_%E8%BF%90%E5%8A%A8%E4%B8%8E%E7%94%9F%E6%B4%BB.png) | 原版 App 概念图集 · iOS · B · 运动与生活。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/app-concept/source/verify.py](../../planning/progress/2026-12-18/app-concept/source/verify.py) | 原版 App 概念图集 · 原版素材、图版与交互校验。用于设计评审，不能证明原生端通过验收。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/p1-app/device-matrix.csv](../../planning/progress/2026-12-18/p1-app/device-matrix.csv) | 三款设备 × 两个平台。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/p1-app/verification.md](../../planning/progress/2026-12-18/p1-app/verification.md) | 记录离线测试命令、已通过内容和未验证范围。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/p1-app/verify.py](../../planning/progress/2026-12-18/p1-app/verify.py) | 核对编号、依赖无环、PRD 用例覆盖、设备矩阵和合成心率包。 | 2026-12-21 09:17:49 |
| [planning/progress/2026-12-18/p1-app/wearables.md](../../planning/progress/2026-12-18/p1-app/wearables.md) | 三款设备的官方依据、心率与能量限制和真机步骤。 | 2026-12-21 09:17:49 |
| [planning/progress/README.md](../../planning/progress/README.md) | 按日期和专题组织 E2E 报告、视觉复核与截图。 | 2026-12-21 09:17:49 |

### 10 提交 PR 与审查

按模板交付，独立 AI 复核

| 文件 | 作用 | 最近修改（北京时间） |
|---|---|---|
| [.ai/templates/reviewer-prompt.md](../../.ai/templates/reviewer-prompt.md) | 核对越界、契约、测试真实性、权限与并发风险，提出审查意见。 | 2026-12-21 09:17:48 |
| [.github/CODEOWNERS](../../.github/CODEOWNERS) | 为仓库和受保护目录声明审核人，不代表已经批准合入。 | 2026-12-21 09:17:48 |
| [.github/PULL_REQUEST_TEMPLATE.md](../../.github/PULL_REQUEST_TEMPLATE.md) | 关联任务，列出范围、模块、测试结果、风险和回滚。 | 2026-12-21 09:17:48 |

### 11 持续集成 CI

按分支和事件运行检查

| 文件 | 作用 | 最近修改（北京时间） |
|---|---|---|
| [.github/workflows/ci.yml](../../.github/workflows/ci.yml) | 定义触发条件、检查作业和依赖。启用情况见持续集成视图。 | 2026-12-21 09:17:48 |

### 12 合入后复核

回归测试并更新下一批计划

| 文件 | 作用 | 最近修改（北京时间） |
|---|---|---|
| [docs/09-deployment/README.md](../../docs/09-deployment/README.md) | 说明上线前应补齐的部署、回滚和应急手册。 | 2026-12-21 09:17:48 |
| [frontend/ios/Flutter/Release.xcconfig](../../frontend/ios/Flutter/Release.xcconfig) | 文件 · 按路径自动归类，具体用途以源文件为准。 | 2026-12-21 09:17:49 |
| [scripts/Remove-TaskWorktree.ps1](../../scripts/Remove-TaskWorktree.ps1) | 完成交接后移除已指定工作树并尝试删除已合并分支。画布不会执行。 | 2026-12-21 09:17:49 |

## 直接关联

按有依据的文件对去重，共 333 条。用途分类不等于运行时依赖。

| 来源 | 关系 | 目标 | 证据 |
|---|---|---|---|
| assets/ip/manifest.json | 读取素材清单 | prototype/build.py | [prototype/build.py](../../prototype/build.py) L19 |
| assets/motion/manifest.json | 读取素材清单 | prototype/build.py | [prototype/build.py](../../prototype/build.py) L19 |
| assets/scenes/manifest.json | 读取素材清单 | prototype/build.py | [prototype/build.py](../../prototype/build.py) L19 |
| assets/ui/manifest.json | 读取素材清单 | prototype/build.py | [prototype/build.py](../../prototype/build.py) L19 |
| planning/progress/2026-12-18/app-concept/night/source/render.py | 导出图版 | planning/progress/2026-12-18/app-concept/night/screenshots/Android_A_夜间登录与手环.png | [planning/progress/2026-12-18/app-concept/night/source/render.py](../../planning/progress/2026-12-18/app-concept/night/source/render.py) L24 |
| planning/progress/2026-12-18/app-concept/night/source/render.py | 导出图版 | planning/progress/2026-12-18/app-concept/night/screenshots/Android_B_夜间运动与生活.png | [planning/progress/2026-12-18/app-concept/night/source/render.py](../../planning/progress/2026-12-18/app-concept/night/source/render.py) L24 |
| planning/progress/2026-12-18/app-concept/night/source/render.py | 导出图版 | planning/progress/2026-12-18/app-concept/night/screenshots/iOS_A_夜间登录与手环.png | [planning/progress/2026-12-18/app-concept/night/source/render.py](../../planning/progress/2026-12-18/app-concept/night/source/render.py) L24 |
| planning/progress/2026-12-18/app-concept/night/source/render.py | 导出图版 | planning/progress/2026-12-18/app-concept/night/screenshots/iOS_B_夜间运动与生活.png | [planning/progress/2026-12-18/app-concept/night/source/render.py](../../planning/progress/2026-12-18/app-concept/night/source/render.py) L24 |
| planning/progress/2026-12-18/app-concept/night/source/render.py | 导出图版 | planning/progress/2026-12-18/app-concept/night/夜间模式_四大主页.png | [planning/progress/2026-12-18/app-concept/night/source/render.py](../../planning/progress/2026-12-18/app-concept/night/source/render.py) L24 |
| planning/progress/2026-12-18/app-concept/night/source/render.py | 导出图版 | planning/progress/2026-12-18/app-concept/night/夜间模式_核心界面.png | [planning/progress/2026-12-18/app-concept/night/source/render.py](../../planning/progress/2026-12-18/app-concept/night/source/render.py) L24 |
| planning/progress/2026-12-18/app-concept/source/export.py | 导出图版 | planning/progress/2026-12-18/app-concept/screenshots/Android_A_登录与手环.png | [planning/progress/2026-12-18/app-concept/source/export.py](../../planning/progress/2026-12-18/app-concept/source/export.py) L27 |
| planning/progress/2026-12-18/app-concept/source/export.py | 导出图版 | planning/progress/2026-12-18/app-concept/screenshots/Android_B_运动与生活.png | [planning/progress/2026-12-18/app-concept/source/export.py](../../planning/progress/2026-12-18/app-concept/source/export.py) L27 |
| planning/progress/2026-12-18/app-concept/source/export.py | 导出图版 | planning/progress/2026-12-18/app-concept/screenshots/iOS_A_登录与手环.png | [planning/progress/2026-12-18/app-concept/source/export.py](../../planning/progress/2026-12-18/app-concept/source/export.py) L27 |
| planning/progress/2026-12-18/app-concept/source/export.py | 导出图版 | planning/progress/2026-12-18/app-concept/screenshots/iOS_B_运动与生活.png | [planning/progress/2026-12-18/app-concept/source/export.py](../../planning/progress/2026-12-18/app-concept/source/export.py) L27 |
| planning/progress/2026-12-18/app-concept/source/export.py | 导出图版 | planning/progress/2026-12-18/app-concept/煤球App_核心界面.png | [planning/progress/2026-12-18/app-concept/source/export.py](../../planning/progress/2026-12-18/app-concept/source/export.py) L27 |
| AGENTS.md | 权威资料 | docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md | [AGENTS.md](../../AGENTS.md) L5 |
| AGENTS.md | 权威资料 | docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md | [AGENTS.md](../../AGENTS.md) L5 |
| AGENTS.md | 权威资料 | docs/02-architecture/01-TECH-BASELINE-煤球运动睡眠助手-v1.0.md | [AGENTS.md](../../AGENTS.md) L5 |
| WORK_STATE.md | 开工前读取 | .ai/templates/task-start-prompt.md | [.ai/templates/task-start-prompt.md](../../.ai/templates/task-start-prompt.md) L6 |
| AGENTS.md | 开工前读取 | .ai/templates/task-start-prompt.md | [.ai/templates/task-start-prompt.md](../../.ai/templates/task-start-prompt.md) L5 |
| .ai/OWNERSHIP.md | 开工前读取 | .ai/templates/task-start-prompt.md | [.ai/templates/task-start-prompt.md](../../.ai/templates/task-start-prompt.md) L7 |
| .ai/roles/frontend.md | 选用岗位 | .ai/templates/task-start-prompt.md | [.ai/templates/task-start-prompt.md](../../.ai/templates/task-start-prompt.md) L1 |
| .ai/roles/backend.md | 选用岗位 | .ai/templates/task-start-prompt.md | [.ai/templates/task-start-prompt.md](../../.ai/templates/task-start-prompt.md) L1 |
| .ai/roles/qa.md | 选用岗位 | .ai/templates/task-start-prompt.md | [.ai/templates/task-start-prompt.md](../../.ai/templates/task-start-prompt.md) L1 |
| planning/ISSUE_CATALOG.csv | 离线校验 | planning/progress/2026-12-18/p1-app/verify.py | [planning/progress/2026-12-18/p1-app/verify.py](../../planning/progress/2026-12-18/p1-app/verify.py) L52 |
| planning/progress/2026-12-18/p1-app/ISSUE_CATALOG.csv | 离线校验 | planning/progress/2026-12-18/p1-app/verify.py | [planning/progress/2026-12-18/p1-app/verify.py](../../planning/progress/2026-12-18/p1-app/verify.py) L52 |
| planning/progress/2026-12-18/p1-app/issues.md | 离线校验 | planning/progress/2026-12-18/p1-app/verify.py | [planning/progress/2026-12-18/p1-app/verify.py](../../planning/progress/2026-12-18/p1-app/verify.py) L71 |
| planning/progress/2026-12-18/p1-app/device-matrix.csv | 离线校验 | planning/progress/2026-12-18/p1-app/verify.py | [planning/progress/2026-12-18/p1-app/verify.py](../../planning/progress/2026-12-18/p1-app/verify.py) L100 |
| docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md | 离线校验 | planning/progress/2026-12-18/p1-app/verify.py | [planning/progress/2026-12-18/p1-app/verify.py](../../planning/progress/2026-12-18/p1-app/verify.py) L90 |
| planning/progress/2026-12-18/app-concept/source/ui.css | 组装输入 | planning/progress/2026-12-18/app-concept/source/build.py | [planning/progress/2026-12-18/app-concept/source/build.py](../../planning/progress/2026-12-18/app-concept/source/build.py) L20 |
| planning/progress/2026-12-18/app-concept/source/pages.css | 组装输入 | planning/progress/2026-12-18/app-concept/source/build.py | [planning/progress/2026-12-18/app-concept/source/build.py](../../planning/progress/2026-12-18/app-concept/source/build.py) L20 |
| planning/progress/2026-12-18/app-concept/source/ui.js | 组装输入 | planning/progress/2026-12-18/app-concept/source/build.py | [planning/progress/2026-12-18/app-concept/source/build.py](../../planning/progress/2026-12-18/app-concept/source/build.py) L19 |
| planning/progress/2026-12-18/app-concept/source/viewer.js | 组装输入 | planning/progress/2026-12-18/app-concept/source/build.py | [planning/progress/2026-12-18/app-concept/source/build.py](../../planning/progress/2026-12-18/app-concept/source/build.py) L19 |
| planning/progress/2026-12-18/app-concept/source/screens.js | 组装输入 | planning/progress/2026-12-18/app-concept/source/build.py | [planning/progress/2026-12-18/app-concept/source/build.py](../../planning/progress/2026-12-18/app-concept/source/build.py) L19 |
| planning/progress/2026-12-18/app-concept/source/viewer.css | 组装输入 | planning/progress/2026-12-18/app-concept/source/build.py | [planning/progress/2026-12-18/app-concept/source/build.py](../../planning/progress/2026-12-18/app-concept/source/build.py) L20 |
| planning/progress/2026-12-18/app-concept/source/shell.html | 组装输入 | planning/progress/2026-12-18/app-concept/source/build.py | [planning/progress/2026-12-18/app-concept/source/build.py](../../planning/progress/2026-12-18/app-concept/source/build.py) L20 |
| planning/progress/2026-12-18/app-concept/source/band.png | 组装输入 | planning/progress/2026-12-18/app-concept/source/build.py | [planning/progress/2026-12-18/app-concept/source/build.py](../../planning/progress/2026-12-18/app-concept/source/build.py) L15 |
| prototype/index.html | 组装输入 | prototype/build.py | [prototype/build.py](../../prototype/build.py) L30 |
| prototype/build.py | 打包输出 | 图标精修版/煤球运动睡眠助手.html | [prototype/build.py](../../prototype/build.py) L10 |
| planning/progress/2026-12-18/app-concept/source/build.py | 生成图集 | planning/progress/2026-12-18/app-concept/煤球App_双端交互图集.html | [planning/progress/2026-12-18/app-concept/source/build.py](../../planning/progress/2026-12-18/app-concept/source/build.py) L22 |
| planning/progress/2026-12-18/app-concept/煤球App_双端交互图集.html | 夜间版输入 | planning/progress/2026-12-18/app-concept/night/source/build.py | [planning/progress/2026-12-18/app-concept/night/source/build.py](../../planning/progress/2026-12-18/app-concept/night/source/build.py) L12 |
| planning/progress/2026-12-18/app-concept/night/source/build.py | 生成夜间图集 | planning/progress/2026-12-18/app-concept/night/煤球App_夜间模式.html | [planning/progress/2026-12-18/app-concept/night/source/build.py](../../planning/progress/2026-12-18/app-concept/night/source/build.py) L7 |
| planning/progress/2026-12-18/app-concept/night/source/night.css | 样式输入 | planning/progress/2026-12-18/app-concept/night/source/build.py | [planning/progress/2026-12-18/app-concept/night/source/build.py](../../planning/progress/2026-12-18/app-concept/night/source/build.py) L16 |
| planning/progress/2026-12-18/app-concept/night/source/night.js | 脚本输入 | planning/progress/2026-12-18/app-concept/night/source/build.py | [planning/progress/2026-12-18/app-concept/night/source/build.py](../../planning/progress/2026-12-18/app-concept/night/source/build.py) L17 |
| .agents/skills/ai-ip-to-ui-pipeline/SKILL.md | 文档引用 | .agents/skills/ai-ip-to-ui-pipeline/references/prompt_templates.md | [.agents/skills/ai-ip-to-ui-pipeline/SKILL.md](../../.agents/skills/ai-ip-to-ui-pipeline/SKILL.md) L95 |
| .agents/skills/ai-ip-to-ui-pipeline/SKILL.md | 文档引用 | .agents/skills/ai-ip-to-ui-pipeline/scripts/qa_contact_sheet.py | [.agents/skills/ai-ip-to-ui-pipeline/SKILL.md](../../.agents/skills/ai-ip-to-ui-pipeline/SKILL.md) L64 |
| .agents/skills/ai-ip-to-ui-pipeline/SKILL.md | 文档引用 | .agents/skills/ai-ip-to-ui-pipeline/scripts/optimize_miniprogram_assets.py | [.agents/skills/ai-ip-to-ui-pipeline/SKILL.md](../../.agents/skills/ai-ip-to-ui-pipeline/SKILL.md) L65 |
| .agents/skills/ai-ip-to-ui-pipeline/SKILL.md | 文档引用 | .agents/skills/ai-ip-to-ui-pipeline/scripts/build_ui_showcase.py | [.agents/skills/ai-ip-to-ui-pipeline/SKILL.md](../../.agents/skills/ai-ip-to-ui-pipeline/SKILL.md) L92 |
| AGENTS.md | 治理文件检查 | .github/workflows/ci.yml | [.github/workflows/ci.yml](../../.github/workflows/ci.yml) L77 |
| WORK_STATE.md | 治理文件检查 | .github/workflows/ci.yml | [.github/workflows/ci.yml](../../.github/workflows/ci.yml) L77 |
| WORK_EXECUTION_PROTOCOL.md | 治理文件检查 | .github/workflows/ci.yml | [.github/workflows/ci.yml](../../.github/workflows/ci.yml) L77 |
| .ai/OWNERSHIP.md | 治理文件检查 | .github/workflows/ci.yml | [.github/workflows/ci.yml](../../.github/workflows/ci.yml) L77 |
| AGENTS.md | 文档引用 | docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | [AGENTS.md](../../AGENTS.md) L66 |
| README.md | 文档引用 | 图标精修版/煤球运动睡眠助手.html | [README.md](../../README.md) L7 |
| README.md | 文档引用 | 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | [README.md](../../README.md) L8 |
| README.md | 文档引用 | 图标精修版/PRD_煤球运动睡眠助手_图标精修版.html | [README.md](../../README.md) L8 |
| README.md | 文档引用 | 图标精修版/UI视觉交付总览_图标精修版.png | [README.md](../../README.md) L9 |
| README.md | 文档引用 | WORK_STATE.md | [README.md](../../README.md) L16 |
| README.md | 文档引用 | AGENTS.md | [README.md](../../README.md) L17 |
| README.md | 文档引用 | WORK_EXECUTION_PROTOCOL.md | [README.md](../../README.md) L18 |
| README.md | 文档引用 | HUMAN-CTO-GUIDE.md | [README.md](../../README.md) L19 |
| README.md | 文档引用 | planning/AI_TEAM_OPERATING_MODEL.md | [README.md](../../README.md) L20 |
| README.md | 文档引用 | docs/README.md | [README.md](../../README.md) L21 |
| README.md | 文档引用 | START-NEW-PROJECT.md | [README.md](../../README.md) L22 |
| README.md | 文档引用 | FIRST-PROMPT.md | [README.md](../../README.md) L26 |
| START-NEW-PROJECT.md | 文档引用 | AGENTS.md | [START-NEW-PROJECT.md](../../START-NEW-PROJECT.md) L34 |
| START-NEW-PROJECT.md | 文档引用 | WORK_STATE.md | [START-NEW-PROJECT.md](../../START-NEW-PROJECT.md) L47 |
| START-NEW-PROJECT.md | 文档引用 | FIRST-PROMPT.md | [START-NEW-PROJECT.md](../../START-NEW-PROJECT.md) L48 |
| WORK_STATE.md | 文档引用 | planning/history/WORK_STATE-2026-12-17-v1.0.md | [WORK_STATE.md](../../WORK_STATE.md) L3 |
| WORK_STATE.md | 文档引用 | WORK_EXECUTION_PROTOCOL.md | [WORK_STATE.md](../../WORK_STATE.md) L3 |
| WORK_STATE.md | 文档引用 | planning/progress/2026-12-18/wave1/README.md | [WORK_STATE.md](../../WORK_STATE.md) L3 |
| WORK_STATE.md | 文档引用 | docs/01-prd/README.md | [WORK_STATE.md](../../WORK_STATE.md) L17 |
| WORK_STATE.md | 文档引用 | docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | [WORK_STATE.md](../../WORK_STATE.md) L17 |
| WORK_STATE.md | 文档引用 | docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md | [WORK_STATE.md](../../WORK_STATE.md) L17 |
| WORK_STATE.md | 文档引用 | AGENTS.md | [WORK_STATE.md](../../WORK_STATE.md) L17 |
| WORK_STATE.md | 文档引用 | planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md | [WORK_STATE.md](../../WORK_STATE.md) L17 |
| WORK_STATE.md | 文档引用 | planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md | [WORK_STATE.md](../../WORK_STATE.md) L17 |
| WORK_STATE.md | 文档引用 | planning/OPEN_DECISIONS.md | [WORK_STATE.md](../../WORK_STATE.md) L18 |
| WORK_STATE.md | 文档引用 | planning/ISSUE_CATALOG.csv | [WORK_STATE.md](../../WORK_STATE.md) L19 |
| WORK_STATE.md | 文档引用 | planning/progress/2026-12-18/p1-app/issues.md | [WORK_STATE.md](../../WORK_STATE.md) L19 |
| WORK_STATE.md | 文档引用 | docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md | [WORK_STATE.md](../../WORK_STATE.md) L24 |
| WORK_STATE.md | 文档引用 | docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md | [WORK_STATE.md](../../WORK_STATE.md) L24 |
| WORK_STATE.md | 文档引用 | docs/04-api/openapi.yaml | [WORK_STATE.md](../../WORK_STATE.md) L24 |
| WORK_STATE.md | 文档引用 | planning/ccr/CCR-20261220-APP-09-auth-login-contract.md | [WORK_STATE.md](../../WORK_STATE.md) L29 |
| WORK_STATE.md | 文档引用 | planning/progress/2026-12-20/APP-11/README.md | [WORK_STATE.md](../../WORK_STATE.md) L30 |
| WORK_STATE.md | 文档引用 | planning/progress/2026-12-21/APP-13/README.md | [WORK_STATE.md](../../WORK_STATE.md) L31 |
| assets/ip/ip_master.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L7 |
| 产品形象ip/raw_transparent/ip_master.png | 素材映射 | assets/ip/ip_master.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L6 |
| assets/ip/ip_sleep_drowsy.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L15 |
| 产品形象ip/raw_transparent/ip_sleep_drowsy.png | 素材映射 | assets/ip/ip_sleep_drowsy.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L14 |
| assets/ip/ip_mood_greet.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L23 |
| 产品形象ip/raw_transparent/ip_mood_greet.png | 素材映射 | assets/ip/ip_mood_greet.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L22 |
| assets/ip/ip_mood_happy.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L31 |
| 产品形象ip/raw_transparent/ip_mood_happy.png | 素材映射 | assets/ip/ip_mood_happy.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L30 |
| assets/ip/ip_mood_victory.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L39 |
| 产品形象ip/raw_transparent/ip_mood_victory.png | 素材映射 | assets/ip/ip_mood_victory.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L38 |
| assets/ip/ip_sport_warmup.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L47 |
| 产品形象ip/raw_transparent/ip_sport_warmup.png | 素材映射 | assets/ip/ip_sport_warmup.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L46 |
| assets/ip/ip_sport_rope.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L55 |
| 产品形象ip/raw_transparent/ip_sport_rope.png | 素材映射 | assets/ip/ip_sport_rope.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L54 |
| assets/ip/ip_sport_strength.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L63 |
| 产品形象ip/raw_transparent/ip_sport_strength.png | 素材映射 | assets/ip/ip_sport_strength.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L62 |
| assets/ip/ip_sport_kettlebell.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L71 |
| 产品形象ip/raw_transparent/ip_sport_kettlebell.png | 素材映射 | assets/ip/ip_sport_kettlebell.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L70 |
| assets/ip/ip_sport_win.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L79 |
| 产品形象ip/raw_transparent/ip_sport_win.png | 素材映射 | assets/ip/ip_sport_win.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L78 |
| assets/ip/ip_sport_remind.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L87 |
| 产品形象ip/raw_transparent/ip_sport_remind.png | 素材映射 | assets/ip/ip_sport_remind.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L86 |
| assets/ip/ip_state_empty.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L95 |
| 产品形象ip/raw_transparent/ip_state_empty.png | 素材映射 | assets/ip/ip_state_empty.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L94 |
| assets/ip/ip_cloud_cap.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L103 |
| 产品形象ip/raw_transparent/ip_cloud_cap.png | 素材映射 | assets/ip/ip_cloud_cap.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L102 |
| assets/ip/ip_aurora_phones.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L111 |
| 产品形象ip/raw_transparent/ip_aurora_phones.png | 素材映射 | assets/ip/ip_aurora_phones.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L110 |
| assets/ip/ip_cloud_cap_unlocked.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L119 |
| 产品形象ip/raw_transparent/ip_cloud_cap_unlocked.png | 素材映射 | assets/ip/ip_cloud_cap_unlocked.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L118 |
| assets/ip/ip_aurora_phones_unlocked.webp | 索引登记 | assets/ip/manifest.json | [assets/ip/manifest.json](../../assets/ip/manifest.json) L127 |
| 产品形象ip/raw_transparent/ip_aurora_phones_unlocked.png | 素材映射 | assets/ip/ip_aurora_phones_unlocked.webp | [assets/ip/manifest.json](../../assets/ip/manifest.json) L126 |
| assets/motion/scene_sleep_deep.mp4 | 索引登记 | assets/motion/manifest.json | [assets/motion/manifest.json](../../assets/motion/manifest.json) L7 |
| 产品形象ip/motion/scene_sleep_deep.mp4 | 素材映射 | assets/motion/scene_sleep_deep.mp4 | [assets/motion/manifest.json](../../assets/motion/manifest.json) L10 |
| assets/scenes/scene_sleep_pillow.webp | 索引登记 | assets/scenes/manifest.json | [assets/scenes/manifest.json](../../assets/scenes/manifest.json) L8 |
| 产品形象ip/scenes_raw/scene_sleep_pillow.jpg | 素材映射 | assets/scenes/scene_sleep_pillow.webp | [assets/scenes/manifest.json](../../assets/scenes/manifest.json) L7 |
| assets/scenes/scene_sleep_deep.webp | 索引登记 | assets/scenes/manifest.json | [assets/scenes/manifest.json](../../assets/scenes/manifest.json) L17 |
| 产品形象ip/scenes_raw/scene_sleep_deep.jpg | 素材映射 | assets/scenes/scene_sleep_deep.webp | [assets/scenes/manifest.json](../../assets/scenes/manifest.json) L16 |
| assets/ui/workout_run.webp | 索引登记 | assets/ui/manifest.json | [assets/ui/manifest.json](../../assets/ui/manifest.json) L7 |
| 产品形象ip/ui_raw/workout_run.png | 素材映射 | assets/ui/workout_run.webp | [assets/ui/manifest.json](../../assets/ui/manifest.json) L6 |
| assets/ui/workout_rope.webp | 索引登记 | assets/ui/manifest.json | [assets/ui/manifest.json](../../assets/ui/manifest.json) L16 |
| 产品形象ip/ui_raw/workout_rope.png | 素材映射 | assets/ui/workout_rope.webp | [assets/ui/manifest.json](../../assets/ui/manifest.json) L15 |
| assets/ui/workout_stretch.webp | 索引登记 | assets/ui/manifest.json | [assets/ui/manifest.json](../../assets/ui/manifest.json) L25 |
| 产品形象ip/ui_raw/workout_stretch.png | 素材映射 | assets/ui/workout_stretch.webp | [assets/ui/manifest.json](../../assets/ui/manifest.json) L24 |
| assets/ui/outfit_moon_collar.webp | 索引登记 | assets/ui/manifest.json | [assets/ui/manifest.json](../../assets/ui/manifest.json) L34 |
| 产品形象ip/ui_raw/outfit_moon_collar.png | 素材映射 | assets/ui/outfit_moon_collar.webp | [assets/ui/manifest.json](../../assets/ui/manifest.json) L33 |
| assets/ui/outfit_amber_headband.webp | 索引登记 | assets/ui/manifest.json | [assets/ui/manifest.json](../../assets/ui/manifest.json) L43 |
| 产品形象ip/ui_raw/outfit_amber_headband.png | 素材映射 | assets/ui/outfit_amber_headband.webp | [assets/ui/manifest.json](../../assets/ui/manifest.json) L42 |
| assets/ui/outfit_moon_pillow.webp | 索引登记 | assets/ui/manifest.json | [assets/ui/manifest.json](../../assets/ui/manifest.json) L52 |
| 产品形象ip/ui_raw/outfit_moon_pillow.png | 素材映射 | assets/ui/outfit_moon_pillow.webp | [assets/ui/manifest.json](../../assets/ui/manifest.json) L51 |
| assets/ui/outfit_star_trophy.webp | 索引登记 | assets/ui/manifest.json | [assets/ui/manifest.json](../../assets/ui/manifest.json) L61 |
| 产品形象ip/ui_raw/outfit_star_trophy.png | 素材映射 | assets/ui/outfit_star_trophy.webp | [assets/ui/manifest.json](../../assets/ui/manifest.json) L60 |
| assets/ui/outfit_cloud_cap.webp | 索引登记 | assets/ui/manifest.json | [assets/ui/manifest.json](../../assets/ui/manifest.json) L70 |
| 产品形象ip/ui_raw/outfit_cloud_cap.png | 素材映射 | assets/ui/outfit_cloud_cap.webp | [assets/ui/manifest.json](../../assets/ui/manifest.json) L69 |
| assets/ui/outfit_aurora_phones.webp | 索引登记 | assets/ui/manifest.json | [assets/ui/manifest.json](../../assets/ui/manifest.json) L79 |
| 产品形象ip/ui_raw/outfit_aurora_phones.png | 素材映射 | assets/ui/outfit_aurora_phones.webp | [assets/ui/manifest.json](../../assets/ui/manifest.json) L78 |
| assets/ui/outfit_cloud_cap_unlocked.webp | 索引登记 | assets/ui/manifest.json | [assets/ui/manifest.json](../../assets/ui/manifest.json) L88 |
| 产品形象ip/ui_raw/outfit_cloud_cap_unlocked.png | 素材映射 | assets/ui/outfit_cloud_cap_unlocked.webp | [assets/ui/manifest.json](../../assets/ui/manifest.json) L87 |
| assets/ui/outfit_aurora_phones_unlocked.webp | 索引登记 | assets/ui/manifest.json | [assets/ui/manifest.json](../../assets/ui/manifest.json) L97 |
| 产品形象ip/ui_raw/outfit_aurora_phones_unlocked.png | 素材映射 | assets/ui/outfit_aurora_phones_unlocked.webp | [assets/ui/manifest.json](../../assets/ui/manifest.json) L96 |
| docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md | 文档引用 | docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md | [docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md](../../docs/00-ssot/01-SSOT-%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B-v1.0.md) L3 |
| docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md | 文档引用 | docs/01-prd/README.md | [docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md](../../docs/00-ssot/01-SSOT-%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B-v1.0.md) L49 |
| docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md | 文档引用 | docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | [docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md](../../docs/00-ssot/01-SSOT-%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B-v1.0.md) L51 |
| docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | 文档引用 | planning/ccr/CCR-20261218-APP-01.md | [docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md](../../docs/01-prd/10-%E5%8F%8C%E7%AB%AFApp%E4%B8%8E%E6%89%8B%E7%8E%AF%E8%BE%B9%E7%95%8C%E4%BA%BA%E5%B7%A5%E8%A3%81%E5%86%B3%E8%A1%A5%E5%85%85-v1.0.md) L4 |
| docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | 文档引用 | docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md | [docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md](../../docs/01-prd/10-%E5%8F%8C%E7%AB%AFApp%E4%B8%8E%E6%89%8B%E7%8E%AF%E8%BE%B9%E7%95%8C%E4%BA%BA%E5%B7%A5%E8%A3%81%E5%86%B3%E8%A1%A5%E5%85%85-v1.0.md) L8 |
| docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | 文档引用 | docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md | [docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md](../../docs/01-prd/10-%E5%8F%8C%E7%AB%AFApp%E4%B8%8E%E6%89%8B%E7%8E%AF%E8%BE%B9%E7%95%8C%E4%BA%BA%E5%B7%A5%E8%A3%81%E5%86%B3%E8%A1%A5%E5%85%85-v1.0.md) L8 |
| docs/01-prd/README.md | 文档引用 | docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md | [docs/01-prd/README.md](../../docs/01-prd/README.md) L4 |
| docs/01-prd/README.md | 文档引用 | 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | [docs/01-prd/README.md](../../docs/01-prd/README.md) L4 |
| docs/01-prd/README.md | 文档引用 | docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | [docs/01-prd/README.md](../../docs/01-prd/README.md) L5 |
| docs/01-prd/README.md | 文档引用 | 图标精修版/PRD_煤球运动睡眠助手_图标精修版.html | [docs/01-prd/README.md](../../docs/01-prd/README.md) L6 |
| docs/01-prd/README.md | 文档引用 | 图标精修版/煤球运动睡眠助手.html | [docs/01-prd/README.md](../../docs/01-prd/README.md) L7 |
| docs/01-prd/README.md | 文档引用 | 图标精修版/UI视觉交付总览_图标精修版.png | [docs/01-prd/README.md](../../docs/01-prd/README.md) L8 |
| docs/02-architecture/01-TECH-BASELINE-煤球运动睡眠助手-v1.0.md | 文档引用 | planning/OPEN_DECISIONS.md | [docs/02-architecture/01-TECH-BASELINE-煤球运动睡眠助手-v1.0.md](../../docs/02-architecture/01-TECH-BASELINE-%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B-v1.0.md) L3 |
| docs/02-architecture/01-TECH-BASELINE-煤球运动睡眠助手-v1.0.md | 文档引用 | docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | [docs/02-architecture/01-TECH-BASELINE-煤球运动睡眠助手-v1.0.md](../../docs/02-architecture/01-TECH-BASELINE-%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B-v1.0.md) L12 |
| docs/02-architecture/01-TECH-BASELINE-煤球运动睡眠助手-v1.0.md | 文档引用 | planning/progress/2026-12-18/p1-app/architecture.md | [docs/02-architecture/01-TECH-BASELINE-煤球运动睡眠助手-v1.0.md](../../docs/02-architecture/01-TECH-BASELINE-%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B-v1.0.md) L13 |
| docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md | 文档引用 | planning/ccr/CCR-20261218-APP-03-session-records-contract.md | [docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md](../../docs/03-database/01-SCHEMA-%E4%BC%9A%E8%AF%9D%E4%B8%8E%E6%A0%B8%E5%BF%83%E8%AE%B0%E5%BD%95-v1.0.md) L4 |
| docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md | 文档引用 | docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md | [docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md](../../docs/03-database/01-SCHEMA-%E4%BC%9A%E8%AF%9D%E4%B8%8E%E6%A0%B8%E5%BF%83%E8%AE%B0%E5%BD%95-v1.0.md) L4 |
| docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md | 文档引用 | docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | [docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md](../../docs/03-database/01-SCHEMA-%E4%BC%9A%E8%AF%9D%E4%B8%8E%E6%A0%B8%E5%BF%83%E8%AE%B0%E5%BD%95-v1.0.md) L4 |
| docs/03-database/README.md | 文档引用 | docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md | [docs/03-database/README.md](../../docs/03-database/README.md) L5 |
| docs/03-database/README.md | 文档引用 | planning/ccr/CCR-20261218-APP-03-session-records-contract.md | [docs/03-database/README.md](../../docs/03-database/README.md) L5 |
| docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md | 文档引用 | docs/04-api/openapi.yaml | [docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md](../../docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md) L51 |
| docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md | 文档引用 | docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md | [docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md](../../docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md) L5 |
| docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md | 文档引用 | planning/ccr/CCR-20261218-APP-03-session-records-contract.md | [docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md](../../docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md) L76 |
| docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md | 文档引用 | docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | [docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md](../../docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md) L5 |
| docs/04-api/README.md | 文档引用 | docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md | [docs/04-api/README.md](../../docs/04-api/README.md) L5 |
| docs/04-api/README.md | 文档引用 | docs/04-api/openapi.yaml | [docs/04-api/README.md](../../docs/04-api/README.md) L6 |
| docs/diagram/煤球_AI协作与研发进度.md | 文档引用 | WORK_STATE.md | [docs/diagram/煤球_AI协作与研发进度.md](../../docs/diagram/%E7%85%A4%E7%90%83_AI%E5%8D%8F%E4%BD%9C%E4%B8%8E%E7%A0%94%E5%8F%91%E8%BF%9B%E5%BA%A6.md) L119 |
| docs/diagram/煤球_AI协作与研发进度.md | 文档引用 | WORK_EXECUTION_PROTOCOL.md | [docs/diagram/煤球_AI协作与研发进度.md](../../docs/diagram/%E7%85%A4%E7%90%83_AI%E5%8D%8F%E4%BD%9C%E4%B8%8E%E7%A0%94%E5%8F%91%E8%BF%9B%E5%BA%A6.md) L111 |
| docs/diagram/煤球_AI协作与研发进度.md | 文档引用 | planning/progress/2026-12-18/wave1/README.md | [docs/diagram/煤球_AI协作与研发进度.md](../../docs/diagram/%E7%85%A4%E7%90%83_AI%E5%8D%8F%E4%BD%9C%E4%B8%8E%E7%A0%94%E5%8F%91%E8%BF%9B%E5%BA%A6.md) L178 |
| docs/diagram/煤球_AI协作与研发进度.md | 文档引用 | .ai/OWNERSHIP.md | [docs/diagram/煤球_AI协作与研发进度.md](../../docs/diagram/%E7%85%A4%E7%90%83_AI%E5%8D%8F%E4%BD%9C%E4%B8%8E%E7%A0%94%E5%8F%91%E8%BF%9B%E5%BA%A6.md) L93 |
| docs/diagram/煤球_AI协作与研发进度.md | 文档引用 | planning/AI_TEAM_OPERATING_MODEL.md | [docs/diagram/煤球_AI协作与研发进度.md](../../docs/diagram/%E7%85%A4%E7%90%83_AI%E5%8D%8F%E4%BD%9C%E4%B8%8E%E7%A0%94%E5%8F%91%E8%BF%9B%E5%BA%A6.md) L110 |
| docs/diagram/煤球_AI协作与研发进度.md | 文档引用 | planning/BLOCKED_QUEUE.md | [docs/diagram/煤球_AI协作与研发进度.md](../../docs/diagram/%E7%85%A4%E7%90%83_AI%E5%8D%8F%E4%BD%9C%E4%B8%8E%E7%A0%94%E5%8F%91%E8%BF%9B%E5%BA%A6.md) L169 |
| docs/diagram/煤球_AI协作与研发进度.md | 文档引用 | planning/ISSUE_CATALOG.csv | [docs/diagram/煤球_AI协作与研发进度.md](../../docs/diagram/%E7%85%A4%E7%90%83_AI%E5%8D%8F%E4%BD%9C%E4%B8%8E%E7%A0%94%E5%8F%91%E8%BF%9B%E5%BA%A6.md) L176 |
| docs/diagram/煤球_AI协作与研发进度.md | 文档引用 | planning/progress/2026-12-18/p1-app/issues.md | [docs/diagram/煤球_AI协作与研发进度.md](../../docs/diagram/%E7%85%A4%E7%90%83_AI%E5%8D%8F%E4%BD%9C%E4%B8%8E%E7%A0%94%E5%8F%91%E8%BF%9B%E5%BA%A6.md) L177 |
| frontend/README.md | 文档引用 | frontend/docker/Dockerfile.builder | [frontend/README.md](../../frontend/README.md) L9 |
| frontend/README.md | 文档引用 | frontend/pubspec.lock | [frontend/README.md](../../frontend/README.md) L14 |
| frontend/README.md | 文档引用 | frontend/docker/gradle-init-mirrors.gradle | [frontend/README.md](../../frontend/README.md) L24 |
| planning/BLOCKED_QUEUE.md | 文档引用 | planning/progress/2026-12-18/p1-app/device-matrix.csv | [planning/BLOCKED_QUEUE.md](../../planning/BLOCKED_QUEUE.md) L5 |
| planning/BLOCKED_QUEUE.md | 文档引用 | docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | [planning/BLOCKED_QUEUE.md](../../planning/BLOCKED_QUEUE.md) L8 |
| planning/BLOCKED_QUEUE.md | 文档引用 | planning/ccr/CCR-20261220-APP-09-auth-login-contract.md | [planning/BLOCKED_QUEUE.md](../../planning/BLOCKED_QUEUE.md) L19 |
| planning/ISSUE_CATALOG.csv | 任务卡定位 | planning/progress/2026-12-18/p1-app/issues.md | [planning/ISSUE_CATALOG.csv](../../planning/ISSUE_CATALOG.csv) L12 |
| planning/OPEN_DECISIONS.md | 文档引用 | planning/progress/2026-12-18/p1-app/architecture.md | [planning/OPEN_DECISIONS.md](../../planning/OPEN_DECISIONS.md) L7 |
| planning/OPEN_DECISIONS.md | 文档引用 | docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | [planning/OPEN_DECISIONS.md](../../planning/OPEN_DECISIONS.md) L7 |
| planning/OPEN_DECISIONS.md | 文档引用 | planning/ccr/CCR-20261220-APP-09-auth-login-contract.md | [planning/OPEN_DECISIONS.md](../../planning/OPEN_DECISIONS.md) L9 |
| planning/OPEN_DECISIONS.md | 文档引用 | docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md | [planning/OPEN_DECISIONS.md](../../planning/OPEN_DECISIONS.md) L10 |
| planning/OPEN_DECISIONS.md | 文档引用 | docs/04-api/openapi.yaml | [planning/OPEN_DECISIONS.md](../../planning/OPEN_DECISIONS.md) L10 |
| planning/OPEN_DECISIONS.md | 文档引用 | docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md | [planning/OPEN_DECISIONS.md](../../planning/OPEN_DECISIONS.md) L11 |
| planning/ccr/CCR-20261218-APP-01.md | 文档引用 | docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | [planning/ccr/CCR-20261218-APP-01.md](../../planning/ccr/CCR-20261218-APP-01.md) L3 |
| planning/ccr/CCR-20261218-APP-01.md | 文档引用 | docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md | [planning/ccr/CCR-20261218-APP-01.md](../../planning/ccr/CCR-20261218-APP-01.md) L12 |
| planning/ccr/CCR-20261218-APP-01.md | 文档引用 | docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md | [planning/ccr/CCR-20261218-APP-01.md](../../planning/ccr/CCR-20261218-APP-01.md) L12 |
| planning/ccr/CCR-20261218-APP-01.md | 文档引用 | planning/OPEN_DECISIONS.md | [planning/ccr/CCR-20261218-APP-01.md](../../planning/ccr/CCR-20261218-APP-01.md) L27 |
| planning/ccr/CCR-20261218-APP-03-session-records-contract.md | 文档引用 | docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md | [planning/ccr/CCR-20261218-APP-03-session-records-contract.md](../../planning/ccr/CCR-20261218-APP-03-session-records-contract.md) L6 |
| planning/ccr/CCR-20261218-APP-03-session-records-contract.md | 文档引用 | docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md | [planning/ccr/CCR-20261218-APP-03-session-records-contract.md](../../planning/ccr/CCR-20261218-APP-03-session-records-contract.md) L6 |
| planning/ccr/CCR-20261218-APP-03-session-records-contract.md | 文档引用 | docs/04-api/openapi.yaml | [planning/ccr/CCR-20261218-APP-03-session-records-contract.md](../../planning/ccr/CCR-20261218-APP-03-session-records-contract.md) L6 |
| planning/ccr/CCR-20261218-APP-03-session-records-contract.md | 文档引用 | docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md | [planning/ccr/CCR-20261218-APP-03-session-records-contract.md](../../planning/ccr/CCR-20261218-APP-03-session-records-contract.md) L15 |
| planning/ccr/CCR-20261218-APP-03-session-records-contract.md | 文档引用 | docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md | [planning/ccr/CCR-20261218-APP-03-session-records-contract.md](../../planning/ccr/CCR-20261218-APP-03-session-records-contract.md) L15 |
| planning/ccr/CCR-20261218-APP-03-session-records-contract.md | 文档引用 | docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | [planning/ccr/CCR-20261218-APP-03-session-records-contract.md](../../planning/ccr/CCR-20261218-APP-03-session-records-contract.md) L15 |
| planning/ccr/CCR-20261220-APP-09-auth-login-contract.md | 文档引用 | docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md | [planning/ccr/CCR-20261220-APP-09-auth-login-contract.md](../../planning/ccr/CCR-20261220-APP-09-auth-login-contract.md) L6 |
| planning/ccr/CCR-20261220-APP-09-auth-login-contract.md | 文档引用 | docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md | [planning/ccr/CCR-20261220-APP-09-auth-login-contract.md](../../planning/ccr/CCR-20261220-APP-09-auth-login-contract.md) L7 |
| planning/ccr/CCR-20261220-APP-09-auth-login-contract.md | 文档引用 | docs/04-api/openapi.yaml | [planning/ccr/CCR-20261220-APP-09-auth-login-contract.md](../../planning/ccr/CCR-20261220-APP-09-auth-login-contract.md) L8 |
| planning/ccr/CCR-20261220-APP-09-auth-login-contract.md | 文档引用 | docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | [planning/ccr/CCR-20261220-APP-09-auth-login-contract.md](../../planning/ccr/CCR-20261220-APP-09-auth-login-contract.md) L15 |
| planning/history/WORK_STATE-2026-12-17-v1.0.md | 文档引用 | docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md | [planning/history/WORK_STATE-2026-12-17-v1.0.md](../../planning/history/WORK_STATE-2026-12-17-v1.0.md) L20 |
| planning/history/WORK_STATE-2026-12-17-v1.0.md | 文档引用 | docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md | [planning/history/WORK_STATE-2026-12-17-v1.0.md](../../planning/history/WORK_STATE-2026-12-17-v1.0.md) L20 |
| planning/history/WORK_STATE-2026-12-17-v1.0.md | 文档引用 | docs/02-architecture/01-TECH-BASELINE-煤球运动睡眠助手-v1.0.md | [planning/history/WORK_STATE-2026-12-17-v1.0.md](../../planning/history/WORK_STATE-2026-12-17-v1.0.md) L20 |
| planning/history/WORK_STATE-2026-12-17-v1.0.md | 文档引用 | planning/BLOCKED_QUEUE.md | [planning/history/WORK_STATE-2026-12-17-v1.0.md](../../planning/history/WORK_STATE-2026-12-17-v1.0.md) L25 |
| planning/history/WORK_STATE-2026-12-17-v1.0.md | 文档引用 | planning/OPEN_DECISIONS.md | [planning/history/WORK_STATE-2026-12-17-v1.0.md](../../planning/history/WORK_STATE-2026-12-17-v1.0.md) L25 |
| planning/progress/2026-12-18/APP-01/verification.md | 文档引用 | frontend/README.md | [planning/progress/2026-12-18/APP-01/verification.md](../../planning/progress/2026-12-18/APP-01/verification.md) L31 |
| planning/progress/2026-12-18/APP-03/verification.md | 文档引用 | planning/ccr/CCR-20261218-APP-03-session-records-contract.md | [planning/progress/2026-12-18/APP-03/verification.md](../../planning/progress/2026-12-18/APP-03/verification.md) L5 |
| planning/progress/2026-12-18/APP-04/verification.md | 文档引用 | e2e/gates/policy.json | [planning/progress/2026-12-18/APP-04/verification.md](../../planning/progress/2026-12-18/APP-04/verification.md) L6 |
| planning/progress/2026-12-18/APP-04/verification.md | 文档引用 | e2e/gates/check_architecture_and_isolation.py | [planning/progress/2026-12-18/APP-04/verification.md](../../planning/progress/2026-12-18/APP-04/verification.md) L7 |
| planning/progress/2026-12-18/APP-04/verification.md | 文档引用 | e2e/gates/test_gates.py | [planning/progress/2026-12-18/APP-04/verification.md](../../planning/progress/2026-12-18/APP-04/verification.md) L8 |
| planning/progress/2026-12-18/APP-04/verification.md | 文档引用 | .github/workflows/ci.yml | [planning/progress/2026-12-18/APP-04/verification.md](../../planning/progress/2026-12-18/APP-04/verification.md) L9 |
| planning/progress/2026-12-18/app-concept/E2E-REPORT.md | 文档引用 | planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md | [planning/progress/2026-12-18/app-concept/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/E2E-REPORT.md) L20 |
| planning/progress/2026-12-18/app-concept/E2E-REPORT.md | 文档引用 | planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md | [planning/progress/2026-12-18/app-concept/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/E2E-REPORT.md) L42 |
| planning/progress/2026-12-18/app-concept/E2E-REPORT.md | 文档引用 | planning/ccr/CCR-20261218-APP-01.md | [planning/progress/2026-12-18/app-concept/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/E2E-REPORT.md) L48 |
| planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md | 文档引用 | planning/progress/2026-12-18/app-concept/煤球App_双端交互图集.html | [planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md](../../planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md) L3 |
| planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md | 文档引用 | planning/progress/2026-12-18/app-concept/煤球App_核心界面.png | [planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md](../../planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md) L3 |
| planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md | 文档引用 | planning/progress/2026-12-18/app-concept/source/manifest.json | [planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md](../../planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md) L25 |
| planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md | 文档引用 | planning/progress/2026-12-18/app-concept/screenshots/iOS_A_登录与手环.png | [planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md](../../planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md) L11 |
| planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md | 文档引用 | planning/progress/2026-12-18/app-concept/screenshots/iOS_B_运动与生活.png | [planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md](../../planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md) L11 |
| planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md | 文档引用 | planning/progress/2026-12-18/app-concept/screenshots/Android_A_登录与手环.png | [planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md](../../planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md) L12 |
| planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md | 文档引用 | planning/progress/2026-12-18/app-concept/screenshots/Android_B_运动与生活.png | [planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md](../../planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md) L12 |
| planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md | 文档引用 | planning/progress/2026-12-18/app-concept/source/band.png | [planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md](../../planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md) L19 |
| planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md | 文档引用 | planning/progress/2026-12-18/app-concept/source/asset-map.json | [planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md](../../planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md) L25 |
| planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md | 文档引用 | planning/progress/2026-12-18/app-concept/E2E-REPORT.md | [planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md](../../planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md) L25 |
| planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md | 文档引用 | planning/ccr/CCR-20261218-APP-01.md | [planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md](../../planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md) L27 |
| planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md | 文档引用 | planning/progress/2026-12-18/app-concept/功能建议与接入条件.md | [planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md](../../planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md) L27 |
| planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md | 文档引用 | planning/progress/2026-12-18/app-concept/night/煤球App_夜间模式.html | [planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md) L3 |
| planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md | 文档引用 | planning/progress/2026-12-18/app-concept/night/夜间模式_核心界面.png | [planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md) L3 |
| planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md | 文档引用 | planning/progress/2026-12-18/app-concept/night/夜间模式_四大主页.png | [planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md) L3 |
| planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md | 文档引用 | planning/progress/2026-12-18/app-concept/night/source/manifest.json | [planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md) L29 |
| planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md | 文档引用 | planning/progress/2026-12-18/app-concept/night/screenshots/iOS_A_夜间登录与手环.png | [planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md) L9 |
| planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md | 文档引用 | planning/progress/2026-12-18/app-concept/night/screenshots/iOS_B_夜间运动与生活.png | [planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md) L9 |
| planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md | 文档引用 | planning/progress/2026-12-18/app-concept/night/screenshots/Android_A_夜间登录与手环.png | [planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md) L10 |
| planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md | 文档引用 | planning/progress/2026-12-18/app-concept/night/screenshots/Android_B_夜间运动与生活.png | [planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md) L10 |
| planning/progress/2026-12-18/app-concept/功能建议与接入条件.md | 文档引用 | planning/ccr/CCR-20261218-APP-01.md | [planning/progress/2026-12-18/app-concept/功能建议与接入条件.md](../../planning/progress/2026-12-18/app-concept/%E5%8A%9F%E8%83%BD%E5%BB%BA%E8%AE%AE%E4%B8%8E%E6%8E%A5%E5%85%A5%E6%9D%A1%E4%BB%B6.md) L3 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | planning/ccr/CCR-20261218-APP-01.md | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L3 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | planning/progress/2026-12-18/p1-app/architecture.md | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L7 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | planning/progress/2026-12-18/p1-app/wearables.md | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L8 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | planning/progress/2026-12-18/p1-app/issues.md | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L9 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | planning/progress/2026-12-18/p1-app/ISSUE_CATALOG.csv | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L9 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | planning/progress/2026-12-18/p1-app/verification.md | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L9 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L26 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L15 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | planning/OPEN_DECISIONS.md | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L16 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L18 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L18 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | planning/ISSUE_CATALOG.csv | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L28 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | planning/progress/2026-12-18/wave1/README.md | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L26 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | WORK_STATE.md | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L28 |
| planning/progress/2026-12-18/p1-app/README.md | 文档引用 | WORK_EXECUTION_PROTOCOL.md | [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) L28 |
| planning/progress/2026-12-18/p1-app/architecture.md | 文档引用 | planning/OPEN_DECISIONS.md | [planning/progress/2026-12-18/p1-app/architecture.md](../../planning/progress/2026-12-18/p1-app/architecture.md) L3 |
| planning/progress/2026-12-18/p1-app/architecture.md | 文档引用 | docs/02-architecture/01-TECH-BASELINE-煤球运动睡眠助手-v1.0.md | [planning/progress/2026-12-18/p1-app/architecture.md](../../planning/progress/2026-12-18/p1-app/architecture.md) L5 |
| planning/progress/2026-12-18/p1-app/architecture.md | 文档引用 | docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md | [planning/progress/2026-12-18/p1-app/architecture.md](../../planning/progress/2026-12-18/p1-app/architecture.md) L5 |
| planning/progress/2026-12-18/p1-app/architecture.md | 文档引用 | planning/ccr/CCR-20261218-APP-01.md | [planning/progress/2026-12-18/p1-app/architecture.md](../../planning/progress/2026-12-18/p1-app/architecture.md) L5 |
| planning/progress/2026-12-18/p1-app/architecture.md | 文档引用 | planning/progress/2026-12-18/p1-app/wearables.md | [planning/progress/2026-12-18/p1-app/architecture.md](../../planning/progress/2026-12-18/p1-app/architecture.md) L43 |
| planning/progress/2026-12-18/p1-app/issues.md | 文档引用 | planning/progress/2026-12-18/p1-app/ISSUE_CATALOG.csv | [planning/progress/2026-12-18/p1-app/issues.md](../../planning/progress/2026-12-18/p1-app/issues.md) L3 |
| planning/progress/2026-12-18/p1-app/issues.md | 文档引用 | docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md | [planning/progress/2026-12-18/p1-app/issues.md](../../planning/progress/2026-12-18/p1-app/issues.md) L5 |
| planning/progress/2026-12-18/p1-app/issues.md | 文档引用 | planning/OPEN_DECISIONS.md | [planning/progress/2026-12-18/p1-app/issues.md](../../planning/progress/2026-12-18/p1-app/issues.md) L5 |
| planning/progress/2026-12-18/p1-app/issues.md | 文档引用 | planning/ccr/CCR-20261218-APP-01.md | [planning/progress/2026-12-18/p1-app/issues.md](../../planning/progress/2026-12-18/p1-app/issues.md) L5 |
| planning/progress/2026-12-18/p1-app/issues.md | 文档引用 | planning/progress/2026-12-18/p1-app/README.md | [planning/progress/2026-12-18/p1-app/issues.md](../../planning/progress/2026-12-18/p1-app/issues.md) L5 |
| planning/progress/2026-12-18/p1-app/issues.md | 文档引用 | .ai/OWNERSHIP.md | [planning/progress/2026-12-18/p1-app/issues.md](../../planning/progress/2026-12-18/p1-app/issues.md) L6 |
| planning/progress/2026-12-18/p1-app/wearables.md | 文档引用 | planning/progress/2026-12-18/p1-app/device-matrix.csv | [planning/progress/2026-12-18/p1-app/wearables.md](../../planning/progress/2026-12-18/p1-app/wearables.md) L21 |
| planning/progress/2026-12-18/wave1/README.md | 文档引用 | planning/ISSUE_CATALOG.csv | [planning/progress/2026-12-18/wave1/README.md](../../planning/progress/2026-12-18/wave1/README.md) L3 |
| planning/progress/2026-12-18/wave1/README.md | 文档引用 | planning/progress/2026-12-18/p1-app/issues.md | [planning/progress/2026-12-18/wave1/README.md](../../planning/progress/2026-12-18/wave1/README.md) L11 |
| planning/progress/2026-12-18/wave1/README.md | 文档引用 | docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md | [planning/progress/2026-12-18/wave1/README.md](../../planning/progress/2026-12-18/wave1/README.md) L23 |
| planning/progress/2026-12-19/APP-08/verification.md | 文档引用 | docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md | [planning/progress/2026-12-19/APP-08/verification.md](../../planning/progress/2026-12-19/APP-08/verification.md) L12 |
| planning/progress/2026-12-20/APP-08/device-test-sheet.md | 文档引用 | docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md | [planning/progress/2026-12-20/APP-08/device-test-sheet.md](../../planning/progress/2026-12-20/APP-08/device-test-sheet.md) L6 |
| planning/progress/2026-12-20/APP-08/device-test-sheet.md | 文档引用 | planning/progress/2026-12-19/APP-08/verification.md | [planning/progress/2026-12-20/APP-08/device-test-sheet.md](../../planning/progress/2026-12-20/APP-08/device-test-sheet.md) L6 |
| planning/progress/2026-12-20/APP-08/device-test-sheet.md | 文档引用 | planning/OPEN_DECISIONS.md | [planning/progress/2026-12-20/APP-08/device-test-sheet.md](../../planning/progress/2026-12-20/APP-08/device-test-sheet.md) L6 |
| planning/progress/2026-12-20/APP-09/README.md | 文档引用 | planning/ccr/CCR-20261220-APP-09-auth-login-contract.md | [planning/progress/2026-12-20/APP-09/README.md](../../planning/progress/2026-12-20/APP-09/README.md) L4 |
| planning/progress/2026-12-20/gh/signoff-checklist.md | 文档引用 | planning/progress/2026-12-18/p1-app/README.md | [planning/progress/2026-12-20/gh/signoff-checklist.md](../../planning/progress/2026-12-20/gh/signoff-checklist.md) L5 |
| planning/progress/2026-12-20/gh/signoff-checklist.md | 文档引用 | planning/progress/2026-12-18/p1-app/wearables.md | [planning/progress/2026-12-20/gh/signoff-checklist.md](../../planning/progress/2026-12-20/gh/signoff-checklist.md) L5 |
| planning/progress/2026-12-20/gh/signoff-checklist.md | 文档引用 | planning/progress/2026-12-18/p1-app/device-matrix.csv | [planning/progress/2026-12-20/gh/signoff-checklist.md](../../planning/progress/2026-12-20/gh/signoff-checklist.md) L5 |
| planning/progress/2026-12-20/gh/signoff-checklist.md | 文档引用 | planning/BLOCKED_QUEUE.md | [planning/progress/2026-12-20/gh/signoff-checklist.md](../../planning/progress/2026-12-20/gh/signoff-checklist.md) L5 |
| planning/progress/2026-12-20/gh/signoff-checklist.md | 文档引用 | e2e/gates/policy.json | [planning/progress/2026-12-20/gh/signoff-checklist.md](../../planning/progress/2026-12-20/gh/signoff-checklist.md) L41 |
| assets/ip/ip_master.webp | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L41 |
| prototype/css/tokens.css | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L8 |
| prototype/css/shell.css | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L9 |
| prototype/css/components.css | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L10 |
| prototype/css/pages.css | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L11 |
| prototype/css/training.css | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L12 |
| prototype/css/night.css | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L13 |
| prototype/css/account.css | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L14 |
| prototype/css/daily.css | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L15 |
| prototype/css/icons.css | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L16 |
| prototype/css/dark.css | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L17 |
| prototype/css/light.css | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L18 |
| prototype/css/theme.css | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L19 |
| prototype/css/trends.css | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L20 |
| prototype/js/data.js | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L21 |
| prototype/js/state.js | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L22 |
| prototype/js/icons.js | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L23 |
| prototype/js/audio.js | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L24 |
| prototype/js/pages.js | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L25 |
| prototype/js/modals.js | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L26 |
| prototype/js/theme.js | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L27 |
| prototype/js/trends.js | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L28 |
| prototype/js/training.js | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L29 |
| prototype/js/night.js | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L30 |
| prototype/js/account.js | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L31 |
| prototype/js/journal.js | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L32 |
| prototype/js/app.js | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L33 |
| prototype/js/gallery.js | 页面加载 | prototype/index.html | [prototype/index.html](../../prototype/index.html) L34 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | 图标精修版/煤球运动睡眠助手.html | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L573 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | 图标精修版/PRD_煤球运动睡眠助手_图标精修版.html | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L5 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/js/data.js | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L591 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/css/tokens.css | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L591 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/js/icons.js | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L592 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/css/icons.css | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L592 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/js/gallery.js | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L592 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/js/theme.js | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L593 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/css/theme.css | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L593 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/css/dark.css | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L593 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/css/light.css | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L593 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/js/trends.js | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L594 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/css/trends.css | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L594 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/js/training.js | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L598 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/js/app.js | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L595 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/js/modals.js | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L595 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/js/account.js | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L596 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/css/account.css | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L596 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/js/journal.js | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L597 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/js/night.js | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L599 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/js/audio.js | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L599 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/js/state.js | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L600 |
| 图标精修版/PRD_煤球运动睡眠助手_V1.0.md | 文档引用 | prototype/build.py | [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) L601 |
