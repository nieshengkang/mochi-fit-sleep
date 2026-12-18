# Work State · 煤球运动睡眠助手

[上一版状态（2026-12-17）](planning/history/WORK_STATE-2026-12-17-v1.0.md) · [执行协议](WORK_EXECUTION_PROTOCOL.md) · [首批排期与检查结果](planning/progress/2026-12-18/wave1/README.md)

- **PROJECT**: `mochi-fit-sleep`
- **MODE**: `FULL`（2026-12-18 `GD` 已确认保留完整治理模式）
- **STATE_VERSION**: `2.0`
- **UPDATED_AT**: `2026-12-18`
- **CURRENT_PHASE**: `W2_WAVE_IN_PROGRESS`（分工开发）
- **CURRENT_STATUS**: `IN_PROGRESS`（APP-01～04 均已合入远端 origin/develop 且 CI 全绿 DONE；待批准启动 APP-07）
- **VERIFIED_BASELINE**: 远端 `origin/develop` 已合入 PR `#1`（`0e973b9`，包含 `APP-01`～`04` 与基线文档），PR CI（`#50303460139`）与 `develop` `push` CI（`#50306303758`）双路径全绿；本地 `develop` 已归档 `APP-01 -> DONE` 台账同步提交；`main` 仍为 `257d60b`。
- **CURRENT_AUTHORIZATION**: 已批准 D00 主栈、G0 产品边界、GD=FULL、GW 首组、GC 基础会话与记录契约、合入 PR `#1` 至 `origin/develop`。仍无具体登录渠道（GI）、手环/健康平台数据（GH）、合并 main、启动 APP-07、后续台账 PR 推送或生产部署授权。
- **NEXT_PHASE**: 人工 CTO 评审是否启动 `APP-07`（游客首页与运动计时），后续可随下一批 PR 一并将本地 `APP-01 -> DONE` 台账更新合入 `origin/develop`。

## 进度与证据

- [原小程序基线](docs/01-prd/README.md)与[G0 增量裁决](docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md)已落盘并同步至 [SSOT](docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md) 与 [AGENTS.md](AGENTS.md)。[双端图集](planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md)和[夜间验证](planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md)仅为离线演示，无原生包或设备联调结论。
- [D00](planning/OPEN_DECISIONS.md) 已确认 Flutter + Python / FastAPI + MySQL。具体版本与部署容量仍待工程验证。
- [主台账](planning/ISSUE_CATALOG.csv)已登记第一批 7 项，[任务卡](planning/progress/2026-12-18/p1-app/issues.md)列明目录、验收和测试。16 项候选中其余 9 项暂不启动。

## 决策与依赖

- **APP-02**（`feat/APP-02-backend-scaffold` @ `0756616`，`DONE`）：已通过 PR `#1` 合入 `origin/develop`（`0e973b9`），Python 3.13 + FastAPI + SQLAlchemy 2 + PyMySQL + Alembic 空骨架及 Docker Compose 隔离配置；提交 `96654f7` 修复了 CI Docker 网桥下的测试夹具动态主机最小权限授权，已在本地隔离 MySQL 8.4.9（`7 passed`）与 GitHub Actions `MySQL 8.4` 服务容器双路径通过（无业务表、无业务接口）。
- **APP-03**（`feat/APP-03-session-records-contract` @ `3205089`，`DONE`）：`GC` 基础会话与记录契约（含 `Q02` 可配 15 工作日 SLA、`Q04` 服务端无硬上限与 `APP-14` `>16h` 提醒）已于 2026-12-18 批准并正式落盘至 [数据库 Schema](docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md)、[API 契约](docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md) 与 [OpenAPI 3.1](docs/04-api/openapi.yaml)。`GI` 登录通道与 `GH` 手环/健康平台扩展仍保持 `fail-closed`。
- **APP-01**（`feat/APP-01-dual-platform-scaffold` @ `413bb36`，`DONE`）：已通过 PR `#1` 合入 `origin/develop`（`0e973b9`），已通过方案 A Docker（`Flutter 3.50.3` / `Dart 3.14.3`）以及 GitHub Actions PR（`#50303460139`）与 `develop` `push`（`#50306303758`）双路径验证完成 `flutter analyze`、`flutter test`、`flutter build apk --debug` 与 `macos-latest` `flutter build ios --no-codesign`（`3m37s`）全过。手环、真实登录、健康数据读写和生产环境均未启用。
- **APP-04**（`feat/APP-04-quality-gates` @ `66a733d`，`DONE`）：已通过 PR `#1` 合入 `origin/develop`（`0e973b9`），`e2e/gates/`（5 组检查 + 6 项含 5 组独立负例单元测试全过）与 `.github/workflows/ci.yml` 已在 PR `#50303460139`（7/7 pass）与 `develop` `push` `#50306303758`（`changes: skipped` + 6/6 活跃作业 `success`）双路径实跑通过，并显式保留未执行真机项边界。
