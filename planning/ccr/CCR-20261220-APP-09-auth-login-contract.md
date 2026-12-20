# CCR-20261220-APP-09 · 登录通道扩展与授权/注销状态凭据契约（GI + GC）

- **提出方**：Backend Engineer（`APP-09` 任务产出）
- **关联任务 / Issue**：`APP-09`（来源 `CCR-20261218-APP-01`、`G0`、`GC`、`GI`、`A02`、`A04`、`E06`、`Q02`、`Q03`）
- **当前 Contract**：
  - [01-SCHEMA-会话与核心记录-v1.0.md](../../docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md)
  - [01-SESSION-RECORDS-Contract-v1.0.md](../../docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md)
  - [openapi.yaml](../../docs/04-api/openapi.yaml)
- **状态**：**已批准（2026-12-20 人工 CTO 全部按推荐方案批准 `D1`～`D8`）**。
  > 边界声明：本 CCR 批准的是**契约结构、隔离环境账号密码通道实测路径、以及默认关闭（`fail-closed`）的微信/Apple/真实邮件配置开关**。**微信开放平台/小程序与 Apple 真实线上凭据、以及 `Q02` 法务正式条款主体仍未放行**。
- **发现的问题**（人话说明）：
  1. 基础 `GC` 契约只覆盖了登录后 `/me`、`/logout`、`/consent` 与注销接口，缺少 `GI` 登录通道表与接口（账号密码注册/登录/找回、微信一次性确认挑战回跳兑换、iOS Apple 登录）。
  2. 既有 `POST /api/v1/account/deletion-requests` 在事务内会吊销全部 `account_sessions`，但 `202` 响应未返回受限状态令牌，导致注销后无法凭受限凭据调用 `GET /api/v1/account/deletion-requests/{deletionRequestId}`。
  3. 既有 12 个错误码不足以在不泄露账号存在性的前提下清晰区分凭据错误、通道未启用、账户锁定、用户名占用、挑战失效、一次性令牌失效与协议版本不匹配。
- **是否已有 SSOT / PRD 支撑**：`YES`（[10-双端App与手环边界人工裁决补充-v1.0.md](../../docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md) §2.1–2.2、§2.4 及 `APP-09` 任务卡）。
- **是否涉及产品裁决**：`YES`（已于 2026-12-20 由人工 CTO 对 `D1`～`D8` 全部按推荐方案批准生效）。

---

## 1. 已批准决策摘要（`D1`～`D8` · 2026-12-20）

| 编号 | 决策事项 | 批准结论 |
|---|---|---|
| `D1` | 首期登录通道与开关 | `Settings` 中 `MOCHI_AUTH_PASSWORD_ENABLED`、`MOCHI_AUTH_WECHAT_ENABLED`、`MOCHI_AUTH_APPLE_ENABLED` **默认全部为 `false`（`fail-closed`）**；隔离测试/CI 显式开启密码通道，微信与 Apple 保持关闭直至取得真实资质 |
| `D2` | 密码慢哈希与依赖 | 引入 `argon2-cffi` 使用 **Argon2id**（每用户随机盐、恒定时间校验），同步更新 `backend/pyproject.toml` 与 `backend/uv.lock` |
| `D3` | 可选邮箱绑定与找回 | 落盘可选邮箱绑定、验证与密码找回一次性哈希令牌接口；`MOCHI_EMAIL_DELIVERY_ENABLED` 默认 `false`（未接入 SMTP 前拒接），严禁在 HTTP 响应回传令牌；单测通过端口注入内存 `EmailSender` |
| `D4` | 微信与 Apple 归并规则 | 微信采用 `login_challenge` 绑定 `deviceBindingHash` + 短 TTL（默认 `180s`）+ 单次兑换；外部身份按 `(provider, open_id)` 或 `(provider, apple_sub)` 唯一（`ascii_bin`），**严禁按昵称、未验证邮箱或 `union_id` 自动合号** |
| `D5` | 会话令牌与防爆破 | 沿用 `account_sessions` 不透明 CSPRNG 令牌（仅存 SHA-256），可配 `MOCHI_SESSION_TTL_SECONDS`（默认 `604800` / 7 天，暂不加 refresh token 表）；连续失败 `5` 次锁定 `15` 分钟；改密/找回重置/注销即时吊销全部活跃会话 |
| `D6` | 注销后状态查询凭据 | `account_deletion_requests` 增列 `status_token_hash`（`CHAR(64) ascii_bin`）；`POST` `202` 响应**仅此一次**返回 `statusToken`（只读本单、完成后或到期失效，禁止访问其他路由） |
| `D7` | `Q02` 告知版本与 SLA | 新增 `MOCHI_CURRENT_POLICY_VERSION`（隔离测试用 `draft-v0.1-isolated`）；注册同意协议与 `saveEnabled` 独立（新账号 `saveEnabled=false`、`consentVersion=1`）；`MOCHI_DELETION_SLA_BUSINESS_DAYS` 默认 `15`，按 `Asia/Shanghai` 跳过周六周日计算 |
| `D8` | 错误码扩展 | Additive-only 新增 7 个认证错误码（见 §3），不修改既有 12 个错误码语义 |

