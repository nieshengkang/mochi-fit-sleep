# 煤球运动睡眠助手 · AI 研发全景中心

自动生成于 2026-12-27 16:00:50（北京时间） · `docs/pr34-33-integration` · `bba29a6` · W2 分工开发

[打开交互画布](./%E7%85%A4%E7%90%83_AI%E7%A0%94%E5%8F%91%E6%96%87%E4%BB%B6%E5%85%A8%E6%99%AF.html) · [PR #34](https://github.com/nieshengkang/mochi-fit-sleep/pull/34) · [#34 全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52074554937) · [PR #33](https://github.com/nieshengkang/mochi-fit-sleep/pull/33) · [#33 全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52077364099) · [合并记录与验收边界](../../planning/progress/2026-12-27/PR-34-33/README.md) · [交接提示词](../../planning/progress/2026-12-27/PR-34-33/AGENT_HANDOFF.md)

**W2 分工开发** · 已完成 11 · 评审中 2 · 受阻 2 · 候选待排 1

## 远端分支状态

- **develop**：`bba29a6` · CI `success` · 主台账完成 11 / 15
- **main**：`257d60b` · CI `success` · 标签 `—` · 主台账完成 0 / 0
- 分支差异：develop 独有 `121` 提交，main 独有 `0` 提交

[#33 已合入的回归](../../planning/progress/2026-12-27/record-integrity/README.md) · 后端 77/77、Flutter 200/200、隔离联调 20/20。[迟到写入](../../planning/ccr/CCR-20261227-APP-11-activity-cancellation.md)和[跨设备晨记身份核验](../../planning/ccr/CCR-20261227-APP-13-journal-identity.md)仍待裁决。

正式任务 15 项，含候选共 16 项，完成 11/16（68.8%）。APP-08 和 APP-16 仍待真机与外部验收。APP-05/06 受 GH 阻断，APP-15 保留候选。

## 功能完成度地图摘要

| 业务功能 | 需求与设计 | 客户端 / UI | 服务端 / 存储 | 外部能力 / 设备 | 真实联调 | 双端真机验收 | 当前卡点 |
|---|---|---|---|---|---|---|---|
| 运动计时与今日首页 | 已定稿 | 已合入 | 已合入 | 不适用 | 隔离通过 | 待验收 | 弱网、系统重启、小屏大字和读屏仍待双端真机验收。 |
| 助眠播放与锁屏音频 | 已定稿 | 待验收 | 已合入 | 测试音源 | 隔离通过 | 待验收 | 保留合成测试音源。正式音源、锁屏连续播放和中断仍待双端真机验收。 |
| 晨记与七日回顾 | 已定稿 | 已合入 | 已合入 | 不适用 | 隔离通过 | 待验收 | 双端跨午夜编辑、长卧床提醒及七日均值仍待真机验收。 |
| 账号登录与隐私授权 | 已定稿 | 已合入 | 已合入 | 待联调 | 隔离通过 | 待验收 | 微信拉起、真实回跳、Apple 资质、邮件投递、法务和设备安全存储仍待验证。 |
| 煤球装扮与奖杯权益 | 已定稿 | 已合入 | 已合入 | 不适用 | 隔离通过 | 待验收 | 穿戴保存、切号隔离和唯一授奖反馈仍待双端真机验收。 |
| 手环心率与能耗通道 | 已定稿 | 离线验证 | 未定范围 | 缺设备签核 | 实测 0/6 | 待签核 | GH 未签核。六组设备均为 NOT_RUN，实测 0/6，开放 0/6。 |
| 双端工程、CI 与质量门禁 | 已批准 | 已合入 | 已合入 | 门禁已通 | 隔离通过 | 待验收 | APP-16 待真机、正式签名包与外部审批。双端测试构建未用于发行。 |

## 待人工裁决与阻断

- D00 · PARTIAL · 已确认 Flutter、FastAPI、MySQL 与 FULL 治理。生产容量仍待验证。
- Q01 · OPEN · 双端真机待验收 15/30/60 分钟锁屏、末段渐弱、来电与拔耳机中断。
- Q02 · OPEN · 法务仍需定稿运营主体、协议、隐私条款与注销时限。
- Q03 · OPEN · #33 已合入。先删除后写入已隔离复验。持续 404 仍待核实。真机弱网和平台联调待验收。
- Q04 · PARTIAL · #33 已合入。保留移日目标，跨端原子核验及原操作查询仍待裁决。
- Q05 · OPEN · 周双用率、次晨记录率及离线回补和删除重算口径待批准。
- Q06 · OPEN · 双端测试包已扫描。系统下限、读屏、安全存储和正式签名仍待验收。
- APP-05 / 06 · GH · 六组实机均未执行。待设备型号、固件、知情同意与阈值签核。APP-15 仍为候选。

## 任务主台账（当前快照）

- `APP-01` · 双端最小工程 · `DONE` · W1 · frontend
- `APP-02` · 服务端最小工程 · `DONE` · W1 · backend
- `APP-03` · 会话与记录契约评审 · `DONE` · W1 · backend
- `APP-04` · 双端与后端质量门禁 · `DONE` · W1 · qa
- `APP-05` · iOS 心率通道验证 · `BLOCKED` · W1 · frontend
- `APP-06` · Android 心率通道验证 · `BLOCKED` · W1 · frontend
- `APP-07` · 游客首页与运动计时 · `DONE` · W1 · frontend
- `APP-08` · 并发音频与锁屏验证 · `REVIEW` · W2 · frontend
- `APP-09` · 登录与授权服务 · `DONE` · W2 · backend
- `APP-10` · 客户端账号与隐私 · `DONE` · W2 · frontend
- `APP-11` · 活动保存与衣橱权益 · `DONE` · W2 · backend
- `APP-12` · 记录同步与结果展示 · `DONE` · W2 · frontend
- `APP-13` · 晨记和回顾服务 · `DONE` · W2 · backend
- `APP-14` · 晨记编辑与七日趋势 · `DONE` · W2 · frontend
- `APP-16` · 基础闭环集成验收 · `REVIEW` · W2 · qa

## 候选待排任务（未晋升）

- `APP-15` · 按型号评审手环能力 · `CANDIDATE` · W2 · qa

## 持续集成配置

仅反映 `.github/workflows/` 本地定义，真实执行结果见上方远端分支状态。

- `ci:pull_request` · 已配置 · develop, main
- `ci:push` · 已配置 · develop, main
- `changes` · 已配置 · ubuntu-latest
- `governance-check` · 已配置 · ubuntu-latest
- `architecture-and-isolation-gates` · 已配置 · ubuntu-latest
- `app-integration` · 已配置 · ubuntu-latest
- `backend` · 已配置 · ubuntu-latest
- `frontend-android` · 已配置 · ubuntu-latest
- `frontend-ios-unsigned` · 已配置 · macos-latest
- `ci-summary` · 已配置 · ubuntu-latest

## 文件索引

共收录 500 份文件（已排除敏感配置、密钥、构建产物与安装包）。

### 1 产品需求与基线

SSOT / PRD 与双端裁决

| 文件 | 用途 | 最近修改（北京时间） |
|---|---|---|
| [README.md](../../README.md) | 煤球运动睡眠助手（mochi-fit-sleep）（文档） | 2026-12-24 21:41:44 |
| [docs/00-ssot/01-SSOT-TEMPLATE.md](../../docs/00-ssot/01-SSOT-TEMPLATE.md) | SSOT — {{PROJECT_NAME}} 业务基线模板（基线） | 2026-12-24 21:41:45 |
| [docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md](../../docs/00-ssot/01-SSOT-%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B-v1.0.md) | SSOT-v1.0（基线） | 2026-12-24 21:41:45 |
| [docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md](../../docs/01-prd/01-PRD-%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B-v1.0.md) | PRD-v1.0（PRD/裁决） | 2026-12-24 21:41:45 |
| [docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md](../../docs/01-prd/10-%E5%8F%8C%E7%AB%AFApp%E4%B8%8E%E6%89%8B%E7%8E%AF%E8%BE%B9%E7%95%8C%E4%BA%BA%E5%B7%A5%E8%A3%81%E5%86%B3%E8%A1%A5%E5%85%85-v1.0.md) | G0 双端补充裁决（PRD/裁决） | 2026-12-24 21:41:45 |
| [docs/01-prd/README.md](../../docs/01-prd/README.md) | 01-prd — 需求文档与增量人工裁决补充（PRD/裁决） | 2026-12-24 21:41:45 |

### 2 契约与变更申请

CCR 与 API / Schema 契约

| 文件 | 用途 | 最近修改（北京时间） |
|---|---|---|
| [docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md](../../docs/03-database/01-SCHEMA-%E4%BC%9A%E8%AF%9D%E4%B8%8E%E6%A0%B8%E5%BF%83%E8%AE%B0%E5%BD%95-v1.0.md) | 数据库 Schema（数据库） | 2026-12-24 21:41:45 |
| [docs/03-database/README.md](../../docs/03-database/README.md) | 03-database — 数据库设计与迁移（数据库） | 2026-12-24 21:41:45 |
| [docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md](../../docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md) | 会话记录契约（契约） | 2026-12-24 21:41:45 |
| [docs/04-api/README.md](../../docs/04-api/README.md) | 04-api — 接口与契约目录（Contract First）（契约） | 2026-12-24 21:41:45 |
| [docs/04-api/openapi.yaml](../../docs/04-api/openapi.yaml) | OpenAPI 3.1.0（契约） | 2026-12-24 21:41:45 |
| [planning/ccr/.gitkeep](../../planning/ccr/.gitkeep) | .gitkeep（CCR） | 2026-12-24 21:41:45 |
| [planning/ccr/CCR-20261218-APP-01.md](../../planning/ccr/CCR-20261218-APP-01.md) | CCR-20261218-APP-01 · 双端 App、账号与运动手环（CCR） | 2026-12-24 21:41:45 |
| [planning/ccr/CCR-20261218-APP-03-session-records-contract.md](../../planning/ccr/CCR-20261218-APP-03-session-records-contract.md) | CCR-20261218-APP-03 · 会话、授权与核心记录契约评审草案（CCR） | 2026-12-24 21:41:45 |
| [planning/ccr/CCR-20261220-APP-09-auth-login-contract.md](../../planning/ccr/CCR-20261220-APP-09-auth-login-contract.md) | CCR-20261220-APP-09 · 登录通道扩展与授权/注销状态凭据契约（GI + GC（CCR） | 2026-12-24 21:41:45 |
| [planning/ccr/CCR-20261227-APP-11-activity-cancellation.md](../../planning/ccr/CCR-20261227-APP-11-activity-cancellation.md) | CCR-20261227-APP-11 · 运动和助眠取消后的迟到写入（CCR） | 2026-12-27 15:50:18 |
| [planning/ccr/CCR-20261227-APP-13-journal-identity.md](../../planning/ccr/CCR-20261227-APP-13-journal-identity.md) | CCR-20261227-APP-13 · 跨设备晨记的身份核对（CCR） | 2026-12-27 13:46:35 |

### 3 原型与 IP 视觉资产

技术基线 / 原型 / 精修资产

| 文件 | 用途 | 最近修改（北京时间） |
|---|---|---|
| [assets/ip/ip_aurora_phones.webp](../../assets/ip/ip_aurora_phones.webp) | ip_aurora_phones.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_aurora_phones_unlocked.webp](../../assets/ip/ip_aurora_phones_unlocked.webp) | ip_aurora_phones_unlocked.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_cloud_cap.webp](../../assets/ip/ip_cloud_cap.webp) | ip_cloud_cap.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_cloud_cap_unlocked.webp](../../assets/ip/ip_cloud_cap_unlocked.webp) | ip_cloud_cap_unlocked.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_master.webp](../../assets/ip/ip_master.webp) | ip_master.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_mood_greet.webp](../../assets/ip/ip_mood_greet.webp) | ip_mood_greet.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_mood_happy.webp](../../assets/ip/ip_mood_happy.webp) | ip_mood_happy.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_mood_victory.webp](../../assets/ip/ip_mood_victory.webp) | ip_mood_victory.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_sleep_drowsy.webp](../../assets/ip/ip_sleep_drowsy.webp) | ip_sleep_drowsy.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_sport_kettlebell.webp](../../assets/ip/ip_sport_kettlebell.webp) | ip_sport_kettlebell.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_sport_remind.webp](../../assets/ip/ip_sport_remind.webp) | ip_sport_remind.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_sport_rope.webp](../../assets/ip/ip_sport_rope.webp) | ip_sport_rope.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_sport_strength.webp](../../assets/ip/ip_sport_strength.webp) | ip_sport_strength.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_sport_warmup.webp](../../assets/ip/ip_sport_warmup.webp) | ip_sport_warmup.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_sport_win.webp](../../assets/ip/ip_sport_win.webp) | ip_sport_win.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/ip_state_empty.webp](../../assets/ip/ip_state_empty.webp) | ip_state_empty.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ip/manifest.json](../../assets/ip/manifest.json) | manifest.json（素材） | 2026-12-24 21:41:44 |
| [assets/motion/manifest.json](../../assets/motion/manifest.json) | manifest.json（素材） | 2026-12-24 21:41:44 |
| [assets/motion/scene_sleep_deep.mp4](../../assets/motion/scene_sleep_deep.mp4) | scene_sleep_deep.mp4（视频） | 2026-12-24 21:41:44 |
| [assets/scenes/manifest.json](../../assets/scenes/manifest.json) | manifest.json（素材） | 2026-12-24 21:41:44 |
| [assets/scenes/scene_sleep_deep.webp](../../assets/scenes/scene_sleep_deep.webp) | scene_sleep_deep.webp（素材） | 2026-12-24 21:41:44 |
| [assets/scenes/scene_sleep_pillow.webp](../../assets/scenes/scene_sleep_pillow.webp) | scene_sleep_pillow.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ui/manifest.json](../../assets/ui/manifest.json) | manifest.json（素材） | 2026-12-24 21:41:44 |
| [assets/ui/outfit_amber_headband.webp](../../assets/ui/outfit_amber_headband.webp) | outfit_amber_headband.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ui/outfit_aurora_phones.webp](../../assets/ui/outfit_aurora_phones.webp) | outfit_aurora_phones.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ui/outfit_aurora_phones_unlocked.webp](../../assets/ui/outfit_aurora_phones_unlocked.webp) | outfit_aurora_phones_unlocked.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ui/outfit_cloud_cap.webp](../../assets/ui/outfit_cloud_cap.webp) | outfit_cloud_cap.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ui/outfit_cloud_cap_unlocked.webp](../../assets/ui/outfit_cloud_cap_unlocked.webp) | outfit_cloud_cap_unlocked.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ui/outfit_moon_collar.webp](../../assets/ui/outfit_moon_collar.webp) | outfit_moon_collar.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ui/outfit_moon_pillow.webp](../../assets/ui/outfit_moon_pillow.webp) | outfit_moon_pillow.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ui/outfit_star_trophy.webp](../../assets/ui/outfit_star_trophy.webp) | outfit_star_trophy.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ui/workout_rope.webp](../../assets/ui/workout_rope.webp) | workout_rope.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ui/workout_run.webp](../../assets/ui/workout_run.webp) | workout_run.webp（素材） | 2026-12-24 21:41:44 |
| [assets/ui/workout_stretch.webp](../../assets/ui/workout_stretch.webp) | workout_stretch.webp（素材） | 2026-12-24 21:41:44 |
| [docs/02-architecture/01-TECH-BASELINE-TEMPLATE.md](../../docs/02-architecture/01-TECH-BASELINE-TEMPLATE.md) | 技术基线模板 — {{PROJECT_NAME}}（文档） | 2026-12-24 21:41:45 |
| [docs/02-architecture/01-TECH-BASELINE-煤球运动睡眠助手-v1.0.md](../../docs/02-architecture/01-TECH-BASELINE-%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B-v1.0.md) | 技术基线（文档） | 2026-12-24 21:41:45 |
| [prototype/build.py](../../prototype/build.py) | 将当前原型、图标及运行资源打包到图标精修版。只依赖 Python 3 标准库。（原型） | 2026-12-24 21:41:45 |
| [prototype/css/account.css](../../prototype/css/account.css) | account.css（原型） | 2026-12-24 21:41:45 |
| [prototype/css/components.css](../../prototype/css/components.css) | components.css（原型） | 2026-12-24 21:41:45 |
| [prototype/css/daily.css](../../prototype/css/daily.css) | daily.css（原型） | 2026-12-24 21:41:45 |
| [prototype/css/dark.css](../../prototype/css/dark.css) | dark.css（原型） | 2026-12-24 21:41:45 |
| [prototype/css/icons.css](../../prototype/css/icons.css) | icons.css（原型） | 2026-12-24 21:41:45 |
| [prototype/css/light.css](../../prototype/css/light.css) | light.css（原型） | 2026-12-24 21:41:45 |
| [prototype/css/night.css](../../prototype/css/night.css) | night.css（原型） | 2026-12-24 21:41:45 |
| [prototype/css/pages.css](../../prototype/css/pages.css) | pages.css（原型） | 2026-12-24 21:41:45 |
| [prototype/css/shell.css](../../prototype/css/shell.css) | shell.css（原型） | 2026-12-24 21:41:45 |
| [prototype/css/theme.css](../../prototype/css/theme.css) | theme.css（原型） | 2026-12-24 21:41:45 |
| [prototype/css/tokens.css](../../prototype/css/tokens.css) | tokens.css（原型） | 2026-12-24 21:41:45 |
| [prototype/css/training.css](../../prototype/css/training.css) | training.css（原型） | 2026-12-24 21:41:45 |
| [prototype/css/trends.css](../../prototype/css/trends.css) | trends.css（原型） | 2026-12-24 21:41:45 |
| [prototype/index.html](../../prototype/index.html) | index.html（原型） | 2026-12-24 21:41:45 |
| [prototype/js/account.js](../../prototype/js/account.js) | reset（原型） | 2026-12-24 21:41:45 |
| [prototype/js/app.js](../../prototype/js/app.js) | scaleFrame（原型） | 2026-12-24 21:41:45 |
| [prototype/js/audio.js](../../prototype/js/audio.js) | buildMix（原型） | 2026-12-24 21:41:45 |
| [prototype/js/data.js](../../prototype/js/data.js) | data.js（原型） | 2026-12-24 21:41:45 |
| [prototype/js/gallery.js](../../prototype/js/gallery.js) | showColors（原型） | 2026-12-24 21:41:45 |
| [prototype/js/icons.js](../../prototype/js/icons.js) | draw（原型） | 2026-12-24 21:41:45 |
| [prototype/js/journal.js](../../prototype/js/journal.js) | reset（原型） | 2026-12-24 21:41:45 |
| [prototype/js/modals.js](../../prototype/js/modals.js) | modals.js（原型） | 2026-12-24 21:41:45 |
| [prototype/js/night.js](../../prototype/js/night.js) | initial（原型） | 2026-12-24 21:41:45 |
| [prototype/js/pages.js](../../prototype/js/pages.js) | pages.js（原型） | 2026-12-24 21:41:45 |
| [prototype/js/state.js](../../prototype/js/state.js) | load（原型） | 2026-12-24 21:41:45 |
| [prototype/js/theme.js](../../prototype/js/theme.js) | sync（原型） | 2026-12-24 21:41:45 |
| [prototype/js/training.js](../../prototype/js/training.js) | week（原型） | 2026-12-24 21:41:45 |
| [prototype/js/trends.js](../../prototype/js/trends.js) | ribbon（原型） | 2026-12-24 21:41:45 |
| [prototype/start-preview.bat](../../prototype/start-preview.bat) | start-preview.bat（原型） | 2026-12-24 21:41:45 |
| [产品形象ip/motion/scene_sleep_deep.mp4](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/motion/scene_sleep_deep.mp4) | scene_sleep_deep.mp4（视频） | 2026-12-24 21:41:45 |
| [产品形象ip/raw_transparent/ip_aurora_phones.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_aurora_phones.png) | ip_aurora_phones.png（素材） | 2026-12-24 21:41:45 |
| [产品形象ip/raw_transparent/ip_aurora_phones_unlocked.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_aurora_phones_unlocked.png) | ip_aurora_phones_unlocked.png（素材） | 2026-12-24 21:41:45 |
| [产品形象ip/raw_transparent/ip_cloud_cap.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_cloud_cap.png) | ip_cloud_cap.png（素材） | 2026-12-24 21:41:45 |
| [产品形象ip/raw_transparent/ip_cloud_cap_unlocked.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_cloud_cap_unlocked.png) | ip_cloud_cap_unlocked.png（素材） | 2026-12-24 21:41:45 |
| [产品形象ip/raw_transparent/ip_master.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_master.png) | ip_master.png（素材） | 2026-12-24 21:41:45 |
| [产品形象ip/raw_transparent/ip_mood_greet.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_mood_greet.png) | ip_mood_greet.png（素材） | 2026-12-24 21:41:45 |
| [产品形象ip/raw_transparent/ip_mood_happy.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_mood_happy.png) | ip_mood_happy.png（素材） | 2026-12-24 21:41:45 |
| [产品形象ip/raw_transparent/ip_mood_victory.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_mood_victory.png) | ip_mood_victory.png（素材） | 2026-12-24 21:41:45 |
| [产品形象ip/raw_transparent/ip_sleep_drowsy.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_sleep_drowsy.png) | ip_sleep_drowsy.png（素材） | 2026-12-24 21:41:45 |
| [产品形象ip/raw_transparent/ip_sport_kettlebell.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_sport_kettlebell.png) | ip_sport_kettlebell.png（素材） | 2026-12-24 21:41:45 |
| [产品形象ip/raw_transparent/ip_sport_remind.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_sport_remind.png) | ip_sport_remind.png（素材） | 2026-12-24 21:41:45 |
| [产品形象ip/raw_transparent/ip_sport_rope.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_sport_rope.png) | ip_sport_rope.png（素材） | 2026-12-24 21:41:45 |
| [产品形象ip/raw_transparent/ip_sport_strength.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_sport_strength.png) | ip_sport_strength.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/raw_transparent/ip_sport_warmup.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_sport_warmup.png) | ip_sport_warmup.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/raw_transparent/ip_sport_win.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_sport_win.png) | ip_sport_win.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/raw_transparent/ip_state_empty.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_state_empty.png) | ip_state_empty.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/raw_transparent/ip_state_error.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_state_error.png) | ip_state_error.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/raw_transparent/ip_turnaround_back.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_turnaround_back.png) | ip_turnaround_back.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/raw_transparent/ip_turnaround_front.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_turnaround_front.png) | ip_turnaround_front.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/raw_transparent/ip_turnaround_side.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/raw_transparent/ip_turnaround_side.png) | ip_turnaround_side.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/scenes_raw/scene_sleep_deep.jpg](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/scenes_raw/scene_sleep_deep.jpg) | scene_sleep_deep.jpg（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/scenes_raw/scene_sleep_pillow.jpg](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/scenes_raw/scene_sleep_pillow.jpg) | scene_sleep_pillow.jpg（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/ui_raw/outfit_amber_headband.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_amber_headband.png) | outfit_amber_headband.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/ui_raw/outfit_aurora_phones.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_aurora_phones.png) | outfit_aurora_phones.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/ui_raw/outfit_aurora_phones_unlocked.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_aurora_phones_unlocked.png) | outfit_aurora_phones_unlocked.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/ui_raw/outfit_cloud_cap.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_cloud_cap.png) | outfit_cloud_cap.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/ui_raw/outfit_cloud_cap_unlocked.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_cloud_cap_unlocked.png) | outfit_cloud_cap_unlocked.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/ui_raw/outfit_moon_collar.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_moon_collar.png) | outfit_moon_collar.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/ui_raw/outfit_moon_pillow.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_moon_pillow.png) | outfit_moon_pillow.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/ui_raw/outfit_star_trophy.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/outfit_star_trophy.png) | outfit_star_trophy.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/ui_raw/workout_rope.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/workout_rope.png) | workout_rope.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/ui_raw/workout_run.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/workout_run.png) | workout_run.png（素材） | 2026-12-24 21:41:46 |
| [产品形象ip/ui_raw/workout_stretch.png](../../%E4%BA%A7%E5%93%81%E5%BD%A2%E8%B1%A1ip/ui_raw/workout_stretch.png) | workout_stretch.png（素材） | 2026-12-24 21:41:46 |
| [图标精修版/PRD_煤球运动睡眠助手_V1.0.md](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_V1.0.md) | 煤球运动睡眠助手 · V1.0 产品需求文档（素材） | 2026-12-24 21:41:46 |
| [图标精修版/PRD_煤球运动睡眠助手_图标精修版.html](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/PRD_%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B_%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88.html) | PRD_煤球运动睡眠助手_图标精修版.html（原型） | 2026-12-24 21:41:46 |
| [图标精修版/UI视觉交付总览_图标精修版.png](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/UI%E8%A7%86%E8%A7%89%E4%BA%A4%E4%BB%98%E6%80%BB%E8%A7%88_%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88.png) | UI视觉交付总览_图标精修版.png（素材） | 2026-12-24 21:41:46 |
| [图标精修版/煤球运动睡眠助手.html](../../%E5%9B%BE%E6%A0%87%E7%B2%BE%E4%BF%AE%E7%89%88/%E7%85%A4%E7%90%83%E8%BF%90%E5%8A%A8%E7%9D%A1%E7%9C%A0%E5%8A%A9%E6%89%8B.html) | 煤球运动睡眠助手.html（原型） | 2026-12-24 21:41:46 |

