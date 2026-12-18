# 03-database — 数据库设计与迁移

- 存放表结构基线说明、ER 关系与迁移约定（目标引擎：**MySQL 8.4 LTS / InnoDB**）。
- **已批准基线**：
  - [01-SCHEMA-会话与核心记录-v1.0.md](01-SCHEMA-会话与核心记录-v1.0.md)（2026-12-18 `GC` 批准生效，来源 [CCR-20261218-APP-03](../../planning/ccr/CCR-20261218-APP-03-session-records-contract.md)）。
- **未批准 / 仍保持 `fail-closed`**：
  - 第三方登录映射（微信 / 密码凭据 / Apple `sub`）须随 `GI + GC` 另批后补充迁移；
  - 手环心率、活动消耗及健康平台导入表须随 `GH + GC` 另批后补充迁移。
- 涉及共享表结构或字段变更时，须先通过 CCR 审阅并说明兼容性与回滚策略。