---

## 2. Schema 增量变更（Additive-only）

1. **`account_deletion_requests` 增列**：
   - `status_token_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL`（加唯一索引 `uq_del_status_token_hash`）
   - `status_token_expires_at_ms BIGINT UNSIGNED NULL`
2. **新增 4 张 `GI` 认证表**（所有业务键、用户名规范键、令牌哈希、外部身份标识均为 `ascii_bin`）：
   - `account_credentials`（`account_id` PK、`username_norm` UNIQUE、`username_display`、`password_hash`、`email_norm` nullable、`email_verified_at_ms` nullable、`failed_login_count`、`locked_until_ms`、`password_updated_at_ms`、`created_at_ms`、`updated_at_ms`；唯一约束 `uq_cred_verified_email` 通过生成列 `active_verified_email` 保证仅已验证邮箱参与全局唯一）
   - `external_identities`（`id`、`account_id`、`provider` ENUM `'wechat_miniapp'|'apple'`、`provider_subject` `ascii_bin`、`union_id` nullable `ascii_bin`、`created_at_ms`；`UNIQUE KEY uq_ext_provider_subject (provider, provider_subject)`）
   - `wechat_login_challenges`（`id`、`challenge_id` UNIQUE、`challenge_secret_hash`、`device_binding_hash`、`status` ENUM `'pending'|'confirmed'|'cancelled'|'consumed'|'expired'`、`confirmed_open_id` nullable、`confirmed_union_id` nullable、`consumed_account_id` nullable、`expires_at_ms`、`confirmed_at_ms` nullable、`consumed_at_ms` nullable、`created_at_ms`、`updated_at_ms`）
   - `one_time_auth_tokens`（`id`、`account_id`、`purpose` ENUM `'email_verify'|'password_reset'`、`target_email_norm`、`token_hash` UNIQUE、`expires_at_ms`、`used_at_ms` nullable、`revoked_at_ms` nullable、`created_at_ms`）

> 迁移策略：`APP-09` 首条线性 Alembic 迁移 `0001_auth_consent_core.py` 创建 `APP-09` 所需的 7 张 `GC` 核心表（`accounts`、`account_sessions`、`account_consents`、`account_wardrobes`、`account_rewards`、`idempotency_records`、`account_deletion_requests`）及上述 4 张 `GI` 表（共 11 张），并提供可验证的 `downgrade()`。`workouts`/`sleep_sessions` 留给 `APP-11` (`0002`)，`journals` 留给 `APP-13` (`0003`)。

---

## 3. API 契约与错误码增量变更

### 3.1 新增 7 个认证错误码（共 19 个）