### 4 治理与协作规范

AGENTS / 所有权 / 协议

| 文件 | 用途 | 最近修改（北京时间） |
|---|---|---|
| [.agents/skills/ai-ip-to-ui-pipeline/SKILL.md](../../.agents/skills/ai-ip-to-ui-pipeline/SKILL.md) | AI IP-to-UI Commercial Design Pipeline (0 → 1)（文档） | 2026-12-24 21:41:44 |
| [.agents/skills/ai-ip-to-ui-pipeline/references/prompt_templates.md](../../.agents/skills/ai-ip-to-ui-pipeline/references/prompt_templates.md) | AI IP-to-UI Reusable Prompt Templates（文档） | 2026-12-24 21:41:44 |
| [.agents/skills/ai-ip-to-ui-pipeline/scripts/build_ui_showcase.py](../../.agents/skills/ai-ip-to-ui-pipeline/scripts/build_ui_showcase.py) | Render a high-resolution two-row commercial UI s（后端/脚本） | 2026-12-24 21:41:44 |
| [.agents/skills/ai-ip-to-ui-pipeline/scripts/optimize_miniprogram_assets.py](../../.agents/skills/ai-ip-to-ui-pipeline/scripts/optimize_miniprogram_assets.py) | Optimize transparent IP PNGs into uniform 512x51（后端/脚本） | 2026-12-24 21:41:44 |
| [.agents/skills/ai-ip-to-ui-pipeline/scripts/qa_contact_sheet.py](../../.agents/skills/ai-ip-to-ui-pipeline/scripts/qa_contact_sheet.py) | Generate dual-background (Light Mode + Dark Mode（后端/脚本） | 2026-12-24 21:41:44 |
| [.ai/OWNERSHIP.md](../../.ai/OWNERSHIP.md) | 文件所有权与审核归属（文档） | 2026-12-24 21:41:44 |
| [.ai/roles/backend.md](../../.ai/roles/backend.md) | Backend Engineer（文档） | 2026-12-24 21:41:44 |
| [.ai/roles/frontend.md](../../.ai/roles/frontend.md) | Frontend / Client Engineer（文档） | 2026-12-24 21:41:44 |
| [.ai/roles/qa.md](../../.ai/roles/qa.md) | QA / Verification Engineer（文档） | 2026-12-24 21:41:44 |
| [.ai/templates/ccr-template.md](../../.ai/templates/ccr-template.md) | CCR-xxx Contract Change Request（文档） | 2026-12-24 21:41:44 |
| [.ai/templates/reviewer-prompt.md](../../.ai/templates/reviewer-prompt.md) | reviewer-prompt（文档） | 2026-12-24 21:41:44 |
| [.ai/templates/task-start-prompt.md](../../.ai/templates/task-start-prompt.md) | task-start-prompt（文档） | 2026-12-24 21:41:44 |
| [.ai/templates/task-template.md](../../.ai/templates/task-template.md) | <TASK-ID> <Title>（文档） | 2026-12-24 21:41:44 |
| [.github/CODEOWNERS](../../.github/CODEOWNERS) | CODEOWNERS（文件） | 2026-12-24 21:41:44 |
| [.github/ISSUE_TEMPLATE/contract-change-request.yml](../../.github/ISSUE_TEMPLATE/contract-change-request.yml) | Contract Change Request（工作流/配置） | 2026-12-24 21:41:44 |
| [.github/ISSUE_TEMPLATE/engineering-task.yml](../../.github/ISSUE_TEMPLATE/engineering-task.yml) | Engineering Task（工作流/配置） | 2026-12-24 21:41:44 |
| [.github/ISSUE_TEMPLATE/qa-task.yml](../../.github/ISSUE_TEMPLATE/qa-task.yml) | QA Task（工作流/配置） | 2026-12-24 21:41:44 |
| [.github/PULL_REQUEST_TEMPLATE.md](../../.github/PULL_REQUEST_TEMPLATE.md) | PULL_REQUEST_TEMPLATE（文档） | 2026-12-24 21:41:44 |
| [AGENTS.md](../../AGENTS.md) | AGENTS.md — 煤球运动睡眠助手（mochi-fit-sleep）（文档） | 2026-12-24 21:41:44 |
| [FIRST-PROMPT.md](../../FIRST-PROMPT.md) | FIRST-PROMPT（文档） | 2026-12-24 21:41:44 |
| [HUMAN-CTO-GUIDE.md](../../HUMAN-CTO-GUIDE.md) | 人类 CTO 操作手册与沟通指南（文档） | 2026-12-24 21:41:44 |
| [START-NEW-PROJECT.md](../../START-NEW-PROJECT.md) | 新项目 15 分钟启动填空清单（文档） | 2026-12-24 21:41:44 |
| [WORK_EXECUTION_PROTOCOL.md](../../WORK_EXECUTION_PROTOCOL.md) | Work Execution Protocol（文档） | 2026-12-24 21:41:44 |

### 5 波次计划与台账

WORK_STATE / 台账 / 阻断

| 文件 | 用途 | 最近修改（北京时间） |
|---|---|---|
| [WORK_STATE.md](../../WORK_STATE.md) | Work State · 煤球运动睡眠助手（文档） | 2026-12-27 16:00:48 |
| [planning/AI_TEAM_OPERATING_MODEL.md](../../planning/AI_TEAM_OPERATING_MODEL.md) | AI Team Operating Model（文档） | 2026-12-24 21:41:45 |
| [planning/BLOCKED_QUEUE.md](../../planning/BLOCKED_QUEUE.md) | 阻断队列（文档） | 2026-12-26 22:44:24 |
| [planning/ISSUE_CATALOG.csv](../../planning/ISSUE_CATALOG.csv) | 任务主台账（台账/表格） | 2026-12-27 16:00:48 |
| [planning/OPEN_DECISIONS.md](../../planning/OPEN_DECISIONS.md) | 待决事项（文档） | 2026-12-27 16:00:48 |
| [planning/history/.gitkeep](../../planning/history/.gitkeep) | .gitkeep（文件） | 2026-12-24 21:41:45 |
| [planning/history/WORK_STATE-2026-12-17-v1.0.md](../../planning/history/WORK_STATE-2026-12-17-v1.0.md) | Work State（文档） | 2026-12-24 21:41:45 |
| [planning/issues/.gitkeep](../../planning/issues/.gitkeep) | .gitkeep（文件） | 2026-12-24 21:41:45 |

### 6 环境与工程脚本

构建 / Docker / 同步脚本

| 文件 | 用途 | 最近修改（北京时间） |
|---|---|---|
| [.gitignore](../../.gitignore) | .gitignore（文件） | 2026-12-24 21:41:44 |
| [backend/.gitignore](../../backend/.gitignore) | .gitignore（文件） | 2026-12-24 21:41:44 |
| [backend/Dockerfile](../../backend/Dockerfile) | Dockerfile（文件） | 2026-12-27 00:49:25 |
| [backend/README.md](../../backend/README.md) | APP-02 · 煤球运动睡眠助手服务端最小工程（文档） | 2026-12-24 21:41:44 |
| [backend/alembic.ini](../../backend/alembic.ini) | alembic.ini（文件） | 2026-12-24 21:41:44 |
| [backend/docker-compose.yml](../../backend/docker-compose.yml) | docker-compose.yml（工作流/配置） | 2026-12-27 00:49:25 |
| [backend/pyproject.toml](../../backend/pyproject.toml) | pyproject.toml（配置） | 2026-12-27 00:49:25 |
| [backend/uv.lock](../../backend/uv.lock) | uv.lock（文件） | 2026-12-27 00:49:25 |
| [frontend/.gitignore](../../frontend/.gitignore) | .gitignore（文件） | 2026-12-24 21:41:45 |
| [frontend/README.md](../../frontend/README.md) | APP-01 · 煤球运动睡眠助手双端最小工程（文档） | 2026-12-24 21:41:45 |
| [frontend/analysis_options.yaml](../../frontend/analysis_options.yaml) | analysis_options.yaml（配置） | 2026-12-24 21:41:45 |
| [frontend/docker/Dockerfile.builder](../../frontend/docker/Dockerfile.builder) | Dockerfile.builder（文件） | 2026-12-24 21:41:45 |
| [frontend/docker/gradle-init-mirrors.gradle](../../frontend/docker/gradle-init-mirrors.gradle) | gradle-init-mirrors.gradle（文件） | 2026-12-24 21:41:45 |
| [frontend/pubspec.lock](../../frontend/pubspec.lock) | pubspec.lock（文件） | 2026-12-24 21:41:45 |
| [frontend/pubspec.yaml](../../frontend/pubspec.yaml) | mochi_fit_sleep（配置） | 2026-12-24 21:41:45 |
| [scripts/Init-LocalGit.ps1](../../scripts/Init-LocalGit.ps1) | Init-LocalGit.ps1（运维脚本） | 2026-12-24 21:41:45 |
| [scripts/List-Worktrees.ps1](../../scripts/List-Worktrees.ps1) | List-Worktrees.ps1（运维脚本） | 2026-12-24 21:41:45 |
| [scripts/New-TaskWorktree.ps1](../../scripts/New-TaskWorktree.ps1) | New-TaskWorktree.ps1（运维脚本） | 2026-12-24 21:41:45 |
| [scripts/Remove-TaskWorktree.ps1](../../scripts/Remove-TaskWorktree.ps1) | Remove-TaskWorktree.ps1（运维脚本） | 2026-12-24 21:41:45 |

### 7 后端服务与迁移

FastAPI / SQLAlchemy / Alembic

| 文件 | 用途 | 最近修改（北京时间） |
|---|---|---|
| [backend/alembic/env.py](../../backend/alembic/env.py) | Alembic environment configured strictly from app（迁移） | 2026-12-24 21:41:44 |
| [backend/alembic/script.py.mako](../../backend/alembic/script.py.mako) | script.py.mako（迁移） | 2026-12-24 21:41:44 |
| [backend/alembic/versions/.gitkeep](../../backend/alembic/versions/.gitkeep) | .gitkeep（迁移） | 2026-12-24 21:41:44 |
| [backend/alembic/versions/0001_auth_consent_core.py](../../backend/alembic/versions/0001_auth_consent_core.py) | APP-09 auth, session, consent, wardrobe read, id（迁移） | 2026-12-24 21:41:44 |
| [backend/alembic/versions/0002_workouts_sleep_sessions.py](../../backend/alembic/versions/0002_workouts_sleep_sessions.py) | APP-11 workouts and sleep_sessions tables with C（迁移） | 2026-12-24 21:41:44 |
| [backend/alembic/versions/0003_journals.py](../../backend/alembic/versions/0003_journals.py) | APP-13 morning journals table with generated act（迁移） | 2026-12-24 21:41:44 |
| [backend/app/__init__.py](../../backend/app/__init__.py) | Minimal isolated backend scaffold package for mo（服务端） | 2026-12-24 21:41:44 |
| [backend/app/activity_service.py](../../backend/app/activity_service.py) | Domain service for APP-11: workouts, sleep sessi（服务端） | 2026-12-27 13:46:35 |
| [backend/app/auth_service.py](../../backend/app/auth_service.py) | Domain service for APP-09: auth, sessions, conse（服务端） | 2026-12-27 12:00:37 |
| [backend/app/config.py](../../backend/app/config.py) | Fail-closed configuration for the isolated mochi（服务端） | 2026-12-27 00:49:25 |
| [backend/app/db.py](../../backend/app/db.py) | Synchronous SQLAlchemy 2 engine and session help（服务端） | 2026-12-27 00:49:25 |
| [backend/app/deletion_worker.py](../../backend/app/deletion_worker.py) | Internal deletion rehearsal. No HTTP endpoint, s（服务端） | 2026-12-27 00:49:25 |
| [backend/app/errors.py](../../backend/app/errors.py) | Standard API error envelope and error code catal（服务端） | 2026-12-24 21:41:45 |
| [backend/app/journal_service.py](../../backend/app/journal_service.py) | Domain service for APP-13: morning journals with（服务端） | 2026-12-24 21:41:45 |
| [backend/app/logging_utils.py](../../backend/app/logging_utils.py) | Secret redaction utilities for logs and diagnost（服务端） | 2026-12-27 00:49:25 |
| [backend/app/main.py](../../backend/app/main.py) | FastAPI application factory with probes, APP-09 （服务端） | 2026-12-27 00:49:25 |
| [backend/app/models.py](../../backend/app/models.py) | SQLAlchemy 2 declarative models for APP-09 (core（服务端） | 2026-12-24 21:41:45 |
| [backend/app/ports.py](../../backend/app/ports.py) | External integration ports with fail-closed defa（服务端） | 2026-12-27 00:49:25 |
| [backend/app/providers.py](../../backend/app/providers.py) | Opt-in external adapters. No provider I/O at imp（服务端） | 2026-12-27 00:49:25 |
| [backend/app/routes_activity.py](../../backend/app/routes_activity.py) | Synchronous FastAPI routes for APP-11 workouts, （服务端） | 2026-12-24 21:41:45 |
| [backend/app/routes_auth.py](../../backend/app/routes_auth.py) | Synchronous FastAPI routes for APP-09 auth, sess（服务端） | 2026-12-24 21:41:45 |
| [backend/app/routes_journals.py](../../backend/app/routes_journals.py) | Synchronous FastAPI routes for APP-13 morning jo（服务端） | 2026-12-24 21:41:45 |
| [backend/app/schemas.py](../../backend/app/schemas.py) | Strict Pydantic request/response schemas aligned（服务端） | 2026-12-27 15:50:18 |
| [backend/app/security.py](../../backend/app/security.py) | Password hashing (Argon2id), opaque CSPRNG token（服务端） | 2026-12-24 21:41:45 |
| [backend/app/time_utils.py](../../backend/app/time_utils.py) | UTC millisecond clock and Asia/Shanghai (UTC+8, （服务端） | 2026-12-27 13:46:35 |

### 8 客户端与原生桥接

Flutter / Android / iOS

| 文件 | 用途 | 最近修改（北京时间） |
|---|---|---|
| [frontend/android/.gitignore](../../frontend/android/.gitignore) | .gitignore（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/app/build.gradle.kts](../../frontend/android/app/build.gradle.kts) | build.gradle.kts（原生桥接） | 2026-12-27 00:49:25 |
| [frontend/android/app/src/debug/AndroidManifest.xml](../../frontend/android/app/src/debug/AndroidManifest.xml) | AndroidManifest.xml（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/app/src/main/AndroidManifest.xml](../../frontend/android/app/src/main/AndroidManifest.xml) | AndroidManifest.xml（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/app/src/main/kotlin/com/mochi/fitsleep/mochi_fit_sleep/AndroidSecureStoreHelper.kt](../../frontend/android/app/src/main/kotlin/com/mochi/fitsleep/mochi_fit_sleep/AndroidSecureStoreHelper.kt) | AndroidSecureStoreHelper.kt（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/app/src/main/kotlin/com/mochi/fitsleep/mochi_fit_sleep/MainActivity.kt](../../frontend/android/app/src/main/kotlin/com/mochi/fitsleep/mochi_fit_sleep/MainActivity.kt) | MainActivity.kt（原生桥接） | 2026-12-26 20:06:19 |
| [frontend/android/app/src/main/kotlin/com/mochi/fitsleep/mochi_fit_sleep/SleepAudioService.kt](../../frontend/android/app/src/main/kotlin/com/mochi/fitsleep/mochi_fit_sleep/SleepAudioService.kt) | SleepAudioService.kt（原生桥接） | 2026-12-26 20:06:19 |
| [frontend/android/app/src/main/res/drawable-v21/launch_background.xml](../../frontend/android/app/src/main/res/drawable-v21/launch_background.xml) | launch_background.xml（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/app/src/main/res/drawable/launch_background.xml](../../frontend/android/app/src/main/res/drawable/launch_background.xml) | launch_background.xml（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/app/src/main/res/mipmap-hdpi/ic_launcher.png](../../frontend/android/app/src/main/res/mipmap-hdpi/ic_launcher.png) | ic_launcher.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/app/src/main/res/mipmap-mdpi/ic_launcher.png](../../frontend/android/app/src/main/res/mipmap-mdpi/ic_launcher.png) | ic_launcher.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/app/src/main/res/mipmap-xhdpi/ic_launcher.png](../../frontend/android/app/src/main/res/mipmap-xhdpi/ic_launcher.png) | ic_launcher.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png](../../frontend/android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png) | ic_launcher.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png](../../frontend/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png) | ic_launcher.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/app/src/main/res/values-night/styles.xml](../../frontend/android/app/src/main/res/values-night/styles.xml) | styles.xml（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/app/src/main/res/values/styles.xml](../../frontend/android/app/src/main/res/values/styles.xml) | styles.xml（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/app/src/profile/AndroidManifest.xml](../../frontend/android/app/src/profile/AndroidManifest.xml) | AndroidManifest.xml（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/build.gradle.kts](../../frontend/android/build.gradle.kts) | build.gradle.kts（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/gradle.properties](../../frontend/android/gradle.properties) | gradle.properties（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/gradle/wrapper/gradle-wrapper.properties](../../frontend/android/gradle/wrapper/gradle-wrapper.properties) | gradle-wrapper.properties（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/android/settings.gradle.kts](../../frontend/android/settings.gradle.kts) | settings.gradle.kts（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/assets/images/ip_aurora_phones_unlocked.webp](../../frontend/assets/images/ip_aurora_phones_unlocked.webp) | ip_aurora_phones_unlocked.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/ip_cloud_cap_unlocked.webp](../../frontend/assets/images/ip_cloud_cap_unlocked.webp) | ip_cloud_cap_unlocked.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/ip_master.webp](../../frontend/assets/images/ip_master.webp) | ip_master.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/ip_mood_greet.webp](../../frontend/assets/images/ip_mood_greet.webp) | ip_mood_greet.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/ip_mood_happy.webp](../../frontend/assets/images/ip_mood_happy.webp) | ip_mood_happy.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/ip_mood_victory.webp](../../frontend/assets/images/ip_mood_victory.webp) | ip_mood_victory.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/ip_sleep_drowsy.webp](../../frontend/assets/images/ip_sleep_drowsy.webp) | ip_sleep_drowsy.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/ip_sport_kettlebell.webp](../../frontend/assets/images/ip_sport_kettlebell.webp) | ip_sport_kettlebell.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/ip_sport_remind.webp](../../frontend/assets/images/ip_sport_remind.webp) | ip_sport_remind.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/ip_sport_rope.webp](../../frontend/assets/images/ip_sport_rope.webp) | ip_sport_rope.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/ip_sport_strength.webp](../../frontend/assets/images/ip_sport_strength.webp) | ip_sport_strength.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/ip_sport_warmup.webp](../../frontend/assets/images/ip_sport_warmup.webp) | ip_sport_warmup.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/ip_sport_win.webp](../../frontend/assets/images/ip_sport_win.webp) | ip_sport_win.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/ip_state_empty.webp](../../frontend/assets/images/ip_state_empty.webp) | ip_state_empty.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/outfit_amber_headband.webp](../../frontend/assets/images/outfit_amber_headband.webp) | outfit_amber_headband.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/outfit_aurora_phones_unlocked.webp](../../frontend/assets/images/outfit_aurora_phones_unlocked.webp) | outfit_aurora_phones_unlocked.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/outfit_cloud_cap_unlocked.webp](../../frontend/assets/images/outfit_cloud_cap_unlocked.webp) | outfit_cloud_cap_unlocked.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/outfit_moon_collar.webp](../../frontend/assets/images/outfit_moon_collar.webp) | outfit_moon_collar.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/outfit_moon_pillow.webp](../../frontend/assets/images/outfit_moon_pillow.webp) | outfit_moon_pillow.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/outfit_star_trophy.webp](../../frontend/assets/images/outfit_star_trophy.webp) | outfit_star_trophy.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/scene_sleep_deep.webp](../../frontend/assets/images/scene_sleep_deep.webp) | scene_sleep_deep.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/scene_sleep_pillow.webp](../../frontend/assets/images/scene_sleep_pillow.webp) | scene_sleep_pillow.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/workout_rope.webp](../../frontend/assets/images/workout_rope.webp) | workout_rope.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/workout_run.webp](../../frontend/assets/images/workout_run.webp) | workout_run.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/assets/images/workout_stretch.webp](../../frontend/assets/images/workout_stretch.webp) | workout_stretch.webp（素材） | 2026-12-24 21:41:45 |
| [frontend/ios/.gitignore](../../frontend/ios/.gitignore) | .gitignore（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Flutter/AppFrameworkInfo.plist](../../frontend/ios/Flutter/AppFrameworkInfo.plist) | AppFrameworkInfo.plist（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Flutter/Debug.xcconfig](../../frontend/ios/Flutter/Debug.xcconfig) | Debug.xcconfig（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Flutter/Release.xcconfig](../../frontend/ios/Flutter/Release.xcconfig) | Release.xcconfig（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner.xcodeproj/project.pbxproj](../../frontend/ios/Runner.xcodeproj/project.pbxproj) | project.pbxproj（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner.xcodeproj/project.xcworkspace/contents.xcworkspacedata](../../frontend/ios/Runner.xcodeproj/project.xcworkspace/contents.xcworkspacedata) | contents.xcworkspacedata（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist](../../frontend/ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist) | IDEWorkspaceChecks.plist（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings](../../frontend/ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings) | WorkspaceSettings.xcsettings（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme](../../frontend/ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme) | Runner.xcscheme（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner.xcworkspace/contents.xcworkspacedata](../../frontend/ios/Runner.xcworkspace/contents.xcworkspacedata) | contents.xcworkspacedata（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist](../../frontend/ios/Runner.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist) | IDEWorkspaceChecks.plist（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings](../../frontend/ios/Runner.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings) | WorkspaceSettings.xcsettings（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/AppDelegate.swift](../../frontend/ios/Runner/AppDelegate.swift) | AppDelegate.swift（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json) | Contents.json（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024%401x.png) | Icon-App-1024x1024@1x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@1x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20%401x.png) | Icon-App-20x20@1x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@2x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20%402x.png) | Icon-App-20x20@2x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@3x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20%403x.png) | Icon-App-20x20@3x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@1x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29%401x.png) | Icon-App-29x29@1x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@2x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29%402x.png) | Icon-App-29x29@2x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@3x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29%403x.png) | Icon-App-29x29@3x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@1x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40%401x.png) | Icon-App-40x40@1x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@2x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40%402x.png) | Icon-App-40x40@2x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@3x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40%403x.png) | Icon-App-40x40@3x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@2x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60%402x.png) | Icon-App-60x60@2x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@3x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60%403x.png) | Icon-App-60x60@3x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@1x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76%401x.png) | Icon-App-76x76@1x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@2x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76%402x.png) | Icon-App-76x76@2x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-83.5x83.5@2x.png](../../frontend/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-83.5x83.5%402x.png) | Icon-App-83.5x83.5@2x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/Contents.json](../../frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/Contents.json) | Contents.json（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage.png](../../frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage.png) | LaunchImage.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@2x.png](../../frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage%402x.png) | LaunchImage@2x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@3x.png](../../frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage%403x.png) | LaunchImage@3x.png（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md](../../frontend/ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md) | Launch Screen Assets（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Base.lproj/LaunchScreen.storyboard](../../frontend/ios/Runner/Base.lproj/LaunchScreen.storyboard) | LaunchScreen.storyboard（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Base.lproj/Main.storyboard](../../frontend/ios/Runner/Base.lproj/Main.storyboard) | Main.storyboard（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Info.plist](../../frontend/ios/Runner/Info.plist) | Info.plist（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/Runner-Bridging-Header.h](../../frontend/ios/Runner/Runner-Bridging-Header.h) | Runner-Bridging-Header.h（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/Runner/SceneDelegate.swift](../../frontend/ios/Runner/SceneDelegate.swift) | SceneDelegate.swift（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/ios/RunnerTests/RunnerTests.swift](../../frontend/ios/RunnerTests/RunnerTests.swift) | RunnerTests.swift（原生桥接） | 2026-12-24 21:41:45 |
| [frontend/lib/app/mochi_app.dart](../../frontend/lib/app/mochi_app.dart) | MainTab（客户端/Dart） | 2026-12-27 15:50:18 |
| [frontend/lib/core/audio/sleep_audio_controller.dart](../../frontend/lib/core/audio/sleep_audio_controller.dart) | SleepAudioController（客户端/Dart） | 2026-12-27 15:50:18 |
| [frontend/lib/core/audio/sleep_audio_engine.dart](../../frontend/lib/core/audio/sleep_audio_engine.dart) | SleepEngineEventType（客户端/Dart） | 2026-12-26 20:06:19 |
| [frontend/lib/core/audio/sleep_audio_models.dart](../../frontend/lib/core/audio/sleep_audio_models.dart) | SleepTrackSourceKind（客户端/Dart） | 2026-12-27 15:50:18 |
| [frontend/lib/core/auth/auth_controller.dart](../../frontend/lib/core/auth/auth_controller.dart) | AuthTransitionReason（客户端/Dart） | 2026-12-27 12:00:37 |
| [frontend/lib/core/auth/auth_models.dart](../../frontend/lib/core/auth/auth_models.dart) | MochiApiConfig（客户端/Dart） | 2026-12-27 00:49:25 |
| [frontend/lib/core/auth/auth_platform_bridge.dart](../../frontend/lib/core/auth/auth_platform_bridge.dart) | AppleSignInBridgeResult（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/core/auth/auth_secure_store.dart](../../frontend/lib/core/auth/auth_secure_store.dart) | AuthSecureStore（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/core/auth/mochi_auth_gateway.dart](../../frontend/lib/core/auth/mochi_auth_gateway.dart) | MochiAuthGateway（客户端/Dart） | 2026-12-27 00:49:25 |
| [frontend/lib/core/auth/mochi_sha256.dart](../../frontend/lib/core/auth/mochi_sha256.dart) | MochiAuthCrypto（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/core/journal/journal_controller.dart](../../frontend/lib/core/journal/journal_controller.dart) | JournalController（客户端/Dart） | 2026-12-27 15:50:18 |
| [frontend/lib/core/journal/journal_models.dart](../../frontend/lib/core/journal/journal_models.dart) | JournalMood（客户端/Dart） | 2026-12-27 15:50:18 |
| [frontend/lib/core/journal/mochi_journal_gateway.dart](../../frontend/lib/core/journal/mochi_journal_gateway.dart) | MochiJournalGateway（客户端/Dart） | 2026-12-27 00:49:25 |
| [frontend/lib/core/journal/pending_journal_write.dart](../../frontend/lib/core/journal/pending_journal_write.dart) | PendingJournalWrite（客户端/Dart） | 2026-12-27 13:46:35 |
| [frontend/lib/core/session/session_auth_state.dart](../../frontend/lib/core/session/session_auth_state.dart) | ConsentSnapshotModel（客户端/Dart） | 2026-12-27 12:00:37 |
| [frontend/lib/core/storage/local_kv_store.dart](../../frontend/lib/core/storage/local_kv_store.dart) | DeviceStoreException（客户端/Dart） | 2026-12-26 20:06:19 |
| [frontend/lib/core/sync/mochi_records_gateway.dart](../../frontend/lib/core/sync/mochi_records_gateway.dart) | MochiRecordsGateway（客户端/Dart） | 2026-12-27 00:49:25 |
| [frontend/lib/core/sync/records_models.dart](../../frontend/lib/core/sync/records_models.dart) | WorkoutEndReason（客户端/Dart） | 2026-12-27 15:50:18 |
| [frontend/lib/core/sync/records_sync_controller.dart](../../frontend/lib/core/sync/records_sync_controller.dart) | RecordsSyncController（客户端/Dart） | 2026-12-27 15:50:18 |
| [frontend/lib/core/theme/mochi_theme.dart](../../frontend/lib/core/theme/mochi_theme.dart) | MochiThemeTokens（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/core/theme/theme_controller.dart](../../frontend/lib/core/theme/theme_controller.dart) | ThemePreference（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/core/time/beijing_clock.dart](../../frontend/lib/core/time/beijing_clock.dart) | AppClock（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/core/widgets/mochi_asset_image.dart](../../frontend/lib/core/widgets/mochi_asset_image.dart) | MochiAssetImage（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/core/widgets/mochi_floating_tabbar.dart](../../frontend/lib/core/widgets/mochi_floating_tabbar.dart) | MochiFloatingTabbar（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/core/widgets/mochi_icons.dart](../../frontend/lib/core/widgets/mochi_icons.dart) | MochiIconName（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/core/widgets/mochi_surfaces.dart](../../frontend/lib/core/widgets/mochi_surfaces.dart) | MochiPageBackdrop（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/features/auth/account_security_page.dart](../../frontend/lib/features/auth/account_security_page.dart) | AccountSecurityPage（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/features/auth/auth_entry_page.dart](../../frontend/lib/features/auth/auth_entry_page.dart) | _AuthTabMode（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/features/auth/data_privacy_page.dart](../../frontend/lib/features/auth/data_privacy_page.dart) | DataPrivacyPage（客户端/Dart） | 2026-12-27 13:46:35 |
| [frontend/lib/features/auth/deletion_status_page.dart](../../frontend/lib/features/auth/deletion_status_page.dart) | DeletionStatusPage（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/features/home/home_controller.dart](../../frontend/lib/features/home/home_controller.dart) | MochiCompanionLook（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/features/home/home_page.dart](../../frontend/lib/features/home/home_page.dart) | HomePage（客户端/Dart） | 2026-12-27 13:46:35 |
| [frontend/lib/features/home/home_slot_resolver.dart](../../frontend/lib/features/home/home_slot_resolver.dart) | HomeHeroKind（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/features/profile/profile_page.dart](../../frontend/lib/features/profile/profile_page.dart) | ProfilePage（客户端/Dart） | 2026-12-27 13:46:35 |
| [frontend/lib/features/records/records_history_page.dart](../../frontend/lib/features/records/records_history_page.dart) | RecordsHistoryPage（客户端/Dart） | 2026-12-27 15:50:18 |
| [frontend/lib/features/sleep/journal_seven_day_strip.dart](../../frontend/lib/features/sleep/journal_seven_day_strip.dart) | JournalSevenDayStrip（客户端/Dart） | 2026-12-27 13:46:35 |
| [frontend/lib/features/sleep/sleep_overview_page.dart](../../frontend/lib/features/sleep/sleep_overview_page.dart) | SleepOverviewPage（客户端/Dart） | 2026-12-27 13:46:35 |
| [frontend/lib/features/sleep/sleep_player_page.dart](../../frontend/lib/features/sleep/sleep_player_page.dart) | SleepPlayerPage（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/features/sleep/sleep_report_preview_page.dart](../../frontend/lib/features/sleep/sleep_report_preview_page.dart) | SleepReportPreviewPage（客户端/Dart） | 2026-12-27 15:50:18 |
| [frontend/lib/features/sport/sport_page.dart](../../frontend/lib/features/sport/sport_page.dart) | SportPage（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/features/theme/theme_mode_sheet.dart](../../frontend/lib/features/theme/theme_mode_sheet.dart) | _ThemeOptionTile（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/features/wardrobe/wardrobe_preview_page.dart](../../frontend/lib/features/wardrobe/wardrobe_preview_page.dart) | _OutfitPreviewItem（客户端/Dart） | 2026-12-24 21:41:45 |
| [frontend/lib/features/workout/sport_timer_page.dart](../../frontend/lib/features/workout/sport_timer_page.dart) | SportTimerPage（客户端/Dart） | 2026-12-26 20:06:19 |
| [frontend/lib/features/workout/workout_controller.dart](../../frontend/lib/features/workout/workout_controller.dart) | WorkoutController（客户端/Dart） | 2026-12-27 15:50:18 |
| [frontend/lib/features/workout/workout_models.dart](../../frontend/lib/features/workout/workout_models.dart) | WorkoutType（客户端/Dart） | 2026-12-27 15:50:18 |
| [frontend/lib/main.dart](../../frontend/lib/main.dart) | main.dart（客户端/Dart） | 2026-12-24 21:41:45 |

