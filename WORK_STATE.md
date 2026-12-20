# Work State · 煤球运动睡眠助手

[上一版状态（2026-12-17）](planning/history/WORK_STATE-2026-12-17-v1.0.md) · [执行协议](WORK_EXECUTION_PROTOCOL.md) · [首批排期与检查结果](planning/progress/2026-12-18/wave1/README.md)

- **PROJECT**: `mochi-fit-sleep`
- **MODE**: `FULL`（2026-12-18 `GD` 已确认保留完整治理模式）
- **STATE_VERSION**: `2.4`
- **UPDATED_AT**: `2026-12-20`
- **CURRENT_PHASE**: `W2_WAVE_IN_PROGRESS`（分工开发）
- **CURRENT_STATUS**: `IN_PROGRESS`（APP-01～04、APP-07 与 APP-09 已 DONE；APP-08 为 REVIEW 待真机 Q01/C09/C10；APP-11 已晋升 READY 可开工；APP-05/06 仍卡 GH）
- **VERIFIED_BASELINE**: 远端 `origin/develop` 已合入 PR `#1`（`0e973b9`，`APP-01`～`04`）、PR `#2`（`2ec6c7e`，`APP-07`）、PR `#3`（`acbaa5b`，台账归档）、PR `#4`（`2527c7f`，`APP-08`，`push` CI `#50587285124` `success`）、PR `#5`（`de0a07e`，`APP-08` 归档）、PR `#6`（`923aca0`，真机表与 `GH` 签核模板，`push` CI `#50590012586` `success`）及 PR `#7`（`9a3bb2f`，`APP-09` 登录与授权服务 + `GI+GC` 契约扩展 `CCR-20261220-APP-09`）；PR `#7` CI（`#50597938705`）与 `develop` `push` 全量 CI（`#50599516538`，含云端 `MySQL 8.4`、Android APK 与 `macos-latest` iOS 无签名编译）均 `success`；`main` 仍为 `257d60b`。
- **CURRENT_AUTHORIZATION**: 已批准 D00 主栈、G0 产品边界、GD=FULL、GW 首组、GC 基础会话与记录契约、`GI + GC` 登录契约扩展（`CCR-20261220-APP-09` `D1`～`D8`）、PR `#1`～`#7` 合入 `origin/develop`，以及本台账归档（`APP-09 -> DONE`、`APP-11 -> READY`）与全景画布同步。仍无 `APP-08 -> DONE`（待真机 `Q01` / `C09` / `C10`）、真实微信/Apple 线上凭据、真实 SMTP、`Q02` 法务定稿、手环/健康平台数据（`GH`）、合并 `main` 或生产部署授权。
- **NEXT_PHASE**: 核对本台账归档 PR 合入；推进 `APP-11`（活动保存、周/夜间汇总、衣橱独立保存与唯一 `star_trophy` 授奖 + MySQL 双连接 `T1–T4`/`T6–T7`）→ `APP-13`（晨记与回顾），随后衔接前端 `APP-10` / `APP-12` / `APP-14`；物理真机就绪后再补 `APP-08`（`Q01`/`C09`/`C10`）与 `GH`（`APP-05`/`06`）。

## 进度与证据

- [原小程序基线](docs/01-prd/README.md)与[G0 增量裁决](docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md)已落盘并同步至 [SSOT](docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md) 与 [AGENTS.md](AGENTS.md)。[双端图集](planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md)和[夜间验证](planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md)仅为离线演示，无原生包或设备联调结论。
- [D00](planning/OPEN_DECISIONS.md) 已确认 Flutter + Python / FastAPI + MySQL。具体版本与部署容量仍待工程验证。
- [主台账](planning/ISSUE_CATALOG.csv)已登记 `APP-01`～`APP-09` 与 `APP-11`（共 10 项），[任务卡](planning/progress/2026-12-18/p1-app/issues.md)列明目录、验收和测试。16 项候选中其余 6 项（`APP-10`、`APP-12`～`16`）暂未晋升。

## 决策与依赖

