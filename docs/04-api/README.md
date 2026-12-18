# 04-api — 接口与契约目录（Contract First）

## 已批准契约基线
- **基础会话、授权与核心记录（`GC` 2026-12-18 批准生效）**：
  - 规范文档：[01-SESSION-RECORDS-Contract-v1.0.md](01-SESSION-RECORDS-Contract-v1.0.md)
  - 机器可读 OpenAPI 3.1：[openapi.yaml](openapi.yaml)
- **未批准 / 仍保持 `fail-closed`**：
  - 登录渠道扩展（微信快捷登录回跳兑换、账号密码、iOS Apple 登录）待 `GI + GC` 另批；
  - 手环心率、活动消耗及 HealthKit / Health Connect 接口待 `GH + GC` 另批。

## 命名建议
- 按编号递增：`01-<领域>-Contract-v1.0.md`、`02-...`
- 若使用 OpenAPI，可放置 `openapi.yaml` 及契约校验脚本。

## 原则
- 前后端并行依赖本目录契约推进；
- 实现中发现字段缺失、错误码不清或状态码冲突时，**禁止私自加字段或猜接口**，先走 `.ai/templates/ccr-template.md` 补齐契约再编码。