### 9 测试与质量门禁

单测 / 并发 / 架构隔离门禁

| 文件 | 用途 | 最近修改（北京时间） |
|---|---|---|
| [backend/tests/__init__.py](../../backend/tests/__init__.py) | Isolated backend scaffold test package.（测试） | 2026-12-24 21:41:45 |
| [backend/tests/conftest.py](../../backend/tests/conftest.py) | Isolated MySQL 8.4 fixtures for APP-02 integrati（测试） | 2026-12-24 21:41:45 |
| [backend/tests/test_activity_wardrobe_app11.py](../../backend/tests/test_activity_wardrobe_app11.py) | Integration, boundary, and dual-connection MySQL（测试） | 2026-12-27 15:50:18 |
| [backend/tests/test_app_scaffold.py](../../backend/tests/test_app_scaffold.py) | Integration and contract boundary tests for APP-（测试） | 2026-12-24 21:41:45 |
| [backend/tests/test_auth_consent_app09.py](../../backend/tests/test_auth_consent_app09.py) | Integration & concurrency tests for APP-09 auth,（测试） | 2026-12-27 12:00:37 |
| [backend/tests/test_deletion_worker.py](../../backend/tests/test_deletion_worker.py) | Rehearse real accepted requests against disposab（测试） | 2026-12-27 00:49:25 |
| [backend/tests/test_journals_review_app13.py](../../backend/tests/test_journals_review_app13.py) | Integration, boundary, and dual-connection MySQL（测试） | 2026-12-27 13:46:35 |
| [backend/tests/test_privacy_logging.py](../../backend/tests/test_privacy_logging.py) | Privacy regression tests for diagnostics, format（测试） | 2026-12-27 00:49:25 |
| [backend/tests/test_providers.py](../../backend/tests/test_providers.py) | No real provider endpoints, credentials or users（测试） | 2026-12-27 00:49:25 |
| [docs/07-testing/README.md](../../docs/07-testing/README.md) | 测试矩阵（文档） | 2026-12-24 21:41:45 |
| [docs/08-engineering/README.md](../../docs/08-engineering/README.md) | 08-engineering — 工程规范与门禁说明（文档） | 2026-12-24 21:41:45 |
| [e2e/app/check_audio_source.py](../../e2e/app/check_audio_source.py) | Offline preflight for a proposed mono PCM loop. （测试） | 2026-12-27 00:49:25 |
| [e2e/app/inspect_apk.py](../../e2e/app/inspect_apk.py) | APP-16: inspect a built Android test APK. Never （测试） | 2026-12-27 00:49:25 |
| [e2e/app/inspect_ios.py](../../e2e/app/inspect_ios.py) | APP-16: inspect an unpacked Flutter device build（测试） | 2026-12-26 22:35:53 |
| [e2e/app/live_gateways.dart](../../e2e/app/live_gateways.dart) | live_gateways.dart（测试） | 2026-12-27 12:00:37 |
| [e2e/app/live_queue_test.dart](../../e2e/app/live_queue_test.dart) | _Clock（测试） | 2026-12-27 15:50:18 |
| [e2e/app/recovery_drill.py](../../e2e/app/recovery_drill.py) | Bounded synthetic load and in-memory restore che（测试） | 2026-12-27 00:49:25 |
| [e2e/app/test_audio_source.py](../../e2e/app/test_audio_source.py) | test_audio_source.py（测试） | 2026-12-27 00:49:25 |
| [e2e/app/test_dual_account_e2e.py](../../e2e/app/test_dual_account_e2e.py) | APP-16: Isolated MySQL 8.4 migration rollback dr（测试） | 2026-12-27 12:00:37 |
| [e2e/app/test_inspect_apk.py](../../e2e/app/test_inspect_apk.py) | APP-16 negative fixtures. Run via python -B -m u（测试） | 2026-12-27 00:49:25 |
| [e2e/app/test_inspect_ios.py](../../e2e/app/test_inspect_ios.py) | Synthetic bundle fixtures exercise the scanner, （测试） | 2026-12-26 22:35:53 |
| [e2e/app/verify_contracts_and_release.py](../../e2e/app/verify_contracts_and_release.py) | APP-16: OpenAPI 3.1 <-> FastAPI route parity, fa（测试） | 2026-12-24 21:41:45 |
| [e2e/ble/android/README.md](../../e2e/ble/android/README.md) | APP-06 · Android 标准心率离线验证（测试） | 2026-12-26 20:05:32 |
| [e2e/ble/android/src/AndroidProbe.java](../../e2e/ble/android/src/AndroidProbe.java) | AndroidProbe.java（测试） | 2026-12-26 20:05:32 |
| [e2e/ble/android/src/HeartRateMeasurement.java](../../e2e/ble/android/src/HeartRateMeasurement.java) | HeartRateMeasurement.java（测试） | 2026-12-26 20:05:32 |
| [e2e/ble/android/test/ProbeTest.java](../../e2e/ble/android/test/ProbeTest.java) | ProbeTest.java（测试） | 2026-12-26 20:05:32 |
| [e2e/ble/android/verify.py](../../e2e/ble/android/verify.py) | Compile and run the isolated synthetic Android p（测试） | 2026-12-26 20:05:32 |
| [e2e/ble/ios/.gitignore](../../e2e/ble/ios/.gitignore) | .gitignore（测试） | 2026-12-26 20:05:32 |
| [e2e/ble/ios/Package.swift](../../e2e/ble/ios/Package.swift) | Package.swift（测试） | 2026-12-26 20:05:32 |
| [e2e/ble/ios/README.md](../../e2e/ble/ios/README.md) | APP-05 · iOS 心率通知离线回放（测试） | 2026-12-26 20:05:32 |
| [e2e/ble/ios/Sources/HRSProbe/Fixture.swift](../../e2e/ble/ios/Sources/HRSProbe/Fixture.swift) | Fixture.swift（测试） | 2026-12-26 20:05:32 |
| [e2e/ble/ios/Sources/HRSProbe/Measurement.swift](../../e2e/ble/ios/Sources/HRSProbe/Measurement.swift) | Measurement.swift（测试） | 2026-12-26 20:05:32 |
| [e2e/ble/ios/Sources/HRSProbe/ReplayProbe.swift](../../e2e/ble/ios/Sources/HRSProbe/ReplayProbe.swift) | ReplayProbe.swift（测试） | 2026-12-26 20:05:32 |
| [e2e/ble/ios/Sources/ReplayCLI/main.swift](../../e2e/ble/ios/Sources/ReplayCLI/main.swift) | main.swift（测试） | 2026-12-26 20:05:32 |
| [e2e/ble/ios/Tests/HRSProbeTests/MeasurementTests.swift](../../e2e/ble/ios/Tests/HRSProbeTests/MeasurementTests.swift) | MeasurementTests.swift（测试） | 2026-12-26 20:05:32 |
| [e2e/ble/ios/Tests/HRSProbeTests/ReplayProbeTests.swift](../../e2e/ble/ios/Tests/HRSProbeTests/ReplayProbeTests.swift) | ReplayProbeTests.swift（测试） | 2026-12-26 20:05:32 |
| [e2e/gates/check_architecture_and_isolation.py](../../e2e/gates/check_architecture_and_isolation.py) | Architecture boundary, release isolation, and Op（测试） | 2026-12-24 21:41:45 |
| [e2e/gates/policy.json](../../e2e/gates/policy.json) | policy.json（测试） | 2026-12-24 21:41:45 |
| [e2e/gates/test_gates.py](../../e2e/gates/test_gates.py) | Positive and independent negative tests for APP-（测试） | 2026-12-24 21:41:45 |
| [frontend/test/auth_controller_test.dart](../../frontend/test/auth_controller_test.dart) | auth_controller_test.dart（测试） | 2026-12-27 12:00:37 |
| [frontend/test/auth_http_gateway_and_crypto_test.dart](../../frontend/test/auth_http_gateway_and_crypto_test.dart) | auth_http_gateway_and_crypto_test.dart（测试） | 2026-12-27 00:49:25 |
| [frontend/test/auth_ui_widget_test.dart](../../frontend/test/auth_ui_widget_test.dart) | auth_ui_widget_test.dart（测试） | 2026-12-24 21:41:45 |
| [frontend/test/beijing_clock_and_home_slot_test.dart](../../frontend/test/beijing_clock_and_home_slot_test.dart) | beijing_clock_and_home_slot_test.dart（测试） | 2026-12-24 21:41:45 |
| [frontend/test/guest_layout_matrix_test.dart](../../frontend/test/guest_layout_matrix_test.dart) | guest_layout_matrix_test.dart（测试） | 2026-12-27 00:49:25 |
| [frontend/test/helpers/fake_clock.dart](../../frontend/test/helpers/fake_clock.dart) | FakeAppClock（测试） | 2026-12-24 21:41:45 |
| [frontend/test/helpers/fake_sleep_audio_engine.dart](../../frontend/test/helpers/fake_sleep_audio_engine.dart) | FakeSleepAudioEngine（测试） | 2026-12-24 21:41:45 |
| [frontend/test/helpers/stub_auth_gateway.dart](../../frontend/test/helpers/stub_auth_gateway.dart) | StubAuthPlatformBridge（测试） | 2026-12-27 12:00:37 |
| [frontend/test/helpers/stub_journal_gateway.dart](../../frontend/test/helpers/stub_journal_gateway.dart) | StubMochiJournalGateway（测试） | 2026-12-27 12:00:37 |
| [frontend/test/helpers/stub_records_gateway.dart](../../frontend/test/helpers/stub_records_gateway.dart) | _StoredWorkout（测试） | 2026-12-27 13:46:35 |
| [frontend/test/journal_controller_test.dart](../../frontend/test/journal_controller_test.dart) | _FullStore（测试） | 2026-12-27 15:50:18 |
| [frontend/test/journal_ui_widget_test.dart](../../frontend/test/journal_ui_widget_test.dart) | journal_ui_widget_test.dart（测试） | 2026-12-27 15:50:18 |
| [frontend/test/records_cancel_test.dart](../../frontend/test/records_cancel_test.dart) | _QueueStore（测试） | 2026-12-27 15:50:18 |
| [frontend/test/records_consent_recovery_test.dart](../../frontend/test/records_consent_recovery_test.dart) | _QueueStore（测试） | 2026-12-26 22:35:53 |
| [frontend/test/records_queue_isolation_test.dart](../../frontend/test/records_queue_isolation_test.dart) | _SlowQueueStore（测试） | 2026-12-27 12:00:37 |
| [frontend/test/records_sync_controller_test.dart](../../frontend/test/records_sync_controller_test.dart) | records_sync_controller_test.dart（测试） | 2026-12-26 22:35:53 |
| [frontend/test/records_ui_widget_test.dart](../../frontend/test/records_ui_widget_test.dart) | records_ui_widget_test.dart（测试） | 2026-12-24 21:41:45 |
| [frontend/test/revocation_app_test.dart](../../frontend/test/revocation_app_test.dart) | revocation_app_test.dart（测试） | 2026-12-27 15:50:18 |
| [frontend/test/shared_storage_test.dart](../../frontend/test/shared_storage_test.dart) | shared_storage_test.dart（测试） | 2026-12-26 20:06:19 |
| [frontend/test/sleep_audio_controller_test.dart](../../frontend/test/sleep_audio_controller_test.dart) | sleep_audio_controller_test.dart（测试） | 2026-12-24 21:41:45 |
| [frontend/test/sleep_audio_races_test.dart](../../frontend/test/sleep_audio_races_test.dart) | _DelayedEngine（测试） | 2026-12-27 15:50:18 |
| [frontend/test/sleep_audio_widget_test.dart](../../frontend/test/sleep_audio_widget_test.dart) | sleep_audio_widget_test.dart（测试） | 2026-12-24 21:41:45 |
| [frontend/test/theme_controller_test.dart](../../frontend/test/theme_controller_test.dart) | theme_controller_test.dart（测试） | 2026-12-24 21:41:45 |
| [frontend/test/widget_test.dart](../../frontend/test/widget_test.dart) | widget_test.dart（测试） | 2026-12-24 21:41:45 |
| [frontend/test/workout_controller_test.dart](../../frontend/test/workout_controller_test.dart) | workout_controller_test.dart（测试） | 2026-12-27 15:50:18 |
| [frontend/test/workout_settlement_test.dart](../../frontend/test/workout_settlement_test.dart) | _DelayedStore（测试） | 2026-12-27 15:50:18 |

