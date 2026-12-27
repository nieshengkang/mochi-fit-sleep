# 煤球运动睡眠助手 · 合并 #31 和 #30 后的接续提示词

请接手 [nieshengkang/mochi-fit-sleep](https://github.com/nieshengkang/mochi-fit-sleep)。使用 Swarm it 模式，含主控最多 3 个智能体。先读当前工作区的 `AGENTS.md`、`WORK_EXECUTION_PROTOCOL.md`、`.ai/OWNERSHIP.md`，再核对 `WORK_STATE.md`、`planning/ISSUE_CATALOG.csv`、`planning/OPEN_DECISIONS.md`、`planning/BLOCKED_QUEUE.md` 和 SSOT、双端 App 补充裁决、验收矩阵。主控负责台账和集成。常规技术选择自行处理，不跨越产品、合并、上线和真实数据审批边界。

## 先确认远端

[#31](https://github.com/nieshengkang/mochi-fit-sleep/pull/31)（[5893c04](https://github.com/nieshengkang/mochi-fit-sleep/commit/5893c04b93b49949c53acea06749c83e1dd38f5e)，[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52062390955)） 和 [#30](https://github.com/nieshengkang/mochi-fit-sleep/pull/30)（[4f234c3](https://github.com/nieshengkang/mochi-fit-sleep/commit/4f234c3a4b86682fbf322f5c3edb4fd18d44e7f3)，[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52064662337)） 已按此顺序合入 develop，两次合并后全量 CI 均通过。不要重复合并。归档基线是 `4f234c3a4b86682fbf322f5c3edb4fd18d44e7f3`。main 仍为 `257d60b`，未发布。交接文档在独立分支 `docs/pr31-30-integration`，请以最新远端状态为准。

```powershell
git status -sb
git remote get-url origin
git fetch origin develop main
git log -4 --first-parent --merges --oneline origin/develop
gh pr list -R nieshengkang/mochi-fit-sleep --state all --head docs/pr31-30-integration --json number,state,headRefOid,url
gh run list -R nieshengkang/mochi-fit-sleep --branch develop --event push --limit 3
```

保留原预览工作区、未提交的画布模板、同步守护进程和证据指纹。禁止直接推送 develop 或 main。后续 PR 需单独合并授权。获批后锁定受检头，依次合并，每次按合并 SHA 确认 develop 全量 CI 成功后再处理下一项。

## 已合入的回归和接续动作

[合并证据](README.md) · [复验命令](../offline-acceptance/README.md) · [联调数据](../offline-acceptance/operations.json)

1. #31 归档 #29。#30 合入离线晨记、撤回、取消补偿、暂停与续播中断处理及日期边界修复。后端 76/76、Flutter 152/152、隔离联调 20/20。Android 与 iOS 编译通过，尚无正式签名和真机验收结论。
2. 优先复核[晨记并发裁决申请](../../../ccr/CCR-20261227-APP-13-journal-identity.md)。客户端在重试前核对 ID，但另一端可以在检查和提交间替换同日记录。服务端同时验证 ID 和版本、原操作只读查询仍待裁决，未经批准不得改变契约。
3. 设备及外部资源具备后，按 E03 至 E06、跨端同日重建、C09/C10 和真实通道的顺序补测。记录构建提交、机型、系统、步骤与脱敏结果。不得将替身、隔离回环、合成帧或无签名构建算作真机通过。

## 四批次成果和遗留

[四批次报告](../../2026-12-26/release-readiness/README.md) · [真实联调与恢复](../../2026-12-26/release-readiness/operations.json) · [通道说明](../../../../backend/PROVIDERS.md) · [注销与隐私](../../../../backend/DELETION_REHEARSAL.md)

1. 微信小程序换码、Apple 令牌验签、回环 TLS SMTP 和发信失败回滚已在隔离环境验证。微信换码响应和 Apple 公钥获取使用替身。默认开关关闭，缺少配置时拒绝启用。微信原生拉起仍待平台资质与 SDK，需完成确认页和真实回跳。Apple 跨实例重放、同步发信时差、邮件送达后数据库提交失败仍要评审，必要时走契约变更流程。
2. 注销清理仅允许使用明确启用的隔离测试库，验证失败回滚、重试、跨账号保护。Q02 保留例外与执行时限签核之前禁止真实调度。本次 #30 的隔离运行完成 96 次首页读取和 15 表 111 行恢复。未测生产容量。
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
