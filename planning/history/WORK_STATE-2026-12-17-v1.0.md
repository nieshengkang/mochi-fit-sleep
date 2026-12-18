# Work State

> 唯一当前状态入口。严禁靠聊天历史推测项目进度；本文件保持“一页纸”精简，历史版本归档至 `planning/history/`。

- **PROJECT**: `煤球运动睡眠助手（mochi-fit-sleep）`
- **MODE**: `FULL`（初建保留完整治理骨架；W0 时可确认维持 `FULL` 或精简为 `LITE`）
- **STATE_VERSION**: `1.0`
- **UPDATED_AT**: `2026-12-17`
- **CURRENT_PHASE**: `W0_BOOTSTRAP_VALIDATION`
- **CURRENT_STATUS**: `SCAFFOLD_READY_AWAITING_W0`
- **VERIFIED_BASELINE**: `main 与 develop 本地基线已建立（含 V1.0 图标精修版与 AI 治理架构；尚未推送远端，尚未合并正式版业务代码）`
- **NEXT_PHASE**: `待人工确认开启下一步（拍板正式版技术栈与治理档位后，执行 W0 基线校验并启动需求拆解）`
- **CURRENT_AUTHORIZATION**: `仅授权完成 AI Coding 基础架构搭建；未授权执行需求拆解、修改 SSOT、编写业务代码、执行 Git 提交/推送或合并分支`

---

## 1. 当前结论与进行中事项

- 已复用 `ai-coding-starter` 完成仓库 AI 协作治理骨架搭建（`.ai/`、`.github/`、`docs/`、`planning/`、`scripts/` 与根目录规范文件）；
- 已挂载 [01-PRD-煤球运动睡眠助手-v1.0.md](../../docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md)，并起草 [01-SSOT-煤球运动睡眠助手-v1.0.md](../../docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md) 与 [01-TECH-BASELINE-煤球运动睡眠助手-v1.0.md](../../docs/02-architecture/01-TECH-BASELINE-煤球运动睡眠助手-v1.0.md)；
- 暂未执行需求拆解（`planning/ISSUE_CATALOG.csv` 与 `planning/issues/` 保持空白），等待人工开启下一步任务。

## 2. 当前阻断（Blockers）与待人工裁决

- 详见 [planning/BLOCKED_QUEUE.md](../../planning/BLOCKED_QUEUE.md)（当前无）与 [planning/OPEN_DECISIONS.md](../../planning/OPEN_DECISIONS.md)（已登记 `D00` 正式版技术选型与 `Q01`~`Q06` PRD 待确认项）。

## 3. 已验证里程碑与证据索引

- **2026-12-17（设计/原型交付基线）**：完成 100% 原创煤球 IP 资产、9 页交互原型与 UI 视觉交付总览（`图标精修版/煤球运动睡眠助手.html`、`图标精修版/PRD_煤球运动睡眠助手_图标精修版.html`、`图标精修版/UI视觉交付总览_图标精修版.png`）。

## 4. 遗留风险与红线提醒

- `develop` 用于研发集成，`main` 仅用于正式发布；
- 任何未实际执行的验收项（如微信真机锁屏音频、生产迁移、真实微信登录与注销时限）必须如实标注为“未执行”，不得外推为已完成。
