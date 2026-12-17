# 新项目 15 分钟启动填空清单

每次用本模板开启新项目时，按以下 6 步填空，**填完即可交给 AI 执行 `W0` 基线校验**，不需要一开始就把所有文档写全。

---

## 第一步：确定使用档位（1 分钟）

- **轻量版（Lite，推荐小型/MVP 项目）**：
  - 只填完下面 **第 2、3、5 步**，删除或暂不启用 `planning/ISSUE_CATALOG.csv` 中的多波次台账，直接按「垂直专题切片分支」推进。
- **完整版（Full，推荐中大型/多端项目）**：
  - 填完以下全部 6 步，并启用多角色并行、Worktree 隔离与定期台账重核。

## 第二步：初始化仓库与分支（2 分钟）

- 修改 `.github/CODEOWNERS`，确认审核人为你自己的 GitHub 账号。
- 在本地运行 `scripts/Init-LocalGit.ps1`（或直接在 GitHub 建好 `main` 和 `develop` 两个分支）。
- 建议在 GitHub 仓库设置中对 `main` / `develop` 开启 PR 合并保护，禁止 AI 直接 push。

## 第三步：写下最小 SSOT 与技术基线（5 分钟）

先填两份核心文档（几页纸即可，重点写**边界**而不是堆字数）：

1. 复制 `docs/00-ssot/01-SSOT-TEMPLATE.md` 为你的项目 SSOT，重点写清：
   - 核心业务目标与用户角色；
   - **V1 明确不做什么**（防 AI 自行扩需求）；
   - 不可违背的业务硬规则 / 状态机不变量。
2. 复制 `docs/02-architecture/01-TECH-BASELINE-TEMPLATE.md` 为技术基线，重点写清：
   - 语言、框架、数据库、目录结构；
   - 模块依赖边界与明确禁止的写法。

## 第四步：填充 `AGENTS.md` 与角色边界（4 分钟）

1. 打开根目录 [AGENTS.md](AGENTS.md)，替换所有 `{{...}}` 占位符，把最怕 AI 犯错的 5~10 条硬规则写进去。
2. 打开 `.ai/OWNERSHIP.md`，写清哪些共享文件（如根配置、锁文件、共享组件、数据库迁移目录）由谁独占编辑。
3. 按需增删 `.ai/roles/` 下的角色文件（默认提供 `backend.md`、`frontend.md`、`qa.md`；多端项目可拆成 `backend-core`、`frontend-web`、`frontend-miniapp` 等）。

## 第五步：接通最小 CI 门禁（2 分钟）

打开 `.github/workflows/ci.yml`：
- 保留现有的 `changes`（`paths-filter`）与 `governance-check`；
- 取消注释并填入你项目的构建、类型检查、单元测试、架构检查命令；
- **原则**：在写第一个业务功能前，先让空骨架的 CI 跑绿。

## 第六步：更新状态并启动 AI（1 分钟）

1. 打开 [WORK_STATE.md](WORK_STATE.md)，填入项目名、日期和初始目标。
2. 将 [FIRST-PROMPT.md](FIRST-PROMPT.md) 发给你的主控 AI（ChatGPT Work / Antigravity / Claude Code / Codex）。
3. 等 AI 输出 `W0` 基线校验结果与第一批可执行队列后，由你回复批准启动开发。