### 10 CI 与预览流水线

GitHub Actions / iOS 预览

| 文件 | 用途 | 最近修改（北京时间） |
|---|---|---|
| [.github/workflows/ci.yml](../../.github/workflows/ci.yml) | CI 工作流（CI 配置） | 2026-12-27 00:49:25 |
| [docs/09-deployment/README.md](../../docs/09-deployment/README.md) | 09-deployment — 上线部署与回滚手册（文档） | 2026-12-24 21:41:45 |

### 11 验收报告与证据

任务验证 / 真机表 / 签核单

| 文件 | 用途 | 最近修改（北京时间） |
|---|---|---|
| [planning/progress/2026-12-18/APP-01/verification.md](../../planning/progress/2026-12-18/APP-01/verification.md) | APP-01 验证记录 · 双端最小工程（方案 A · Docker 容器构建）（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/APP-02/verification.md](../../planning/progress/2026-12-18/APP-02/verification.md) | APP-02 验证记录 · 服务端最小工程（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/APP-03/verification.md](../../planning/progress/2026-12-18/APP-03/verification.md) | 在 F:\chongwu\wt-app-03 执行（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/APP-04/verification.md](../../planning/progress/2026-12-18/APP-04/verification.md) | 在 F:\chongwu\wt-app-04 执行（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/APP-07/verification.md](../../planning/progress/2026-12-18/APP-07/verification.md) | APP-07 验证记录 · 游客首页与运动计时（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/E2E-REPORT.md) | 煤球 App 概念稿 · 离线浏览器验证记录（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md](../../planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md) | 双端 App 图集与视觉复核（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md](../../planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md) | 煤球 App 夜间模式设计图 · 2026-12-18（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/canvas-sync/verification.md](../../planning/progress/2026-12-18/canvas-sync/verification.md) | 研发画布自动同步验证（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/p1-app/README.md](../../planning/progress/2026-12-18/p1-app/README.md) | P1 · 双端 App 研发准备（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/p1-app/verification.md](../../planning/progress/2026-12-18/p1-app/verification.md) | P1 复核记录（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/wave1/README.md](../../planning/progress/2026-12-18/wave1/README.md) | 第一批研发排期与基线复核（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-19/APP-08/verification.md](../../planning/progress/2026-12-19/APP-08/verification.md) | APP-08 验证记录 · 并发音频与锁屏验证（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-20/APP-08/device-test-sheet.md](../../planning/progress/2026-12-20/APP-08/device-test-sheet.md) | APP-08 真机实测记录表（Q01 / C09 / C10，附 APP-07 E07 顺带复核（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-20/APP-09/README.md](../../planning/progress/2026-12-20/APP-09/README.md) | APP-09 · 登录与授权服务实施与验证记录（2026-12-20）（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-20/APP-11/README.md](../../planning/progress/2026-12-20/APP-11/README.md) | APP-11 · 活动保存与衣橱权益验证证据（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-20/gh/signoff-checklist.md](../../planning/progress/2026-12-20/gh/signoff-checklist.md) | GH 门禁人工签核表（APP-05 / APP-06 手环验证前置）（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-21/APP-10/README.md](../../planning/progress/2026-12-21/APP-10/README.md) | APP-10 · 客户端账号与隐私 交付与验收证据（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-21/APP-13/README.md](../../planning/progress/2026-12-21/APP-13/README.md) | APP-13 · 晨记和回顾服务验证证据（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-24/APP-12/README.md](../../planning/progress/2026-12-24/APP-12/README.md) | APP-12 · 记录同步与结果展示 交付与验收证据（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-24/APP-14/README.md](../../planning/progress/2026-12-24/APP-14/README.md) | APP-14 实施与验证证据（晨记编辑与七日趋势）（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-24/APP-16/README.md](../../planning/progress/2026-12-24/APP-16/README.md) | APP-16 基础闭环集成验收报告（阶段性自动化验收，**禁止据此直接发布**）（验收证据） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-26/APP-15/README.md](../../planning/progress/2026-12-26/APP-15/README.md) | APP-15 · 六组手环证据预审（验收证据） | 2026-12-26 20:05:32 |
| [planning/progress/2026-12-26/APP-16-recovery/README.md](../../planning/progress/2026-12-26/APP-16-recovery/README.md) | APP-08、APP-16 · 暂停结算和撤回重试（验收证据） | 2026-12-26 22:35:53 |
| [planning/progress/2026-12-26/APP-16/README.md](../../planning/progress/2026-12-26/APP-16/README.md) | 运动、助眠与记录同步联合回归（验收证据） | 2026-12-26 20:09:06 |
| [planning/progress/2026-12-26/PR-21/README.md](../../planning/progress/2026-12-26/PR-21/README.md) | PR #21 合并与全量 CI 记录（验收证据） | 2026-12-26 22:35:53 |
| [planning/progress/2026-12-26/PR-23/README.md](../../planning/progress/2026-12-26/PR-23/README.md) | PR #23 合并与全量 CI 记录（验收证据） | 2026-12-26 22:44:22 |
| [planning/progress/2026-12-26/PR-24/README.md](../../planning/progress/2026-12-26/PR-24/README.md) | PR #24 合并与四批次验证记录（验收证据） | 2026-12-27 00:55:43 |
| [planning/progress/2026-12-26/release-readiness/README.md](../../planning/progress/2026-12-26/release-readiness/README.md) | V1 四批次隔离验证（验收证据） | 2026-12-27 00:49:25 |
| [planning/progress/2026-12-27/PR-25-26/README.md](../../planning/progress/2026-12-27/PR-25-26/README.md) | PR #25 和 #26 顺序合并与验收边界（验收证据） | 2026-12-27 11:31:13 |
| [planning/progress/2026-12-27/PR-27-28/README.md](../../planning/progress/2026-12-27/PR-27-28/README.md) | PR #27 与 #28 顺序合并记录（验收证据） | 2026-12-27 12:06:48 |
| [planning/progress/2026-12-27/PR-29/README.md](../../planning/progress/2026-12-27/PR-29/README.md) | PR #29 合并与验证记录（验收证据） | 2026-12-27 13:11:37 |
| [planning/progress/2026-12-27/PR-31-30/README.md](../../planning/progress/2026-12-27/PR-31-30/README.md) | PR #31 与 #30 顺序合并记录（验收证据） | 2026-12-27 13:56:27 |
| [planning/progress/2026-12-27/PR-32/README.md](../../planning/progress/2026-12-27/PR-32/README.md) | PR #32 合并与验证记录（验收证据） | 2026-12-27 14:56:05 |
| [planning/progress/2026-12-27/PR-34-33/README.md](../../planning/progress/2026-12-27/PR-34-33/README.md) | PR #34 与 #33 顺序合并记录（验收证据） | 2026-12-27 16:00:48 |
| [planning/progress/2026-12-27/offline-acceptance/README.md](../../planning/progress/2026-12-27/offline-acceptance/README.md) | 离线晨记、助眠中断与日期边界回归（验收证据） | 2026-12-27 13:46:35 |
| [planning/progress/2026-12-27/record-integrity/README.md](../../planning/progress/2026-12-27/record-integrity/README.md) | 授权、记录取消与晨记移日回归（验收证据） | 2026-12-27 15:50:18 |
| [planning/progress/2026-12-27/session-integrity/README.md](../../planning/progress/2026-12-27/session-integrity/README.md) | APP-16 · 账号会话与并发写入回归（验收证据） | 2026-12-27 12:00:37 |
| [planning/progress/README.md](../../planning/progress/README.md) | planning/progress — 真实验收证据归档目录（验收证据） | 2026-12-24 21:41:45 |

