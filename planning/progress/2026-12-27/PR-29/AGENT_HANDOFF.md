# 煤球运动睡眠助手 · 合并 #29 后的接续提示词

请接手 [nieshengkang/mochi-fit-sleep](https://github.com/nieshengkang/mochi-fit-sleep)。使用 Swarm it 模式，含主控最多 3 个智能体。先读当前工作区的 `AGENTS.md`、`WORK_EXECUTION_PROTOCOL.md`、`.ai/OWNERSHIP.md`，再核对 `WORK_STATE.md`、`planning/ISSUE_CATALOG.csv`、`planning/OPEN_DECISIONS.md`、`planning/BLOCKED_QUEUE.md` 和 SSOT、双端 App 补充裁决、验收矩阵。主控负责台账和集成。常规技术选择自行处理，不跨越产品、合并、上线和真实数据审批边界。

## 先确认远端

[#29](https://github.com/nieshengkang/mochi-fit-sleep/pull/29) 已合入 `develop`，合并提交 [959dae9](https://github.com/nieshengkang/mochi-fit-sleep/commit/959dae967af69e74c5a403754daa62b97d8a2527) 的[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52057787153) 通过。不要重复合并。[#30](https://github.com/nieshengkang/mochi-fit-sleep/pull/30)（[f833518](https://github.com/nieshengkang/mochi-fit-sleep/commit/f8335182b8e761fc6598bed0e4827dd93ca50016)，[PR CI 8/8 通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52059596298)） 和这份交接所在的独立文档分支 `docs/pr29-integration` 尚未合入。先按以下命令复核实时状态。

```powershell
git status -sb
git remote get-url origin
git fetch origin develop main
git log -4 --first-parent --merges --oneline origin/develop
gh pr view 30 -R nieshengkang/mochi-fit-sleep --json state,baseRefName,headRefOid,mergeStateStatus,statusCheckRollup,url
gh pr list -R nieshengkang/mochi-fit-sleep --state all --head docs/pr29-integration --json number,state,headRefOid,url
```

保留原预览工作区、未提交画布模板、同步守护进程和证据指纹。禁止直接推送 develop 或 main。不得启用未批准的外部通道。

## 下一步

1. 核对[合并记录](README.md)及[专题测试与复验命令](https://github.com/nieshengkang/mochi-fit-sleep/blob/f8335182b8e761fc6598bed0e4827dd93ca50016/planning/progress/2026-12-27/offline-acceptance/README.md)。#30 包含后端日期校验、晨记离线队列、取消新增和补偿删除、助眠计时与恢复快照。该分支验证了后端 76/76、Flutter 152/152、隔离联调 20/20。区分 develop 和 PR 分支的证据。
2. 优先复核[晨记跨设备并发裁决申请](https://github.com/nieshengkang/mochi-fit-sleep/blob/f8335182b8e761fc6598bed0e4827dd93ca50016/planning/ccr/CCR-20261227-APP-13-journal-identity.md)。现有客户端在重试前比对原 ID，但若另一端在检查和提交之间替换同日记录，仍需服务器同时验证 ID 与版本。核对未知结果时也缺少只读查询。待人工批准前不得更改契约。不要把替身验证写作真机通过。
3. 获得对应 PR 的单独合并授权后，按批准顺序先核当前受检头及 CI，必要时同步最新 develop 并重新验 CI。每次合并后按合并 SHA 追踪 push 全量 CI，全部通过再推进下一次合并。同步台账、全景和提示词。若归档和开发的顺序变化，重新核对文档中的待合入标记，避免回退进度。
4. 在设备与外部条件具备后复测 E03 至 E06、跨端同日重建、C09/C10 和真实通道。记录构建提交、机型、系统、步骤和脱敏结果。

## 四批次成果和遗留

[四批次报告](../../2026-12-26/release-readiness/README.md) · [真实联调与恢复](../../2026-12-26/release-readiness/operations.json) · [通道说明](../../../../backend/PROVIDERS.md) · [注销与隐私](../../../../backend/DELETION_REHEARSAL.md)

1. 微信小程序换码、Apple 令牌验签、回环 TLS SMTP 和发信失败回滚已在隔离环境验证。微信换码响应和 Apple 公钥获取使用替身。默认开关关闭，缺少配置时拒绝启用。微信原生拉起仍待平台资质与 SDK，需完成确认页和真实回跳。Apple 跨实例重放、同步发信时差、邮件送达后数据库提交失败仍要评审，必要时走契约变更流程。
2. 注销清理仅允许使用明确启用的隔离测试库，验证失败回滚、重试、跨账号保护。Q02 保留例外与执行时限签核之前禁止真实调度。已合入的 #28 隔离基线恢复 15 表 87 行。#30 的隔离运行完成 96 次首页读取和 15 表 111 行恢复。未测生产容量。
3. 发行构建要求 HTTPS，三个业务网关不跟随重定向。已补临时签名、音源预检、发布隔离和 Compose 断库恢复。正式签名和音源缺失，禁止用测试证书或合成雨声代替发行验收。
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
