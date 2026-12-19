# Work State · 煤球运动睡眠助手

[上一版状态（2026-12-17）](planning/history/WORK_STATE-2026-12-17-v1.0.md) · [执行协议](WORK_EXECUTION_PROTOCOL.md) · [首批排期与检查结果](planning/progress/2026-12-18/wave1/README.md)

- **PROJECT**: `mochi-fit-sleep`
- **MODE**: `FULL`（2026-12-18 `GD` 已确认保留完整治理模式）
- **STATE_VERSION**: `2.2`
- **UPDATED_AT**: `2026-12-19`
- **CURRENT_PHASE**: `W2_WAVE_IN_PROGRESS`（分工开发）
- **CURRENT_STATUS**: `IN_PROGRESS`（APP-01～04 与 APP-07 已 DONE；APP-08 已晋升主台账 READY，待拍板技术方案后开工）
- **VERIFIED_BASELINE**: 远端 `origin/develop` 已合入 PR `#1`（`0e973b9`，包含 `APP-01`～`04` 与基线文档）及 PR `#2`（`2ec6c7e`，包含 `APP-07` 游客首页、昼夜主题、六项运动计时与 1:1 概念视觉复刻）；PR `#2` CI（`#50466614023`）与 `develop` `push` CI（`#50482565084`）双路径全绿（含 `macos-latest` `flutter build ios --no-codesign`）；`main` 仍为 `257d60b`。
- **CURRENT_AUTHORIZATION**: 已批准 D00 主栈、G0 产品边界、GD=FULL、GW 首组、GC 基础会话与记录契约、PR `#1` 与 PR `#2` 合入 `origin/develop`，以及 `APP-07 -> DONE` / 晋升 `APP-08` 台账归档。仍无 `APP-08` 编码开工（待拍板引擎方案/音源/后台权限/`C09-C10` 平台映射）、具体登录渠道（GI）、手环/健康平台数据（GH）、合并 `main` 或生产部署授权。
- **NEXT_PHASE**: 人工 CTO 审阅合入本台账归档 PR，并拍板 `APP-08`（并发音频与锁屏验证）的 4 项实施决策（原生桥接 vs 插件、测试音源策略、后台音频权限与 `fail-closed` 口径、`C09/C10` 原生 App 平台映射与阶段交付口径），批准后再开独立分支编码。

## 进度与证据

- [原小程序基线](docs/01-prd/README.md)与[G0 增量裁决](docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md)已落盘并同步至 [SSOT](docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md) 与 [AGENTS.md](AGENTS.md)。[双端图集](planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md)和[夜间验证](planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md)仅为离线演示，无原生包或设备联调结论。
- [D00](planning/OPEN_DECISIONS.md) 已确认 Flutter + Python / FastAPI + MySQL。具体版本与部署容量仍待工程验证。
- [主台账](planning/ISSUE_CATALOG.csv)已登记第一批 7 项与 Wave 2 首项 `APP-08`（共 8 项），[任务卡](planning/progress/2026-12-18/p1-app/issues.md)列明目录、验收和测试。16 项候选中其余 8 项暂不启动。

## 决策与依赖

- **APP-02**（`feat/APP-02-backend-scaffold` @ `0756616`，`DONE`）：已通过 PR `#1` 合入 `origin/develop`（`0e973b9`），Python 3.13 + FastAPI + SQLAlchemy 2 + PyMySQL + Alembic 空骨架及 Docker Compose 隔离配置；提交 `96654f7` 修复了 CI Docker 网桥下的测试夹具动态主机最小权限授权，已在本地隔离 MySQL 8.4.9（`7 passed`）与 GitHub Actions `MySQL 8.4` 服务容器双路径通过（无业务表、无业务接口）。
- **APP-03**（`feat/APP-03-session-records-contract` @ `3205089`，`DONE`）：`GC` 基础会话与记录契约（含 `Q02` 可配 15 工作日 SLA、`Q04` 服务端无硬上限与 `APP-14` `>16h` 提醒）已于 2026-12-18 批准并正式落盘至 [数据库 Schema](docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md)、[API 契约](docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md) 与 [OpenAPI 3.1](docs/04-api/openapi.yaml)。`GI` 登录通道与 `GH` 手环/健康平台扩展仍保持 `fail-closed`。
- **APP-01**（`feat/APP-01-dual-platform-scaffold` @ `413bb36`，`DONE`）：已通过 PR `#1` 合入 `origin/develop`（`0e973b9`），已通过方案 A Docker（`Flutter 3.50.3` / `Dart 3.14.3`）以及 GitHub Actions PR（`#50303460139`）与 `develop` `push`（`#50306303758`）双路径验证完成 `flutter analyze`、`flutter test`、`flutter build apk --debug` 与 `macos-latest` `flutter build ios --no-codesign`（`3m37s`）全过。手环、真实登录、健康数据读写和生产环境均未启用。
- **APP-04**（`feat/APP-04-quality-gates` @ `66a733d`，`DONE`）：已通过 PR `#1` 合入 `origin/develop`（`0e973b9`），`e2e/gates/`（5 组检查 + 6 项含 5 组独立负例单元测试全过）与 `.github/workflows/ci.yml` 已在 PR `#50303460139`（7/7 pass）与 `develop` `push` `#50306303758`（`changes: skipped` + 6/6 活跃作业 `success`）双路径实跑通过，并显式保留未执行真机项边界。
- **APP-07**（`feat/APP-07-guest-home-workout-timer` @ `c6c86ee` → PR `#2` @ `2ec6c7e`，`DONE`）：已合入 `origin/develop` 并完成 `02 今日` 时段优先级与跳过重置、`03 运动` 六项快捷运动与北京自然周展示、`06 运动计时与结果` 互斥/毫秒累计/1.5s 长按防误触/返回确认/授权异常恢复、独立本机昼夜主题、游客路由壳层及 1:1 概念视觉复刻；本地 `mochi-flutter-builder:3.50.3` 实测 `flutter analyze`（0 issues）、`flutter test`（`+17`）、`flutter build apk --debug`（`152M`）与 `e2e/gates`（`5/5`、单测 `6/6`）通过，且 PR `#2` CI（`#50466614023`）与 `develop` `push` CI（`#50482565084`）双路径全绿（含 `macos-latest` `flutter build ios --no-codesign`）。物理真机小屏大字与读屏（TalkBack / VoiceOver）验收留待后续真机阶段。
- **APP-08**（`READY` · 待拍板实施决策后开工）：依赖 `APP-04`（`DONE`）+ `APP-07`（`DONE`），为当前唯一无外部阻断（无 `GH`/`GI`）的 Wave 2 任务，覆盖 `Q01` 与 `C01–C10` 并发音频与锁屏验证；尚未创建开发分支与编码，待人工 CTO 拍板 4 项实施决策（原生桥接 vs 插件、测试音源策略、后台音频权限与 `fail-closed` 口径、`C09/C10` 原生 App 平台映射与阶段交付口径）。
