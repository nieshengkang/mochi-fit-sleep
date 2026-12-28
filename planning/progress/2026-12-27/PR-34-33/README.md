# PR #34 与 #33 顺序合并记录

[#34](https://github.com/nieshengkang/mochi-fit-sleep/pull/34)（[8cdd27f](https://github.com/nieshengkang/mochi-fit-sleep/commit/8cdd27f7726abb82c1acb6bc705c4a03ed21cc4e)，[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52074554937)） 已合入 develop。确认全量 CI 通过后，按分支保护要求把 develop 同步至 #33。受检提交的 8 项 PR 检查全部通过后，合入 [#33](https://github.com/nieshengkang/mochi-fit-sleep/pull/33)（[bba29a6](https://github.com/nieshengkang/mochi-fit-sleep/commit/bba29a6756f93fdca1f965761e09ff0bdfd0e18f)，[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52077364099)），再完成第二轮全量 CI。两轮均以合并提交对应的 push 事件为准。表中时间使用北京时间，取自 GitHub 的 merged_at 与成功运行的 updated_at。

| 顺序 | 受检提交与 PR 检查 | 合并提交 | 合并时间 | 全量 CI 完成 | 运行次数 |
|---|---|---|---|---|---|
| 1 · #34 | [9709596 · 3/3](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52071899717) | [8cdd27f](https://github.com/nieshengkang/mochi-fit-sleep/commit/8cdd27f7726abb82c1acb6bc705c4a03ed21cc4e) | 2026-12-27 15:22:31 | 2026-12-27 15:29:29 | 1 |
| 2 · #33 | [d720da4 · 8/8](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52075312744) | [bba29a6](https://github.com/nieshengkang/mochi-fit-sleep/commit/bba29a6756f93fdca1f965761e09ff0bdfd0e18f) | 2026-12-27 15:49:51 | 2026-12-27 15:59:20 | 1 |

#33 的[最初检查](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52068726960)对应 `fb9ec5c`。首轮托管 macOS 执行器容量不足，同提交重跑成功。第一轮 develop 全量 CI 完成后，于 2026-12-27 15:29:58 同步基线，新的 PR 检查于 2026-12-27 15:49:16 通过。对比 Git 文件路径、内容和模式，#33 的 24 个文件改动未变，同步仅引入 #34 的 7 份文档。两个合并提交的文件树均与各自受检提交相同。已核对 develop 第一父链上 #1 至 #34 的合并记录。main 仍为 `257d60b`，未发布。

## 合并后逐项结果

依据[工作流](../../../../.github/workflows/ci.yml)，changes 仅用于 PR，合并后跳过。其余七个作业均通过。

| 作业 | #34 合并后 | #33 合并后 |
|---|---|---|
| frontend-android | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52074554937/job/161016807221) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52077364099/job/161025756525) |
| backend | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52074554937/job/161016807426) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52077364099/job/161025756426) |
| frontend-ios-unsigned | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52074554937/job/161016807484) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52077364099/job/161025756393) |
| app-integration | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52074554937/job/161016807549) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52077364099/job/161025756520) |
| governance-check | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52074554937/job/161016807551) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52077364099/job/161025756471) |
| architecture-and-isolation-gates | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52074554937/job/161016807619) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52077364099/job/161025756204) |
| ci-summary | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52074554937/job/161019027284) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52077364099/job/161028771374) |

[更新后首次检查](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52075312744/attempts/1)未分配到托管 macOS ARM64 执行器。GitHub 取消了 iOS 作业，重跑时保留原提交和其余成功作业。

同步基线后的 PR 检查共 2 次尝试，见[运行记录](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52075312744)。

## 覆盖范围和验收边界

- #34 归档 #32。第一轮全量 CI 的后端、Flutter、隔离联调分别通过 76、152、20 项。
- #33 修复保存授权的输入校验、撤回后的运动及助眠快照、取消后迟到写入和晨记移日冲突。第二轮全量 CI 的后端、Flutter、隔离联调分别通过 77、200、20 项。新增场景扩充了既有队列用例。[专题复验命令](../record-integrity/README.md)和[隔离联调数据](../record-integrity/operations.json)记录独立实例恢复 15 张表、123 行。
- 受控时钟、测试音频、安全存储和第三方通道使用替身。CI 完成 Android 调试包、临时签名演练和 iOS 无签名构建。真机、真实外部通道、授权音源与正式签名仍待验收。
- [运动和助眠原子取消](../../../ccr/CCR-20261227-APP-11-activity-cancellation.md)与[跨设备晨记身份核验](../../../ccr/CCR-20261227-APP-13-journal-identity.md)仍待人工裁决。持续 404 保留待核实，跨设备同日重建与写入之间仍有竞态。
- 九项正式任务只更新证据，状态保留 11 DONE、2 REVIEW、2 BLOCKED。另有 1 项候选，[六组设备](../../2026-12-18/p1-app/device-matrix.csv)均为 NOT_RUN。画布中 14 份文件的指纹变化继续标为待复核，见[原始清单](../PR-32/README.md)。
- 如需回退，先核实本机待取消队列，防止旧客户端重发新增。经授权后以独立 PR 回退对应变更，重新运行全量 CI，按实际分支更新台账。

[任务台账](../../../ISSUE_CATALOG.csv) · [交接提示词](AGENT_HANDOFF.md) · [研发全景](../../../../docs/diagram/煤球_AI研发文件全景.md)
