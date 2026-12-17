# Work Execution Protocol

本协议定义主控 AI（Work / Orchestrator）、执行 AI（Workers）与人类决策者（CTO）之间的协作状态机与门禁规则。

---

## 1. 角色定位

- **主控 AI（Work / Orchestrator）**：项目经理 + 架构治理者 + 需求追踪与台账维护者。负责校验基线、拆分近期任务、管理依赖与阻断、做集成复核与台账同步；**不充当一个持续数周写全项目代码的超级单线程**。
- **执行 AI（Workers）**：按 `.ai/roles/` 扮演具体岗位，在隔离 Worktree / 独立分支中完成单个任务或垂直切片，跑完测试并提交 PR 后结束上下文。
- **人类决策者（CTO）**：负责产品目标、业务裁决、重大契约审批、体验验收与合并/发布批准。

## 2. 宏观阶段状态机

```text
W0 BOOTSTRAP_VALIDATION（基线校验，不写业务代码）
  → W1 EXECUTION_READY（输出近期可并行队列，等人工批准）
    → W2 WAVE_IN_PROGRESS（并发执行任务/专题切片，跟踪 PR/CI/CCR/Blocker）
      → W3 INTEGRATION_REVIEW（合并后做跨模块一致性与核心链路复核）
        → W4 NEXT_WAVE_PLANNING（只滚动细化下 1~2 周，不一次写死全项目）
          → 循环 W1~W4
            → RELEASE_CANDIDATE（发布候选与上线前验收）
              → RELEASE（人工独立批准合并 main）
```

> 说明：`Wave N` 是研发批次号，`W0~W4` 是流程阶段，两者不是同一个编号。

### 各阶段约束
- **W0**：校验文档完整性、检查基线冲突、登记未决事项；禁止重设计产品或提前写业务代码。
- **W1**：输出可并行任务/切片清单（明确 Owner、依赖、允许/禁止目录、验收与测试要求）；获人工批准后方可开工。
- **W2**：严格按契约与所有权推进。支持两种交付粒度：
  - **单任务模式**：独立小 Issue → 独立分支/Worktree → 独立 PR；
  - **垂直专题切片模式（推荐中后期/跨端特性）**：同一专题分支内按「裁决与契约 → 后端 → 前端 → 联调/E2E 证据」分提交推进，减少跨端空等。
- **W3**：基于已合并到 `develop` 的真实代码与 CI 产物做集成检查，并执行一次 **docs-only 台账重核**（逐条对照 `git log --merges` 更新 `WORK_STATE.md` 与 `ISSUE_CATALOG.csv`，防止文档漂移）。
- **W4**：滚动规划下一波 1~2 周可执行任务。

## 3. 人工审批门禁（Human Approval Gate）

以下动作**必须**获得人类明确批准，且**互不等价、不得外推**：
1. 修改 SSOT 或做新的产品规则裁决；
2. 将新能力加入 V1 范围；
3. 重大共享契约（API / Schema / Event）变更；
4. 启动新一波开发（批准规划 ≠ 批准开发）；
5. 合并 PR 到 `develop`；
6. 开启默认关闭的生产开关或发布到 `main`。

## 4. Ready Definition（任务准入门禁）

一个任务仅在满足以下条件时才可标记为 `READY`：
- 产品规则无歧义；
- Owner Role 与 `Allowed / Forbidden Modules` 明确；
- 必要契约已存在（或本任务第一步负责补齐契约并获批）；
- 前置依赖已完成，或已明确可通过契约/Mock 独立推进；
- Acceptance Criteria 与 Required Tests 完整；
- 无未解决的 Blocking CCR。

## 5. 需求追踪门禁（Traceability Gate）

持续维护：`SSOT/PRD → Capability/Epic → Issue/Slice → PR → Test Evidence`
- PRD 有需求但无任务：标记漏开发；
- 任务无来源依据：疑似扩需求，须人工确认；
- 核心/P0 任务无自动化测试要求：禁止进入 `READY`。
