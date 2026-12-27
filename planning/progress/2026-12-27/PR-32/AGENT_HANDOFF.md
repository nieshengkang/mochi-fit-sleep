# 煤球运动睡眠助手 · 合并 #32 后的接续提示词

请接手 [nieshengkang/mochi-fit-sleep](https://github.com/nieshengkang/mochi-fit-sleep)。使用 Swarm it 模式，含主控最多 10 个智能体。先读当前工作区的 `AGENTS.md`、`WORK_EXECUTION_PROTOCOL.md`、`.ai/OWNERSHIP.md`，再核对 `WORK_STATE.md`、`planning/ISSUE_CATALOG.csv`、`planning/OPEN_DECISIONS.md`、`planning/BLOCKED_QUEUE.md` 和 SSOT、双端 App 补充裁决、验收矩阵。主控负责台账和集成。常规技术选择自行处理，不跨越产品、合并、上线和真实数据审批边界。

## 先确认远端

[#32](https://github.com/nieshengkang/mochi-fit-sleep/pull/32) 已合入 `develop`，合并提交 [b3bbecc](https://github.com/nieshengkang/mochi-fit-sleep/commit/b3bbeccd669504e48c946a165ba4eb26f44d4ae1) 的[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52066428770) 通过。不要重复合并。[#33](https://github.com/nieshengkang/mochi-fit-sleep/pull/33)（[fb9ec5c](https://github.com/nieshengkang/mochi-fit-sleep/commit/fb9ec5c55285717bb1c9685e096d119ce5e025d6)，[PR CI 8/8 通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52068726960)） 和本交接所在的独立文档分支 `docs/pr32-integration` 尚未合入。main 仍为 `257d60b`。先复核最新状态。

```powershell
git status -sb
git remote get-url origin
git fetch origin develop main
git log -4 --first-parent --merges --oneline origin/develop
gh pr view 33 -R nieshengkang/mochi-fit-sleep --json state,baseRefName,headRefOid,mergeStateStatus,statusCheckRollup,url
gh pr list -R nieshengkang/mochi-fit-sleep --state all --head docs/pr32-integration --json number,state,headRefOid,url
gh run list -R nieshengkang/mochi-fit-sleep --branch develop --event push --limit 3
```

保留原预览工作区、未提交的画布模板、同步守护进程和证据指纹。禁止直接推送 develop 或 main。不得启用未批准的外部通道。

## 下一步

1. 核对[合并证据](README.md)与[专题测试与复验命令](https://github.com/nieshengkang/mochi-fit-sleep/blob/fb9ec5c55285717bb1c9685e096d119ce5e025d6/planning/progress/2026-12-27/record-integrity/README.md)。#33 修复授权输入、运动和助眠恢复、撤回待确认、取消时的迟到写入、晨记冲突重试。后端 77/77、Flutter 200/200、隔离联调 20/20。回环 HTTP 已测先 404 再落库、丢回执和控制器重建，真实系统重启仍待验收。
2. 新 PR 需另行获准。若均获批且未指定顺序，建议先合入文档归档，再合入 #33。逐个锁定受检头，每次按 develop 合并 SHA 跟踪全量 CI，全部通过才处理下一个。同步任务台账、全景与本提示词。回退前核实本机待取消队列，旧客户端不识别新增的取消字段。
3. [运动和助眠取消后的迟到写入](https://github.com/nieshengkang/mochi-fit-sleep/blob/fb9ec5c55285717bb1c9685e096d119ce5e025d6/planning/ccr/CCR-20261227-APP-11-activity-cancellation.md)与[跨设备晨记的身份核对](https://github.com/nieshengkang/mochi-fit-sleep/blob/fb9ec5c55285717bb1c9685e096d119ce5e025d6/planning/ccr/CCR-20261227-APP-13-journal-identity.md)仍待裁决。持续 404 不等于已删除。跨设备同日新建替换与提交之间仍有竞态。未经批准不得新增接口或改动生产行为。
4. 补齐资源后按 E03 至 E06、跨端同日重建、C09/C10 和真实通道顺序复测。记录提交、机型、系统、步骤与脱敏结果，不把替身、隔离回环、合成帧或无签名构建算作真机通过。

## 四批次成果和遗留

[四批次报告](../../2026-12-26/release-readiness/README.md) · [真实联调与恢复](../../2026-12-26/release-readiness/operations.json) · [通道说明](../../../../backend/PROVIDERS.md) · [注销与隐私](../../../../backend/DELETION_REHEARSAL.md)

1. 微信小程序换码、Apple 令牌验签、回环 TLS SMTP 和发信失败回滚已在隔离环境验证。微信换码响应和 Apple 公钥获取使用替身。默认开关关闭，缺少配置时拒绝启用。微信原生拉起仍待平台资质与 SDK，需完成确认页和真实回跳。Apple 跨实例重放、同步发信时差、邮件送达后数据库提交失败仍要评审，必要时走契约变更流程。
2. 注销清理仅允许使用明确启用的隔离测试库，验证失败回滚、重试、跨账号保护。Q02 保留例外与执行时限签核之前禁止真实调度。已合入的 #30 隔离运行完成 96 次首页读取和 15 表 111 行恢复。未测生产容量。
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