### 12 过程资料与演示

双端图集 / 截图 / 过程附件

| 文件 | 用途 | 最近修改（北京时间） |
|---|---|---|
| [backend/.dockerignore](../../backend/.dockerignore) | .dockerignore（文件） | 2026-12-27 00:49:25 |
| [backend/DELETION_REHEARSAL.md](../../backend/DELETION_REHEARSAL.md) | 隔离库注销演练与日志复核（文档） | 2026-12-27 12:00:37 |
| [backend/PROVIDERS.md](../../backend/PROVIDERS.md) | APP-09 · 微信、Apple 与邮件通道（文档） | 2026-12-27 12:00:37 |
| [docs/README.md](../../docs/README.md) | 文档目录与权威层级（文档） | 2026-12-24 21:41:45 |
| [frontend/.metadata](../../frontend/.metadata) | .metadata（文件） | 2026-12-24 21:41:45 |
| [planning/DAILY_STATUS_PROMPT.md](../../planning/DAILY_STATUS_PROMPT.md) | DAILY_STATUS_PROMPT（文档） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/.gitignore](../../planning/progress/2026-12-18/app-concept/.gitignore) | .gitignore（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/night/screenshots/Android_A_夜间登录与手环.png](../../planning/progress/2026-12-18/app-concept/night/screenshots/Android_A_%E5%A4%9C%E9%97%B4%E7%99%BB%E5%BD%95%E4%B8%8E%E6%89%8B%E7%8E%AF.png) | Android_A_夜间登录与手环.png（截图） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/night/screenshots/Android_B_夜间运动与生活.png](../../planning/progress/2026-12-18/app-concept/night/screenshots/Android_B_%E5%A4%9C%E9%97%B4%E8%BF%90%E5%8A%A8%E4%B8%8E%E7%94%9F%E6%B4%BB.png) | Android_B_夜间运动与生活.png（截图） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/night/screenshots/iOS_A_夜间登录与手环.png](../../planning/progress/2026-12-18/app-concept/night/screenshots/iOS_A_%E5%A4%9C%E9%97%B4%E7%99%BB%E5%BD%95%E4%B8%8E%E6%89%8B%E7%8E%AF.png) | iOS_A_夜间登录与手环.png（截图） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/night/screenshots/iOS_B_夜间运动与生活.png](../../planning/progress/2026-12-18/app-concept/night/screenshots/iOS_B_%E5%A4%9C%E9%97%B4%E8%BF%90%E5%8A%A8%E4%B8%8E%E7%94%9F%E6%B4%BB.png) | iOS_B_夜间运动与生活.png（截图） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/night/source/build.py](../../planning/progress/2026-12-18/app-concept/night/source/build.py) | Layer a night review onto the approved offline A（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/night/source/manifest.json](../../planning/progress/2026-12-18/app-concept/night/source/manifest.json) | manifest.json（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/night/source/night.css](../../planning/progress/2026-12-18/app-concept/night/source/night.css) | night.css（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/night/source/night.js](../../planning/progress/2026-12-18/app-concept/night/source/night.js) | nightPage（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/night/source/render.py](../../planning/progress/2026-12-18/app-concept/night/source/render.py) | Export the two feature strips, four contact shee（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/night/source/test_night.py](../../planning/progress/2026-12-18/app-concept/night/source/test_night.py) | Offline concept checks. Only use a desktop brows（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/night/夜间模式_四大主页.png](../../planning/progress/2026-12-18/app-concept/night/%E5%A4%9C%E9%97%B4%E6%A8%A1%E5%BC%8F_%E5%9B%9B%E5%A4%A7%E4%B8%BB%E9%A1%B5.png) | 夜间模式_四大主页.png（截图） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/night/夜间模式_核心界面.png](../../planning/progress/2026-12-18/app-concept/night/%E5%A4%9C%E9%97%B4%E6%A8%A1%E5%BC%8F_%E6%A0%B8%E5%BF%83%E7%95%8C%E9%9D%A2.png) | 夜间模式_核心界面.png（截图） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/night/煤球App_夜间模式.html](../../planning/progress/2026-12-18/app-concept/night/%E7%85%A4%E7%90%83App_%E5%A4%9C%E9%97%B4%E6%A8%A1%E5%BC%8F.html) | 煤球App_夜间模式.html（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/screenshots/Android_A_登录与手环.png](../../planning/progress/2026-12-18/app-concept/screenshots/Android_A_%E7%99%BB%E5%BD%95%E4%B8%8E%E6%89%8B%E7%8E%AF.png) | Android_A_登录与手环.png（截图） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/screenshots/Android_B_运动与生活.png](../../planning/progress/2026-12-18/app-concept/screenshots/Android_B_%E8%BF%90%E5%8A%A8%E4%B8%8E%E7%94%9F%E6%B4%BB.png) | Android_B_运动与生活.png（截图） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/screenshots/iOS_A_登录与手环.png](../../planning/progress/2026-12-18/app-concept/screenshots/iOS_A_%E7%99%BB%E5%BD%95%E4%B8%8E%E6%89%8B%E7%8E%AF.png) | iOS_A_登录与手环.png（截图） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/screenshots/iOS_B_运动与生活.png](../../planning/progress/2026-12-18/app-concept/screenshots/iOS_B_%E8%BF%90%E5%8A%A8%E4%B8%8E%E7%94%9F%E6%B4%BB.png) | iOS_B_运动与生活.png（截图） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/source/asset-map.json](../../planning/progress/2026-12-18/app-concept/source/asset-map.json) | asset-map.json（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/source/band.png](../../planning/progress/2026-12-18/app-concept/source/band.png) | band.png（截图） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/source/build.py](../../planning/progress/2026-12-18/app-concept/source/build.py) | Assemble the offline design gallery. Only read V（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/source/export.py](../../planning/progress/2026-12-18/app-concept/source/export.py) | Capture design boards and lossless 3x artwork fr（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/source/manifest.json](../../planning/progress/2026-12-18/app-concept/source/manifest.json) | manifest.json（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/source/pages.css](../../planning/progress/2026-12-18/app-concept/source/pages.css) | pages.css（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/source/screens.js](../../planning/progress/2026-12-18/app-concept/source/screens.js) | today（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/source/shell.html](../../planning/progress/2026-12-18/app-concept/source/shell.html) | shell.html（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/source/ui.css](../../planning/progress/2026-12-18/app-concept/source/ui.css) | ui.css（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/source/ui.js](../../planning/progress/2026-12-18/app-concept/source/ui.js) | ico（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/source/verify.py](../../planning/progress/2026-12-18/app-concept/source/verify.py) | Checks the static offline design gallery only. N（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/source/viewer.css](../../planning/progress/2026-12-18/app-concept/source/viewer.css) | viewer.css（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/source/viewer.js](../../planning/progress/2026-12-18/app-concept/source/viewer.js) | board（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/功能建议与接入条件.md](../../planning/progress/2026-12-18/app-concept/%E5%8A%9F%E8%83%BD%E5%BB%BA%E8%AE%AE%E4%B8%8E%E6%8E%A5%E5%85%A5%E6%9D%A1%E4%BB%B6.md) | 煤球运动睡眠助手 · App 功能建议与接入条件（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/煤球App_双端交互图集.html](../../planning/progress/2026-12-18/app-concept/%E7%85%A4%E7%90%83App_%E5%8F%8C%E7%AB%AF%E4%BA%A4%E4%BA%92%E5%9B%BE%E9%9B%86.html) | 煤球App_双端交互图集.html（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/app-concept/煤球App_核心界面.png](../../planning/progress/2026-12-18/app-concept/%E7%85%A4%E7%90%83App_%E6%A0%B8%E5%BF%83%E7%95%8C%E9%9D%A2.png) | 煤球App_核心界面.png（截图） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/p1-app/ISSUE_CATALOG.csv](../../planning/progress/2026-12-18/p1-app/ISSUE_CATALOG.csv) | 16 项候选台账（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/p1-app/architecture.md](../../planning/progress/2026-12-18/p1-app/architecture.md) | D00 技术选型 · App 主技术栈已确认（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/p1-app/device-matrix.csv](../../planning/progress/2026-12-18/p1-app/device-matrix.csv) | device-matrix.csv（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/p1-app/issues.md](../../planning/progress/2026-12-18/p1-app/issues.md) | App 候选任务卡（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/p1-app/verify.py](../../planning/progress/2026-12-18/p1-app/verify.py) | Offline planning checks and synthetic HRS exampl（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-18/p1-app/wearables.md](../../planning/progress/2026-12-18/p1-app/wearables.md) | 手环接入可行性与真机验证单（过程资料） | 2026-12-24 21:41:45 |
| [planning/progress/2026-12-26/APP-15/review.py](../../planning/progress/2026-12-26/APP-15/review.py) | APP-15 offline preflight. Never enables a device（过程资料） | 2026-12-26 20:05:32 |
| [planning/progress/2026-12-26/APP-15/test_review.py](../../planning/progress/2026-12-26/APP-15/test_review.py) | Synthetic input only. All sample summaries live （过程资料） | 2026-12-26 20:05:32 |
| [planning/progress/2026-12-26/APP-16-recovery/contracts.json](../../planning/progress/2026-12-26/APP-16-recovery/contracts.json) | contracts.json（过程资料） | 2026-12-26 22:35:53 |
| [planning/progress/2026-12-26/APP-16-recovery/http.json](../../planning/progress/2026-12-26/APP-16-recovery/http.json) | http.json（过程资料） | 2026-12-26 22:35:53 |
| [planning/progress/2026-12-26/APP-16/apk-debug.json](../../planning/progress/2026-12-26/APP-16/apk-debug.json) | apk-debug.json（过程资料） | 2026-12-26 20:09:06 |
| [planning/progress/2026-12-26/APP-16/apk-release.json](../../planning/progress/2026-12-26/APP-16/apk-release.json) | apk-release.json（过程资料） | 2026-12-26 20:09:06 |
| [planning/progress/2026-12-26/APP-16/contracts.json](../../planning/progress/2026-12-26/APP-16/contracts.json) | contracts.json（过程资料） | 2026-12-26 20:06:38 |
| [planning/progress/2026-12-26/APP-16/http.json](../../planning/progress/2026-12-26/APP-16/http.json) | http.json（过程资料） | 2026-12-26 20:06:38 |
| [planning/progress/2026-12-26/PR-23/AGENT_HANDOFF.md](../../planning/progress/2026-12-26/PR-23/AGENT_HANDOFF.md) | 煤球运动睡眠助手 · PR #23 合入后的接续提示词（过程资料） | 2026-12-26 22:44:23 |
| [planning/progress/2026-12-26/PR-24/AGENT_HANDOFF.md](../../planning/progress/2026-12-26/PR-24/AGENT_HANDOFF.md) | 煤球运动睡眠助手 · 四批次后接续提示词（过程资料） | 2026-12-27 00:55:43 |
| [planning/progress/2026-12-26/release-readiness/operations.json](../../planning/progress/2026-12-26/release-readiness/operations.json) | operations.json（过程资料） | 2026-12-27 00:49:25 |
| [planning/progress/2026-12-27/PR-25-26/AGENT_HANDOFF.md](../../planning/progress/2026-12-27/PR-25-26/AGENT_HANDOFF.md) | 煤球运动睡眠助手 · 合并 #25 和 #26 后的接续提示词（过程资料） | 2026-12-27 11:31:13 |
| [planning/progress/2026-12-27/PR-27-28/AGENT_HANDOFF.md](../../planning/progress/2026-12-27/PR-27-28/AGENT_HANDOFF.md) | 煤球运动睡眠助手 · 合并 #27 和 #28 后的接续提示词（过程资料） | 2026-12-27 12:06:48 |
| [planning/progress/2026-12-27/PR-29/AGENT_HANDOFF.md](../../planning/progress/2026-12-27/PR-29/AGENT_HANDOFF.md) | 煤球运动睡眠助手 · 合并 #29 后的接续提示词（过程资料） | 2026-12-27 13:11:37 |
| [planning/progress/2026-12-27/PR-31-30/AGENT_HANDOFF.md](../../planning/progress/2026-12-27/PR-31-30/AGENT_HANDOFF.md) | 煤球运动睡眠助手 · 合并 #31 和 #30 后的接续提示词（过程资料） | 2026-12-27 13:56:27 |
| [planning/progress/2026-12-27/PR-32/AGENT_HANDOFF.md](../../planning/progress/2026-12-27/PR-32/AGENT_HANDOFF.md) | 煤球运动睡眠助手 · 合并 #32 后的接续提示词（过程资料） | 2026-12-27 14:56:06 |
| [planning/progress/2026-12-27/PR-34-33/AGENT_HANDOFF.md](../../planning/progress/2026-12-27/PR-34-33/AGENT_HANDOFF.md) | 煤球运动睡眠助手 · 合并 #34 和 #33 后的接续提示词（过程资料） | 2026-12-27 16:00:49 |
| [planning/progress/2026-12-27/offline-acceptance/operations.json](../../planning/progress/2026-12-27/offline-acceptance/operations.json) | operations.json（过程资料） | 2026-12-27 13:46:35 |
| [planning/progress/2026-12-27/record-integrity/operations.json](../../planning/progress/2026-12-27/record-integrity/operations.json) | operations.json（过程资料） | 2026-12-27 15:50:18 |
| [planning/progress/2026-12-27/session-integrity/operations.json](../../planning/progress/2026-12-27/session-integrity/operations.json) | operations.json（过程资料） | 2026-12-27 12:00:37 |
