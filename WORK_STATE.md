# Work State · 煤球运动睡眠助手

[上一版状态（2026-12-17）](planning/history/WORK_STATE-2026-12-17-v1.0.md) · [执行协议](WORK_EXECUTION_PROTOCOL.md) · [首批排期与检查结果](planning/progress/2026-12-18/wave1/README.md)

- **PROJECT**: `mochi-fit-sleep`
- **MODE**: `FULL`（2026-12-18 `GD` 已确认保留完整治理模式）
- **STATE_VERSION**: `1.4`
- **UPDATED_AT**: `2026-12-18`
- **CURRENT_PHASE**: `W2_WAVE_IN_PROGRESS`（分工开发）
- **CURRENT_STATUS**: `READY_FOR_EXECUTION`（GW 已批准；首组 APP-02、APP-03 已转 READY，APP-01 待补本机 Flutter / Android SDK / JDK 17）
- **VERIFIED_BASELINE**: `837d6d0` 已在远程设计分支，复核时 main、develop 均为 `257d60b`，未合入 App 变更。
- **CURRENT_AUTHORIZATION**: 已批准 D00 主栈、G0 产品边界、GD=FULL 与 GW 首组三项（APP-01～APP-03）开工授权，并同意 APP-01 的 iOS 首轮采用 GitHub Actions macos-latest 无签名编译（flutter build ios --no-codesign）。仍无共享契约生效（GC）、手环/真实登录启用（GH/GI）、合并 develop/main 或生产部署授权。
- **NEXT_PHASE**: 按 FULL 模式创建隔离分支依次/并行推进 APP-02 与 APP-03，补齐本机 Flutter/Android SDK/JDK 17 后推进 APP-01；首组交接后再评审 APP-04 与 APP-07。

## 进度与证据

- [原小程序基线](docs/01-prd/README.md)与[G0 增量裁决](docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md)已落盘并同步至 [SSOT](docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md) 与 [AGENTS.md](AGENTS.md)。[双端图集](planning/progress/2026-12-18/app-concept/VIS-OVERLAY.md)和[夜间验证](planning/progress/2026-12-18/app-concept/night/E2E-REPORT.md)仅为离线演示，无原生包或设备联调结论。
- [D00](planning/OPEN_DECISIONS.md) 已确认 Flutter + Python / FastAPI + MySQL。具体版本与部署容量仍待工程验证。
- [主台账](planning/ISSUE_CATALOG.csv)已登记第一批 7 项，[任务卡](planning/progress/2026-12-18/p1-app/issues.md)列明目录、验收和测试。16 项候选中其余 9 项暂不启动。

## 决策与依赖

- [G0 产品边界裁决](docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md)（关联 [APP 变更提案](planning/ccr/CCR-20261218-APP-01.md)）、协作模式（`GD=FULL`）与首组开工授权（`GW`）均已生效，详见[阻断队列](planning/BLOCKED_QUEUE.md)。
- 首组中 `APP-02`、`APP-03` 已转为 `READY`；`APP-01` 已获准并采用云端 `macos-latest` 无签名编译作为 iOS 首轮门禁，当前仅剩本机补装 Flutter SDK、JDK 17+ 与完整 Android SDK。手环、真实登录、健康数据读写和生产环境均未启用。
