# 04-api — 接口与契约目录（Contract First）

## 命名建议
- 按编号递增：`01-<领域>-Contract-v0.1.md`、`02-...`
- 若使用 OpenAPI，可放置 `openapi.yaml` 及契约校验脚本。

## 原则
- 前后端并行依赖本目录契约推进；
- 实现中发现字段缺失、错误码不清或状态码冲突时，**禁止私自加字段或猜接口**，先走 `.ai/templates/ccr-template.md` 补齐契约再编码。
