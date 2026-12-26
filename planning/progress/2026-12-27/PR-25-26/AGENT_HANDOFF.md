# 煤球运动睡眠助手 · 合并 #25 和 #26 后的接续提示词

请接手 [nieshengkang/mochi-fit-sleep](https://github.com/nieshengkang/mochi-fit-sleep)。使用 Swarm it 模式，含主控最多 3 个智能体。先读当前工作区的 `AGENTS.md`、`WORK_EXECUTION_PROTOCOL.md`、`.ai/OWNERSHIP.md`，再核对 `WORK_STATE.md`、`planning/ISSUE_CATALOG.csv`、`planning/OPEN_DECISIONS.md`、`planning/BLOCKED_QUEUE.md` 和 SSOT、双端 App 补充裁决、验收矩阵。主控负责台账和集成。常规技术选择自行处理，不跨越产品、合并、上线和真实数据审批边界。

## 先确认远端

[#25](https://github.com/nieshengkang/mochi-fit-sleep/pull/25)（[`dda21ea`](https://github.com/nieshengkang/mochi-fit-sleep/commit/dda21ea9165295d6ecd258a0c29f93bac0350c23)，[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51977814199)）、[#26](https://github.com/nieshengkang/mochi-fit-sleep/pull/26)（[`5d3a2d1`](https://github.com/nieshengkang/mochi-fit-sleep/commit/5d3a2d1e0b3be552986bb11cfdb47f61e8ea3dff)，[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51978656718)） 均已批准并依次合入 develop。两次合并后全量 CI 均成功，无需重跑或重建。归档分支 `docs/pr25-26-integration` 只维护台账、画布和本提示词。先查该分支 PR，若未合入则等待单独合并授权。不直接推送 main/develop。

```powershell
git status -sb
git remote get-url origin
git fetch origin develop main
git log -4 --first-parent --merges --oneline origin/develop
gh pr list -R nieshengkang/mochi-fit-sleep --state all --head docs/pr25-26-integration --json number,state,headRefOid,url
```

以后续真实的 origin/develop 为准，新任务在独立工作区进行。保留原有画布守护进程、用户修改和证据基线。批准下一项合并后锁定受检提交并按合并 SHA 跟踪 develop push，确认 7 个执行作业通过后同步归档。未获发布授权。

## 四批次成果和遗留

[验证报告](README.md) · [真实联调与恢复](../../2026-12-26/release-readiness/operations.json) · [通道说明](../../../../backend/PROVIDERS.md) · [注销与隐私](../../../../backend/DELETION_REHEARSAL.md)

1. 微信小程序换码、Apple 令牌验签、回环 TLS SMTP 和发信失败回滚已在隔离环境验证。微信换码响应和 Apple 公钥获取使用替身。默认开关关闭，缺少配置时拒绝启用。微信原生拉起仍待平台资质与 SDK，需完成确认页和真实回跳。Apple 跨实例重放、同步发信时差、邮件送达后数据库提交失败仍要评审，必要时走契约变更流程。
2. 注销清理仅允许使用明确启用的隔离测试库，验证失败回滚、重试、跨账号保护。Q02 保留例外与执行时限签核之前禁止真实调度。后端 67/67，隔离联调 18/18，96 次首页读取和 15 表恢复通过。未测生产容量。
3. Flutter 110/110。发行构建要求 HTTPS，三个业务网关不跟随重定向。已补临时签名、音源预检、发布隔离和 Compose 断库恢复。正式签名和音源缺失，禁止用测试证书或合成雨声代替发行验收。
4. 正式任务 15 项，11 DONE、2 REVIEW、2 BLOCKED，另有 1 项候选。含候选 11/16（68.8%）。继续按 49 个需求编号和 28 个业务操作复核覆盖范围，不把映射等同验收。

**待办顺序** 先复核归档及未测清单。外部资源具备后在隔离环境接入真实微信、Apple、邮件服务，核对凭据、回跳、取消、过期、注销和权限。之后按下表补原始证据。

| 事项 | 后续动作 |
|---|---|
| APP-08 · REVIEW | 取得授权音源后复测 15/30/60 分钟、末 15 秒渐弱、来电、耳机、锁屏与并行运动，参见[真机表](../../2026-12-20/APP-08/device-test-sheet.md) |
| APP-16 · REVIEW | 真实弱网、系统重启、蓝牙关闭、Keychain/KeyStore、TalkBack/VoiceOver、最低系统、正式签名及渠道验收 |
| APP-05/06 · BLOCKED | 依据 [GH 签核清单](../../2026-12-20/gh/signoff-checklist.md)确认型号、固件、地区、同意和阈值 |
| APP-15 · 候选 | [六组实机](../../2026-12-18/p1-app/device-matrix.csv) 均 NOT_RUN，开放 0/6。按型号分别审查实时心率和实测消耗，禁止估算 |
| Q02 / Q05 / Q06 | 法务定稿、埋点批准和兼容下限待定，保持未批能力关闭 |

证据归档至 `planning/progress/<日期>/<主题>/`。中文交付时区分实际运行、测试替身、未获授权及未执行项。
