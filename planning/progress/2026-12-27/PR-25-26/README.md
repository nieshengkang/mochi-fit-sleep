# PR #25 和 #26 顺序合并与验收边界

以下时间为北京时间。先核对受检提交，再按指定顺序合并。两次 GitHub Actions 均由 `develop` 的 `push` 触发，均为 7 个执行作业成功。仅用于 PR 路径筛选的 `changes` 按[工作流](../../../../.github/workflows/ci.yml)跳过。

| 交付 | 受检头提交 | 合并时间 | 全量 CI 完成时间 | 尝试次数 |
|---|---|---|---|---|
| [#25](https://github.com/nieshengkang/mochi-fit-sleep/pull/25)（[`dda21ea`](https://github.com/nieshengkang/mochi-fit-sleep/commit/dda21ea9165295d6ecd258a0c29f93bac0350c23)，[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51977814199)） | [1e9edb0](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51971759090) | 2026-12-27 00:48:25 | 2026-12-27 00:53:47 | 1 |
| [#26](https://github.com/nieshengkang/mochi-fit-sleep/pull/26)（[`5d3a2d1`](https://github.com/nieshengkang/mochi-fit-sleep/commit/5d3a2d1e0b3be552986bb11cfdb47f61e8ea3dff)，[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51978656718)） | [f161728](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51978518263) | 2026-12-27 00:55:28 | 2026-12-27 01:24:59 | 2 |

#26 合并后，首次运行因 [macOS 运行器容量不足](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51978656718/job/160709794309) 取消 iOS 作业。仅在同一 SHA 重试 iOS 和下游汇总，保留其余 5 项通过结果。表中链接对应最终通过作业。

第一父链核对至 #26。`git diff --exit-code 1e9edb0 dda21ea` 无差异。#26 的第一父提交为 `dda21ea`，第二父提交为 `f161728`。保护规则要求更新基线，已将 `dda21ea` 合入原受检提交 [3fb649b](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51976211972)，同步后的文件树与本地预合并一致。#26 合并相对 #25 仅更改本次审核的 7 份文档，保留四批次代码。

| 作业 | #25 | #26 |
|---|---|---|
| app-integration | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51977814199/job/160707117997) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51978656718/job/160715781983) |
| architecture-and-isolation-gates | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51977814199/job/160707118102) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51978656718/job/160715795648) |
| frontend-ios-unsigned | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51977814199/job/160707118155) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51978656718/job/160715746532) |
| governance-check | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51977814199/job/160707118164) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51978656718/job/160715783864) |
| backend | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51977814199/job/160707118190) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51978656718/job/160715748073) |
| frontend-android | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51977814199/job/160707118194) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51978656718/job/160715748602) |
| ci-summary | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51977814199/job/160709064849) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51978656718/job/160721052691) |

## 交付和未测项

[四批次验证及复验命令](../../2026-12-26/release-readiness/README.md) · [隔离数据与恢复](../../2026-12-26/release-readiness/operations.json) · [通道配置](../../../../backend/PROVIDERS.md) · [注销演练](../../../../backend/DELETION_REHEARSAL.md) · [交接提示词](AGENT_HANDOFF.md)

- 账号适配、脱敏、隔离注销、备份恢复、部署、音源预检、临时签名和 HTTPS 限制均已进入 develop。#26 合入的是上一阶段的台账与分支快照，最新进展以本记录为准。
- [主台账](../../../ISSUE_CATALOG.csv) 保留 11 DONE、2 REVIEW、2 BLOCKED，另有 1 项候选。APP-08/16 待双端锁屏、中断、重启、读屏、安全存储、真实外部服务、正式音源及签名验收。APP-05/06 仍受 GH 阻断，APP-15 属候选，[六组设备](../../2026-12-18/p1-app/device-matrix.csv)全部 NOT_RUN，开放 0/6。
- Q02、Q05、Q06 保留原状态。默认关闭的能力未启用。未发布 main。文档归档可独立回退，无额外契约、数据库迁移或生产配置变更。
