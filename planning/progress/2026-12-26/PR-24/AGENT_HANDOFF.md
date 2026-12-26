# 煤球运动睡眠助手 · 四批次后接续提示词

请接手 [nieshengkang/mochi-fit-sleep](https://github.com/nieshengkang/mochi-fit-sleep)。使用 Swarm it 模式，含主控最多 3 个智能体。先读当前工作区的 `AGENTS.md`、`WORK_EXECUTION_PROTOCOL.md`、`.ai/OWNERSHIP.md`，再核对 `WORK_STATE.md`、`planning/ISSUE_CATALOG.csv`、`planning/OPEN_DECISIONS.md`、`planning/BLOCKED_QUEUE.md` 和 SSOT、双端 App 补充裁决、验收矩阵。主控负责台账和集成。常规技术选择自行处理，不跨越产品、合并、上线和真实数据审批边界。

## 先确认远端

```powershell
git status -sb
git remote get-url origin
$repo = 'nieshengkang/mochi-fit-sleep'
gh pr view 24 -R $repo --json state,mergeCommit,mergedAt
gh run view 51968078558 -R $repo --json headSha,event,status,conclusion,jobs,url
gh pr view 25 -R $repo --json state,baseRefName,headRefName,headRefOid,mergeCommit,mergeStateStatus,url
gh pr checks 25 -R $repo
gh pr list -R $repo --state all --head docs/pr24-swarm-handoff --json number,state,url
git fetch origin develop main
git log -5 --first-parent --merges --oneline origin/develop
```

- [#24](https://github.com/nieshengkang/mochi-fit-sleep/pull/24) 已获批准并合入 `develop@05002af632a3d3379d2b7251ac18cf8e9be681b1`，归档 #23。[全量 push CI](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51968078558) 7/7 通过。不要重复合并。
- 新工作在 [#25](https://github.com/nieshengkang/mochi-fit-sleep/pull/25)，[交付提交 `1e9edb0` 的 CI](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51971759090) 8/8 通过，分支 `codex/swarm-release-readiness`，目标 develop。核对最新头提交，旧运行不能替代最新检查。若仍为 OPEN，先处理审核与 CI 问题，保持待合并。只在另获该 PR 的明确批准、全项绿灯且目标无误时，使用 `--match-head-commit` 锁定受检 SHA 合并。按实际合并 SHA 跟踪 develop push 全量 CI，核对 7 个必跑作业和 PR 专用 changes 跳过。更新台账、归档及实时全景。禁止直接推送 develop 或 main。
- 另查 `docs/pr24-swarm-handoff` 的归档 PR，单独核对授权与 CI。若 #25 已合入，按新 develop 建独立工作区。保留旧预览工作区、既有守护、画布模板和证据基线。按实际分支对照相应台账，切勿把分支测试视作已发布或真机通过。

## 四批次成果和遗留

[验证报告](README.md) · [真实联调与恢复](https://github.com/nieshengkang/mochi-fit-sleep/blob/1e9edb0360a5d51c3c394c78bacfbbfd07a42ff5/planning/progress/2026-12-26/release-readiness/operations.json) · [通道说明](https://github.com/nieshengkang/mochi-fit-sleep/blob/1e9edb0360a5d51c3c394c78bacfbbfd07a42ff5/backend/PROVIDERS.md) · [注销与隐私](https://github.com/nieshengkang/mochi-fit-sleep/blob/1e9edb0360a5d51c3c394c78bacfbbfd07a42ff5/backend/DELETION_REHEARSAL.md)

1. 微信小程序换码、Apple 令牌验签、回环 TLS SMTP 和发信失败回滚已在隔离环境验证。微信换码响应和 Apple 公钥获取使用替身。默认开关关闭，缺少配置时拒绝启用。微信原生拉起仍待平台资质与 SDK，需完成确认页和真实回跳。Apple 跨实例重放、同步发信时差、邮件送达后数据库提交失败仍要评审，必要时走契约变更流程。
2. 注销清理仅允许使用明确启用的隔离测试库，验证失败回滚、重试、跨账号保护。Q02 保留例外与执行时限签核之前禁止真实调度。后端 67/67，隔离联调 18/18，96 次首页读取和 15 表恢复通过。未测生产容量。
3. Flutter 110/110。发行构建要求 HTTPS，三个业务网关不跟随重定向。已补临时签名、音源预检、发布隔离和 Compose 断库恢复。正式签名和音源缺失，禁止用测试证书或合成雨声代替发行验收。
4. 正式任务 15 项，11 DONE、2 REVIEW、2 BLOCKED，另有 1 项候选。含候选 11/16（68.8%）。继续按 49 个需求编号和 28 个业务操作复核覆盖范围，不把映射等同验收。

**待办顺序** 先核对 #25 的合并授权、最新 CI 和审核意见。外部资源具备后在隔离环境接入真实微信、Apple、邮件服务，核对凭据、回跳、取消、过期、注销和权限。之后按下表补原始证据。

| 事项 | 后续动作 |
|---|---|
| APP-08 · REVIEW | 取得授权音源后复测 15/30/60 分钟、末 15 秒渐弱、来电、耳机、锁屏与并行运动，参见[真机表](../../2026-12-20/APP-08/device-test-sheet.md) |
| APP-16 · REVIEW | 真实弱网、系统重启、蓝牙关闭、Keychain/KeyStore、TalkBack/VoiceOver、最低系统、正式签名及渠道验收 |
| APP-05/06 · BLOCKED | 依据 [GH 签核清单](../../2026-12-20/gh/signoff-checklist.md)确认型号、固件、地区、同意和阈值 |
| APP-15 · 候选 | [六组实机](../../2026-12-18/p1-app/device-matrix.csv) 均 NOT_RUN，开放 0/6。按型号分别审查实时心率和实测消耗，禁止估算 |
| Q02 / Q05 / Q06 | 法务定稿、埋点批准和兼容下限待定，保持未批能力关闭 |

证据归档至 `planning/progress/<日期>/<主题>/`。中文交付时区分实际运行、测试替身、未获授权及未执行项。
