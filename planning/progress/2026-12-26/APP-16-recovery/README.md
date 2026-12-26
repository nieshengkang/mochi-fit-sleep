# APP-08、APP-16 · 暂停结算和撤回重试

2026-12-26，分支 `codex/swarm-acceptance`，基于 [PR #22](https://github.com/nieshengkang/mochi-fit-sleep/pull/22) 合并提交 `d5906e9`。范围为 APP-08 音频、APP-10/12 授权与队列、APP-16 集成验收以及 APP-04 的 CI 检查。未修改 API、数据库结构、事件、正式开关、签名配置或产品资产。

## 复现与验证

| 场景 | 复现与断言 |
|---|---|
| 实际播放时长 | 在最后一次周期上报为 299900 ms 时暂停，原生随后确认 300012 ms。旧版立即停止只记录 299 秒。修复后等待读数确认，按实际时长结算一次。恢复播放沿用已确认位置。 |
| 末帧、改档、切号 | 暂停、中断或改档和自然结束同时发生时不重复结算，不重新起播。切号后不恢复旧会话。凭据恰好到期时禁止保存和恢复。 |
| 撤回已提交，响应丢失 | 对基线副本运行新增的 `live_queue_test.dart`，重建控制器后首次重试失败。修复后，真实服务两次均返回 200，代理只丢弃第一次回执。重启后队列仍冻结，手动重试完全复用原请求，授权版本只增加 1，旧记录不补传。 |
| 双端状态变化 | 账号资料刷新确认关闭时清空旧授权待传项。服务端拒绝旧授权时同时清理对应版本的运动、助眠待传项。切号后旧授权响应不能覆盖或退出新账号。迟到的账号刷新回包不能覆盖新授权或清理新队列。撤回已提交而安全快照未能写入时，必须重新确认并落盘才解除冻结。 |
| 写盘异常 | 首次落盘失败不能显示为已加入队列。写入冻结状态失败时移除不安全的旧队列副本，尝试使用当前账号安全会话快照备份撤回参数。若两处写入和清理均失败，只能保证当前进程阻止上传，并明确提示存储失败和暂勿重启。 |
| 应用包 | Android 扫描调试签名、权限、资源和未批准统计 SDK，覆盖跨 1 MiB 分块。iOS 扫描解包后的无签名 iPhoneOS Runner.app、ARM64、权限、回跳、后台模式和 Flutter 资源。两端均不签发发行结论。 |

## 本地验证结果

- 原基线加回归用例后，暂停、末帧、改档、离线撤回与重启重试均出现过失败。修复后实测 HTTP 16/16。最终修改后的音频竞态与队列授权专项 41/41 通过，Flutter 静态分析无问题。全套测试及双端构建见本分支 CI。
- 后端测试 38/38，出现 Starlette TestClient 依赖弃用与 Pydantic 字段别名两条提示。API 契约与关闭项扫描 5/5。
- 质量门禁 5/5，正负例单测 6/6，规划检查 5/5，49 个需求编号全覆盖。移动包扫描器正负例 24/24，手环预审 9/9，Android 独立合成回放通过。
- 在 Bash 中执行工作流汇总脚本，常规推送、纯文档 PR 两个正例通过，22 个失败、跳过和取消组合均按预期返回非零状态。全量 push 时如任一必跑作业跳过则失败。

## 环境和复验

- [HTTP 实测](http.json) 使用全新 MySQL 8.4 容器、真实 Uvicorn 与 FastAPI、生产 Dart 网关及 Flutter 控制器。数据库只映射到本机回环随机端口，结束后移除本次容器。升级、清空回退、再次升级分别为 14、0、14 张业务表。Flutter 队列读写真实临时文件，固定时钟与内存安全存储仅用于测试。
- [源码和契约检查](contracts.json) 共 5 项，覆盖 28 个业务操作、默认关闭配置、演示隔离、未批统计及最小权限。
- 代码提交 `7ff41dc` 的[Android 作业](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51957548426/job/160643283428)完成 Debug 和 Release 配置包扫描，均为 Android Debug 签名。[macOS 作业](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51957548426/job/160643283453)完成 iPhoneOS Runner.app 无签名编译和扫描，Swift 合成回放 9/9。两个构建作业通过，首次工作流因独立联调作业失败。最终结果以 PR 的最新提交为准。
- 本地运行 Flutter 3.50.3，使用仓库锁文件和预热缓存。在 GitHub Actions 中通过 `--dart local` 执行同一套 HTTP 测试。本地 Docker Desktop 使用 `--dart docker`，需先准备 `mochi-flutter-builder:3.50.3` 和 `mochi_swarm_pub` 缓存。
- [首次 CI 联调](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51957548426/job/160643283450) 因仓库镜像地址与 GitHub 的默认包源不同而拒绝解析。仅当本机 SDK 使用 `pub.dev` 时，在临时测试副本中转换 28 个镜像地址。逐字节比对确认除地址外内容相同，保留版本、SHA-256 和 `--enforce-lockfile`，仓库锁文件未变更。

```powershell
python -B -X utf8 e2e/gates/check_architecture_and_isolation.py
python -B -X utf8 -m unittest discover -s e2e/gates -v
python -B -X utf8 planning/progress/2026-12-18/p1-app/verify.py
python -B -X utf8 -m unittest e2e.app.test_inspect_apk e2e.app.test_inspect_ios -v
python -B -X utf8 -m unittest discover -s planning/progress/2026-12-26/APP-15 -v
python -B -X utf8 e2e/ble/android/verify.py
docker pull mysql:8.4
Set-Location backend
uv sync --frozen
uv run --frozen pytest -v
uv run --frozen python -B -X utf8 ../e2e/app/verify_contracts_and_release.py
uv run --frozen python -B -X utf8 ../e2e/app/test_dual_account_e2e.py --mysql-docker --dart docker --queue
```

在 `frontend/` 副本中运行以下命令。

```sh
flutter pub get --offline --enforce-lockfile
flutter test --no-pub --reporter expanded --concurrency=3 test/records_consent_recovery_test.dart test/sleep_audio_races_test.dart
flutter analyze --no-pub
flutter test --no-pub --reporter expanded --concurrency=3
```

## 待验收与回滚

本机新增队列字段 `revocationAttempt` 和安全会话快照后备字段 `pendingRevocation`。仅保存操作号、授权版本与协议版本。旧数据缺少这些可选字段时可继续读取。回滚前先核对测试账号的撤回结果并清理测试队列，避免旧客户端重新生成撤回操作号。无需数据库迁移。可按归档、CI、队列、包扫描和音频的逆序撤回本分支提交。

APP-08 和 APP-16 维持 REVIEW。真实锁屏、电话与耳机中断、系统重启、Keychain/KeyStore、蓝牙关闭、读屏和发行签名仍待验收。真实微信、Apple、邮件通道及法务、埋点和兼容下限仍待外部条件。APP-05/06 保持 GH 阻断，APP-15 保留候选，[六组设备验证单](../../2026-12-18/p1-app/device-matrix.csv) 全为 NOT_RUN。
