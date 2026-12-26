# PR #21 合并与全量 CI 记录

2026-12-26 21:01:08（北京时间），[PR #21](https://github.com/nieshengkang/mochi-fit-sleep/pull/21) 从 `codex/swarm-app-delivery` 合入 `develop`。[合并提交](https://github.com/nieshengkang/mochi-fit-sleep/commit/9323ce3f9ced170929fb9d7e793cd0a0c68e143d) 的父提交为 `cea0d61` 和 `34b92af`，内容与受检 PR 分支末提交一致。`main` 保持在 `257d60b`。

## 合并后 GitHub Actions

[PR 检查](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51945708807) 按路径筛选。[合并后全量 CI #51951351691](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51951351691) 由 `develop` 的 `push` 触发，运行提交为 `9323ce3f9ced170929fb9d7e793cd0a0c68e143d`。6 个执行作业全部成功。仅用于 PR 的 `changes` 路径筛选按[工作流定义](../../../../.github/workflows/ci.yml)跳过。

| 作业与日志 | 结果 | 验证内容 |
|---|---|---|
| [governance-check](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51951351691/job/160623734638) | 通过 | 治理文件、冲突标记及 `python -B -X utf8 planning/progress/2026-12-18/p1-app/verify.py` |
| [architecture-and-isolation-gates](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51951351691/job/160623734996) | 通过 | `python -B -X utf8 e2e/gates/check_architecture_and_isolation.py` 5/5，`python -B -X utf8 -m unittest discover -s e2e/gates -v` 6/6 |
| [backend](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51951351691/job/160623734866) | 通过 | MySQL 8.4 服务容器，`uv sync --frozen`、`uv run pytest -v`。38 项通过，1 条弃用提示 |
| [frontend-android](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51951351691/job/160623734995) | 通过 | `flutter pub get`、`flutter analyze`、`flutter test`、`flutter build apk --debug` |
| [frontend-ios-unsigned](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51951351691/job/160623735231) | 通过 | macOS 上执行 `flutter pub get` 和 `flutter build ios --no-codesign` |
| [ci-summary](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51951351691/job/160626285731) | 通过 | 汇总执行矩阵与未测边界 |

## 证据与验收状态

[任务台账](../../../ISSUE_CATALOG.csv) 共 15 项正式任务，11 项已完成，2 项待验收，2 项受阻。计入 1 项候选后，完成度为 11/16（68.8%）。

- **APP-08、APP-16 维持 REVIEW**。[本地联合回归](../APP-16/README.md) 记录 Flutter 77/77、[隔离 HTTP 联调](../APP-16/http.json) 16/16。重建控制器后能从临时文件恢复并幂等重试。双端物理设备的锁屏与中断、系统重启、安全存储、读屏和蓝牙关闭场景仍待验收。两个 APK 均用调试证书签名，iOS 仅作无签名编译。
- **APP-05、APP-06 维持 BLOCKED，APP-15 保留候选**。[六组预审](../APP-15/README.md) 全部为 `NOT_RUN`，实测 0/6。合成帧回放只覆盖独立验证工程。GH 签核、实物测试与按型号评审仍待执行。
- [待决事项](../../../OPEN_DECISIONS.md) 保持原状态。真实微信、Apple 和 SMTP 凭据、法务文本、埋点、系统下限及正式签名包均待确认。未开启生产开关，未发布。

本次归档只更新文档和索引。可单独回退归档提交，保留 PR #21 的代码与原始测试证据。