- **APP-02**（`feat/APP-02-backend-scaffold` @ `0756616`，`DONE`）：已通过 PR `#1` 合入 `origin/develop`（`0e973b9`），Python 3.13 + FastAPI + SQLAlchemy 2 + PyMySQL + Alembic 空骨架及 Docker Compose 隔离配置；提交 `96654f7` 修复了 CI Docker 网桥下的测试夹具动态主机最小权限授权，已在本地隔离 MySQL 8.4.9（`7 passed`）与 GitHub Actions `MySQL 8.4` 服务容器双路径通过（无业务表、无业务接口）。
- **APP-03**（`feat/APP-03-session-records-contract` @ `3205089`，`DONE`）：`GC` 基础会话与记录契约（含 `Q02` 可配 15 工作日 SLA、`Q04` 服务端无硬上限与 `APP-14` `>16h` 提醒）已于 2026-12-18 批准并正式落盘至 [数据库 Schema](docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md)、[API 契约](docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md) 与 [OpenAPI 3.1](docs/04-api/openapi.yaml)。`GI` 登录通道与 `GH` 手环/健康平台扩展仍保持 `fail-closed`。
- **APP-01**（`feat/APP-01-dual-platform-scaffold` @ `413bb36`，`DONE`）：已通过 PR `#1` 合入 `origin/develop`（`0e973b9`），已通过方案 A Docker（`Flutter 3.50.3` / `Dart 3.14.3`）以及 GitHub Actions PR（`#50303460139`）与 `develop` `push`（`#50306303758`）双路径验证完成 `flutter analyze`、`flutter test`、`flutter build apk --debug` 与 `macos-latest` `flutter build ios --no-codesign`（`3m37s`）全过。手环、真实登录、健康数据读写和生产环境均未启用。
- **APP-04**（`feat/APP-04-quality-gates` @ `66a733d`，`DONE`）：已通过 PR `#1` 合入 `origin/develop`（`0e973b9`），`e2e/gates/`（5 组检查 + 6 项含 5 组独立负例单元测试全过）与 `.github/workflows/ci.yml` 已在 PR `#50303460139`（7/7 pass）与 `develop` `push` `#50306303758`（`changes: skipped` + 6/6 活跃作业 `success`）双路径实跑通过，并显式保留未执行真机项边界。
- **APP-07**（`feat/APP-07-guest-home-workout-timer` @ `c6c86ee` → PR `#2` @ `2ec6c7e`，`DONE`）：已合入 `origin/develop` 并完成 `02 今日` 时段优先级与跳过重置、`03 运动` 六项快捷运动与北京自然周展示、`06 运动计时与结果` 互斥/毫秒累计/1.5s 长按防误触/返回确认/授权异常恢复、独立本机昼夜主题、游客路由壳层及 1:1 概念视觉复刻；本地 `mochi-flutter-builder:3.50.3` 实测 `flutter analyze`（0 issues）、`flutter test`（`+17`）、`flutter build apk --debug`（`152M`）与 `e2e/gates`（`5/5`、单测 `6/6`）通过，且 PR `#2` CI（`#50466614023`）与 `develop` `push` CI（`#50482565084`）双路径全绿（含 `macos-latest` `flutter build ios --no-codesign`）。物理真机小屏大字与读屏（TalkBack / VoiceOver）验收留待后续真机阶段。
- **APP-08**（`feat/APP-08-concurrent-audio-lockscreen` @ `e6f9cc2` → PR `#4` @ `2527c7f`，`REVIEW`）：已合入 `origin/develop`，完成根级单实例 `SleepAudioController`、`MethodChannelSleepAudioEngine`、Android `SleepAudioService`（`AudioTrack` + `AudioFocus` + `ACTION_AUDIO_BECOMING_NOISY` + `MediaSession` 禁拖动）、iOS `AppDelegate.swift`（`AVFoundation` `AVAudioEngine` + 来电/拔耳机中断不自动续播 + `MPRemoteCommandCenter` 禁拖动）、`02`/`04`/`06`/`07` UI 接线及 `C01–C08` 自动化验证；本地容器 `flutter analyze`（0 issues）、`flutter test`（`+25`）、`flutter build apk --debug`（`153M`）、`e2e/gates`（`5/5`、单测 `6/6`）、PR `#4` CI（`#50498199828`）与 `develop` `push` CI（`#50587285124`）全绿。当前内置 6 秒合成音轨仅作非正式商用测试占位，后台锁屏连续播放承诺保持 `fail-closed`，待物理真机完成 `Q01` / `C09` / `C10` 后再转 `DONE`。
- **APP-09**（`feat/APP-09-auth-consent-service` @ `4fcc43d` → PR `#7` @ `9a3bb2f`，`DONE`）：`GI + GC` 契约扩展（[CCR-20261220-APP-09](planning/ccr/CCR-20261220-APP-09-auth-login-contract.md)）已获批落盘至 Schema、API 契约与 OpenAPI `3.1.0`（`v1.1.0`）；完成 `argon2-cffi`（Argon2id）、线性可逆迁移 `0001_auth_consent_core.py`（11 张表，`ascii_bin` 区分大小写）、账号密码/邮箱绑定找回/微信挑战/Apple 端口（运行开关全部默认 `false` `fail-closed`）、固定锁序授权切换、`T8` 注销原子失效会话 + 受限 `statusToken` 及 `sqlalchemy.engine.Engine` 子 logger 脱敏强化；本地隔离 `MySQL 8.4.9`（`15 passed`）、`e2e/gates`（`5/5`、单测 `6/6`）、`verify.py`（`5/5`）、PR `#7` CI（`#50597938705`）与 `develop` `push` 全量 CI（`#50599516538`）均全绿。真实微信/Apple 线上凭据、真实 SMTP 及 `Q02` 法务条款主体仍保持关闭待批。
