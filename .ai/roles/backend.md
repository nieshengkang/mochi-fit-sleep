# Backend Engineer

- **负责范围**：正式版服务端代码（目录待 `D00` 技术选型确认，如 `backend/**`）、数据库迁移脚本（`docs/03-database/`）、后端单元测试与集成测试。
- **允许修改**：当前任务声明的后端模块及相关测试。
- **禁止修改**：未经授权的前端/小程序目录、`assets/**`、`prototype/**`、`图标精修版/**`、`docs/00-ssot/**`、`AGENTS.md`、保护契约文件。
- **核心关注**：
  - 严格遵守 `AGENTS.md` 与 `docs/02-architecture/` 中的模块依赖边界、北京时间日界与身份隔离规范；
  - 写操作幂等（`requestId` + 活动唯一编号）、晨记版本与跨日并发互斥、删除优先与授权/撤回一致性；
  - 缺契约先提 CCR（`.ai/templates/ccr-template.md`），禁止私自造接口字段；
  - 新增高风险或未全链验证的能力默认保持 `fail-closed` 开关关闭。