| HTTP | `code` | 触发场景 | `retryable` |
|---|---|---|---|
| 400 | `TOKEN_INVALID_OR_EXPIRED` | 邮箱验证或密码找回令牌缺失、过期、已用或已作废 | `false` |
| 401 | `AUTH_INVALID_CREDENTIALS` | 用户名不存在或密码错误（统一文案防枚举） | `false` |
| 409 | `USERNAME_TAKEN` | 注册用户名规范值已被占用 | `false` |
| 409 | `CHALLENGE_INVALID` | 微信登录挑战不存在、已取消、已过期、已兑换或发起端绑定不匹配 | `false` |
| 409 | `POLICY_VERSION_MISMATCH` | 提交的协议/隐私版本号与当前配置版本不一致 | `false` |
| 429 | `AUTH_ACCOUNT_LOCKED` | 连续密码失败达到阈值触发临时锁定 | `true` |
| 503 | `AUTH_CHANNEL_DISABLED` | 对应登录/发信通道开关关闭或外部凭据未获批 | `false` |

### 3.2 新增/更新路径

- **更新**：`POST /api/v1/account/deletion-requests` `202` 响应增加 `statusToken`（仅此一次返回）与 `statusTokenExpiresAtMs`；`GET /api/v1/account/deletion-requests/{deletionRequestId}` 仅接受该单对应的 `Bearer <statusToken>`（注销后旧会话令牌拒接）。
- **新增账号密码与邮箱接口**（受 `MOCHI_AUTH_PASSWORD_ENABLED` / `MOCHI_EMAIL_DELIVERY_ENABLED` 管控）：
  - `POST /api/v1/auth/password/register`
  - `POST /api/v1/auth/password/login`
  - `POST /api/v1/auth/password/change`（登录态，成功后吊销全部会话）
  - `POST /api/v1/auth/password/reset/request`（非枚举统一返回 `202`）
  - `POST /api/v1/auth/password/reset/confirm`（消费单次令牌并吊销全部会话）
  - `POST /api/v1/me/email/bind-request`（登录态，验证归属，邮件发送受 `MOCHI_EMAIL_DELIVERY_ENABLED` 控制）
  - `POST /api/v1/me/email/verify`（登录态或单次令牌核验绑定，严禁覆盖他人已验证邮箱）
- **新增微信快捷登录挑战接口**（受 `MOCHI_AUTH_WECHAT_ENABLED` 控制，默认关）：
  - `POST /api/v1/auth/wechat/challenges`
  - `POST /api/v1/auth/wechat/challenges/{challengeId}/confirm`（需服务端验签 `WechatCodeVerifier`，禁止信任客户端直传 `openId`）
  - `POST /api/v1/auth/wechat/challenges/{challengeId}/cancel`
  - `POST /api/v1/auth/wechat/exchange`
- **新增 iOS Apple 登录接口**（受 `MOCHI_AUTH_APPLE_ENABLED` 控制，默认关）：
  - `POST /api/v1/auth/apple/exchange`（需 `AppleIdentityTokenVerifier` 验签、`iss`/`aud`/`exp`/`nonce`）

---

## 4. 影响范围、兼容性与回滚

- **模块影响**：`backend/`、`docs/03-database/`、`docs/04-api/`、`planning/ccr/`。不触碰 `frontend/`、保护基线、手环/健康平台域。
- **兼容性**：完全 Additive-only；未改动既有 16 个 `/api/v1` 路径中的活动/晨记/衣橱结构。
- **回滚**：关闭对应 `MOCHI_AUTH_*` / `MOCHI_EMAIL_DELIVERY_ENABLED` 环境变量即可立即止血（`fail-closed`）；数据库回滚执行 `alembic downgrade base`（仅限隔离测试库，生产环境禁止无备份删表）。
- **测试要求**：真实隔离 MySQL 8.4 / InnoDB 验证迁移往返、`ascii_bin` 区分大小写、Argon2id/防枚举/锁定、单次令牌防重放、双独立连接并发兑换挑战、并发授权切换（`T3`）、并发注销与旧会话拦截（`T8`）及 `statusToken` 作用域隔离。
