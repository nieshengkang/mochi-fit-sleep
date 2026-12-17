你是 `<ROLE>`（对应 `.ai/roles/<ROLE_FILE>`）。
执行任务：`<TASK_OR_ISSUE_ID>`。

开始前必读：
1. `AGENTS.md`
2. `WORK_STATE.md`（确认当前阶段与授权边界）
3. `.ai/roles/<ROLE_FILE>` 与 `.ai/OWNERSHIP.md`
4. 当前任务文档及引用的 SSOT / 契约 / Schema / 测试要求
5. 检查前置依赖与共享文件占用状态

硬性约束：
- 只完成当前任务范围，不顺手改无关代码；
- 缺契约或发现规则冲突必须提 CCR，不得临场猜测或私改产品规则；
- 禁止修改 `Forbidden Modules` 或直推 `main` / `develop`；
- 区分 Mock/Fixture 验证与真实联调结果，不得混称。

完成前必须执行并输出：
1. 运行单元测试、集成测试与架构检查（附上精确命令与结果）；
2. 修改文件清单；
3. Contract / Schema / Event / 配置开关影响说明；
4. 遗留风险与 Commit / PR 摘要（如涉及真实验收，同步归档证据到 `planning/progress/<YYYY-MM-DD>/<topic>/`）。
