# PR #31 与 #30 顺序合并记录

[#31](https://github.com/nieshengkang/mochi-fit-sleep/pull/31)（[5893c04](https://github.com/nieshengkang/mochi-fit-sleep/commit/5893c04b93b49949c53acea06749c83e1dd38f5e)，[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52062390955)） 已合入 develop。该提交的全量 CI 成功后，将 develop 同步至 #30。同步后的 8 项 PR 检查全部通过后，合入 [#30](https://github.com/nieshengkang/mochi-fit-sleep/pull/30)（[4f234c3](https://github.com/nieshengkang/mochi-fit-sleep/commit/4f234c3a4b86682fbf322f5c3edb4fd18d44e7f3)，[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52064662337)） 并完成第二轮全量 CI。下表使用北京时间，合并时间取 GitHub 的 merged_at，CI 结束时间取成功运行的 updated_at。

| 顺序 | 受检提交与 PR 结果 | 合并提交 | 合并时间 | 全量 CI 完成 | 运行次数 |
|---|---|---|---|---|---|
| 1 · #31 | [52444da · 3/3](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52061253270) | [5893c04](https://github.com/nieshengkang/mochi-fit-sleep/commit/5893c04b93b49949c53acea06749c83e1dd38f5e) | 2026-12-27 13:23:36 | 2026-12-27 13:30:20 | 1 |
| 2 · #30 | [7174c94 · 8/8](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52063127936) | [4f234c3](https://github.com/nieshengkang/mochi-fit-sleep/commit/4f234c3a4b86682fbf322f5c3edb4fd18d44e7f3) | 2026-12-27 13:46:17 | 2026-12-27 13:55:20 | 1 |

#30 的[原始检查](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52059596298)对应 `f833518`。同步基线后，#30 的 24 个文件路径、内容和文件模式与同步前一致。两个合并提交均与各自受检提交的文件树相同。`git log --first-parent --merges origin/develop` 已核对 #1 至 #31，main 保持 `257d60b`。

## 合并后逐项结果

两个工作流按实际合并提交的 develop push 核验。依据[工作流](../../../../.github/workflows/ci.yml)，只在 PR 执行的 changes 跳过，剩余七个作业均通过。

| 作业 | #31 合并后 | #30 合并后 |
|---|---|---|
| frontend-ios-unsigned | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52062390955/job/160978192244) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52064662337/job/160985389764) |
| governance-check | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52062390955/job/160978192472) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52064662337/job/160985390106) |
| backend | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52062390955/job/160978192498) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52064662337/job/160985390078) |
| app-integration | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52062390955/job/160978192506) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52064662337/job/160985390012) |
| architecture-and-isolation-gates | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52062390955/job/160978192580) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52064662337/job/160985390037) |
| frontend-android | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52062390955/job/160978192586) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52064662337/job/160985390018) |
| ci-summary | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52062390955/job/160980246152) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52064662337/job/160988133508) |

## 验收边界

- [专题结果和复验命令](../offline-acceptance/README.md) · [隔离联调数据](../offline-acceptance/operations.json)。后端 76/76、Flutter 152/152、隔离联调 20/20。合成数据在独立实例恢复 15 表 111 行。撤回、重启重试、取消补偿、跨日移动、暂停中断及日期边界有回归覆盖。
- 测试用时钟、音频引擎、安全存储及第三方通道仍为替身。CI 的 Android 调试与测试签名包、iOS 无签名编译均不能证明正式签名或真机通过。
- [跨设备晨记并发裁决申请](../../../ccr/CCR-20261227-APP-13-journal-identity.md)保持待审批。预检后发生同日替换仍有竞态，服务端原子身份核验及按操作号只读查询需评审。
- 六项任务只更新证据。正式任务 11 DONE、2 REVIEW、2 BLOCKED，另有一项候选。[六组手环设备](../../2026-12-18/p1-app/device-matrix.csv)仍为 NOT_RUN。[既有指纹清单](../PR-29/README.md)涉及的 13 份文件继续待复核。#30 修改了 [activity_service.py](../../../../backend/app/activity_service.py)，新增自然周结束日期越界校验。该文件的证据指纹也发生变化。合计 14 份待复核，未重设采集指纹。

[主台账](../../../ISSUE_CATALOG.csv) · [交接提示词](AGENT_HANDOFF.md) · [研发全景](../../../../docs/diagram/煤球_AI研发文件全景.md)
