# 煤球运动睡眠助手 · PR #23 合入后的接续提示词

请接手 [nieshengkang/mochi-fit-sleep](https://github.com/nieshengkang/mochi-fit-sleep) 的 V1 / W2 工作。用 Swarm it 模式协作，最多 15 个智能体，按可用并发分配互不冲突的任务。由主控统一维护台账、集成、交叉复核和验证。常规技术选择自主处理，遇到外部阻断先推进其他已授权的工作。

## 第一步 · 核对实际基线

进入仓库后先读 `AGENTS.md`，再读 `WORK_EXECUTION_PROTOCOL.md`、`.ai/OWNERSHIP.md`、`WORK_STATE.md`、`planning/ISSUE_CATALOG.csv`、`planning/BLOCKED_QUEUE.md`、`planning/OPEN_DECISIONS.md` 和 `planning/progress/2026-12-18/p1-app/issues.md`。按 SSOT、PRD 与 G0 双端 App 补充裁决执行。先查远端最新状态，避免在旧分支重复合并、开 PR 或重跑 CI。

```powershell
Get-Content -Raw -Encoding UTF8 AGENTS.md
git status -sb
git remote get-url origin
$repo = 'nieshengkang/mochi-fit-sleep'
gh pr view 23 -R $repo --json state,baseRefName,headRefOid,mergeCommit,mergedAt,url
gh run view 51962061178 -R $repo --json headSha,event,status,conclusion,jobs,url
gh pr list -R $repo --state all --base develop --head docs/pr23-integration-evidence --json number,state,url,headRefOid,mergeCommit
git fetch origin develop main
git log -5 --first-parent --merges --oneline origin/develop
```

- [PR #21](https://github.com/nieshengkang/mochi-fit-sleep/pull/21) 与 [PR #22](https://github.com/nieshengkang/mochi-fit-sleep/pull/22) 已合入，合并后全量 CI 分别为 [51951351691](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51951351691) 和 [51953986258](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51953986258)，均通过。
- [PR #23](https://github.com/nieshengkang/mochi-fit-sleep/pull/23) 已获单独批准，2026-12-26 22:35:27（北京时间）从 `codex/swarm-acceptance@b9a52d7` 合入 `develop@0ad9ccae5853621b2472237f02931232e6223e47`。[PR CI](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51958253425/attempts/2) 8/8 通过。[合并后全量 CI](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51962061178) 7 个执行作业全部通过。详见[合并记录](README.md)。不要再次合并 #23。
- 本次归档使用 `docs/pr23-integration-evidence`，只更新台账、画布、证据和交接文档。查该分支的 PR 状态，若未合并，核对文档 CI 和审核意见，等待针对该 PR 的合并授权。获得批准后，锁定重新核验的头提交合入 develop，按实际合并 SHA 跟踪 push 全量 CI，再刷新现有画布并核对分支、时间和任务状态。若已合并，基于当前 `origin/develop` 新建独立工作区继续。
- `main` 在归档时为 `257d60b`。本轮没有发布。禁止直接推送 `main` 或 `develop`。逐项遵守执行协议第 3 节，已有合并授权只覆盖 #1～#23。保留用户未提交的修改，保护产品基线、素材、共享契约和默认关闭的开关。

## 已经验证的内容

[暂停结算与撤回重试报告](../APP-16-recovery/README.md)含复现步骤及精确命令。[真实 HTTP](../APP-16-recovery/http.json) 与[契约检查](../APP-16-recovery/contracts.json)可供复核。

- 处理 300 秒边界、末帧与改档竞态，过期或切号后旧播放段不再保存。撤回回执丢失后冻结待传项，用原操作号重试。丢弃迟到的跨账号响应，写盘失败不误报已排队。
- 新增两个本地可选字段 `revocationAttempt`、`pendingRevocation`。无服务端迁移，无 API、Schema、事件和生产开关变更。如果队列、安全存储均无法写入，旧副本也无法清理，当前进程可停止上传，无法保证跨重启持久性。
- Flutter 105/105，后端 38/38，隔离 MySQL 8.4.13、FastAPI、Dart 与 Flutter 联调 16/16，迁移 14 → 0 → 14，契约检查 5/5。时钟和安全凭据存储使用测试替身。移动包扫描器 24/24，架构检查 5/5、门禁单测 6/6、需求映射 49/49。Android 两种构建均为调试签名，iOS 仅无签名构建。
- 正式任务 15 项，11 DONE、2 REVIEW、2 BLOCKED。另有 1 项候选，含候选共 11/16（68.8%）。CI 或合成回放通过不改变真机验收结论。

## 接下来的工作

1. 对照产品规则、验收矩阵和代码，优先推进已批准且不依赖实物的工作。真实微信、Apple 和 SMTP 在 `backend/app/ports.py` 仍有未配置的适配器，后续需在获批范围内完成接入、测试凭据、回跳、验签、邮件投递和注销链路验证。禁止提交密钥。Q02 法务文本、Q05 埋点批准、Q06 系统下限仍待确认。
2. **APP-08 保持 REVIEW**。使用[设备测试表](../../2026-12-20/APP-08/device-test-sheet.md)，补齐 iOS 和 Android 15/30/60 分钟连续锁屏、末 15 秒渐弱、来电、拔耳机、音频焦点和运动并行验证。当前 6 秒合成雨声是占位素材，取得授权音源替换后需复测。
3. **APP-16 保持 REVIEW**。补双端弱网、系统重启、蓝牙关闭、Keychain/KeyStore、小屏大字、读屏、兼容下限、正式签名和外部服务验收。测试 APK 和 iOS 无签名构建均不能用于发行验收。
4. **APP-05/06 保持 BLOCKED，APP-15 保留候选**。按 [GH 签核清单](../../2026-12-20/gh/signoff-checklist.md)确认设备、地区、固件、同意和阈值。当前[六组设备](../../2026-12-18/p1-app/device-matrix.csv)全部 NOT_RUN，实测 0/6，开放 0/6。取得准入后分平台验证授权、连接、断连、重连与锁屏后台。按型号分开评审实时心率和可靠活动消耗，不做估算。
5. 同步画布时沿用项目现有守护进程和分享范围，核对 `develop` 视角的 SHA、CI 和任务状态。区分仓库归档、实时画布和原工作区的本地视角。不得通过重设证据基线消除待复核提示。

使用独立分支提交，保留测试证据到 `planning/progress/<日期>/<主题>/`。交付时用中文列出改动、PR、实际提交、CI 链接及结果、尚需设备或审批的事项。未执行的测试写明原因，禁止以模拟结果代替真机验收。
