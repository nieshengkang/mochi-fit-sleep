# PR #24 合并与四批次验证记录

## 已合入 develop

[PR #24](https://github.com/nieshengkang/mochi-fit-sleep/pull/24) 已获单独授权，在 2026-12-26（北京时间）合入 [`05002af`](https://github.com/nieshengkang/mochi-fit-sleep/commit/05002af632a3d3379d2b7251ac18cf8e9be681b1)。父提交为 `0ad9cca` 和 `009e6ad`，执行 `git diff --exit-code 009e6ad 05002af` 无差异。已逐一核对第一父链 #1～#24。未变更 main 或部署生产。

[合并前文档 CI](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51963610097) 按路径执行 3 项检查。[合并后全量 CI](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51968078558) 对 develop 上的同一合并提交执行全部 7 个必跑作业，只有 PR 专用的 `changes` 按[工作流](../../../../.github/workflows/ci.yml)跳过。前四次 macOS 作业均因 GitHub 托管运行器容量不足而取消，未开始编译。第 5 次在同一 SHA 上单独重跑 iOS 及汇总，通过 7/7。

| 作业 | 结论 |
|---|---|
| [frontend-ios-unsigned](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51968078558/job/160700007892) | 通过 |
| [architecture-and-isolation-gates](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51968078558/job/160676407791) | 通过 |
| [backend](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51968078558/job/160676407847) | 通过 |
| [governance-check](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51968078558/job/160676407468) | 通过 |
| [app-integration](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51968078558/job/160676407768) | 通过 |
| [frontend-android](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51968078558/job/160676408066) | 通过 |
| [ci-summary](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51968078558/job/160701360236) | 通过 |

## 独立开发分支

[PR #25](https://github.com/nieshengkang/mochi-fit-sleep/pull/25) 的代码在 `codex/swarm-release-readiness`。下表对应[提交 1e9edb0](https://github.com/nieshengkang/mochi-fit-sleep/commit/1e9edb0360a5d51c3c394c78bacfbbfd07a42ff5) 的开发证据。[对应 CI](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51971759090) 8/8 通过，审批前再次核对头提交。分支功能未计入 develop 的正式验收。

| 批次 | 隔离环境证据 | 仍待验证 |
|---|---|---|
| 1 账号服务 | [微信、Apple、SMTP](https://github.com/nieshengkang/mochi-fit-sleep/blob/1e9edb0360a5d51c3c394c78bacfbbfd07a42ff5/backend/PROVIDERS.md) 使用微信传输替身、Apple 本地测试签名与回环 TLS 邮件服务。发信失败回滚。[注销演练](https://github.com/nieshengkang/mochi-fit-sleep/blob/1e9edb0360a5d51c3c394c78bacfbbfd07a42ff5/backend/DELETION_REHEARSAL.md)覆盖失败恢复、并发和账号隔离 | 真实微信拉起、确认页与回跳，Apple 防重放，邮件送达、响应时差与事务提交异常，Q02、正式清理政策 |
| 2 可靠性 | [18 项联调](https://github.com/nieshengkang/mochi-fit-sleep/blob/1e9edb0360a5d51c3c394c78bacfbbfd07a42ff5/planning/progress/2026-12-26/release-readiness/operations.json)含 96 次并发读取与临时双库 15 张表 77 行核对。后端 67/67，2 条依赖提示。禁用数据库参数日志并扩大脱敏范围 | 生产负载与部署容量，正式外部通道 |
| 3 移动端和部署 | [复验命令](https://github.com/nieshengkang/mochi-fit-sleep/blob/1e9edb0360a5d51c3c394c78bacfbbfd07a42ff5/planning/progress/2026-12-26/release-readiness/README.md)覆盖 Flutter 110/110、3 种屏幕尺寸、HTTPS 及重定向限制、测试签名校验、音源预检。独立 Compose 演练停库时存活 200、就绪 503，恢复后就绪 200 | 双端真机、正式音源与签名、系统兼容下限 |
| 4 审核 | 规划 5/5，49/49 个 PRD 编号映射，28 个业务操作，契约 5/5，架构 5/5、门禁单测 6/6，移动包和音频检查 27/27 | 编号覆盖和模拟测试均不能代替业务验收 |

[任务台账](../../../ISSUE_CATALOG.csv) 共 15 项正式任务，11 DONE、2 REVIEW、2 BLOCKED。另有 1 项候选，含候选为 11/16（68.8%）。APP-08/16 继续待验收，APP-05/06 等待 GH，APP-15 为候选，六组设备 0/6。Q02、Q05、Q06 保持待确认。无正式凭据、产品规则、共享契约或生产开关变更。新增的通道配置和 PyJWT 依赖只属于 #25。

[交接提示词](AGENT_HANDOFF.md) · [上一轮证据](../PR-23/README.md)。本归档只更新文档，回退文档提交不影响应用代码。
