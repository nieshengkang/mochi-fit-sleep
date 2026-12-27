# PR #27 与 #28 顺序合并记录

北京时间。合并时间取 GitHub 的 merged_at，CI 完成时间取成功运行的 updated_at。两轮均由 develop 的 push 触发，按合并提交统计。每轮有 7 个执行作业，PR 专用的 changes 按[工作流](../../../../.github/workflows/ci.yml)跳过。

| 交付 | 受检提交与 PR 检查 | 合并 | 全量 CI 完成 | 全量运行尝试次数 |
|---|---|---|---|---|
| [#27](https://github.com/nieshengkang/mochi-fit-sleep/pull/27)（[b47d5d0](https://github.com/nieshengkang/mochi-fit-sleep/commit/b47d5d04961102ecd86ea02d393db4b92c41382b)，[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52050971446)） | [27d921a · 3/3](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51982498323) | 2026-12-27 11:30:58 | 2026-12-27 11:48:29 | 1 |
| [#28](https://github.com/nieshengkang/mochi-fit-sleep/pull/28)（[3ba77c0](https://github.com/nieshengkang/mochi-fit-sleep/commit/3ba77c0dbb883eedfd04cd16f670f60de7af575b)，[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52053928710)） | [a8edf79 · 8/8](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52052790611) | 2026-12-27 12:00:23 | 2026-12-27 12:06:32 | 1 |

#27 归档上一轮 #25、#26。其全量 CI 成功后，按分支保护规则将最新 develop 同步到 #28 的原[受检提交 f8bc73d](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52047680097)。重新验证 8 个作业后合并。两次合并的文件树均与相应受检提交相同。#28 相对 #27 的 22 份文件与同步前的改动范围一致。用 `git log --first-parent --merges --oneline` 核对 #1 至 #28，未向 main 发布。

| 作业 | #27 | #28 |
|---|---|---|
| frontend-android | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52050971446/job/160941677425) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52053928710/job/160951193956) |
| app-integration | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52050971446/job/160941677803) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52053928710/job/160951193975) |
| architecture-and-isolation-gates | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52050971446/job/160941677862) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52053928710/job/160951194068) |
| backend | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52050971446/job/160941677866) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52053928710/job/160951193981) |
| governance-check | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52050971446/job/160941677975) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52053928710/job/160951194045) |
| frontend-ios-unsigned | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52050971446/job/160941677989) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52053928710/job/160951193650) |
| ci-summary | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52050971446/job/160947378536) | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52053928710/job/160953194598) |

## 交付与边界

[会话回归报告及复验命令](../session-integrity/README.md) · [联调与双库恢复](../session-integrity/operations.json) · [主台账](../../../ISSUE_CATALOG.csv) · [交接提示词](AGENT_HANDOFF.md)

- #28 处理改密和注销期间的登录、授权锁等待、撤回重试、过期上传和切号后迟到回包。隔离环境后端 73/73、Flutter 128/128、联调 20/20。独立实例逐行核对 15 张表共 87 行。
- 只补 8 项任务的验证证据。11 DONE、2 REVIEW、2 BLOCKED，另有 1 项候选。APP-08、APP-16 保留真机与外部验收。APP-05/06 仍受 GH 阻断。APP-15 仍是候选，[六组设备](../../2026-12-18/p1-app/device-matrix.csv)均为 NOT_RUN。
- 保留 Q02、Q05、Q06 的审批要求。没有改变开关、业务契约、数据库结构或事件。本次归档可单独回退。
