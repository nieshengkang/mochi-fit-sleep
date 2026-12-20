# 01-SESSION-RECORDS-Contract · 会话、授权与核心记录 API 契约（v1.0）

- **状态**：已批准生效（`GC` 基础域 · 2026-12-18）
- **机器可读规范**：[openapi.yaml](openapi.yaml)（OpenAPI `3.1.0`）
- **关联 Schema 与裁决**：[01-SCHEMA-会话与核心记录-v1.0.md](../03-database/01-SCHEMA-会话与核心记录-v1.0.md) · [CCR-20261218-APP-03](../../planning/ccr/CCR-20261218-APP-03-session-records-contract.md) · [10-双端App与手环边界人工裁决补充-v1.0.md](../01-prd/10-双端App与手环边界人工裁决补充-v1.0.md)
- **范围声明**：本契约覆盖基础会话、保存授权、运动、助眠、晨记、装扮及注销 16 个 `/api/v1` 操作，以及 **2026-12-20 `GI + GC`（`CCR-20261220-APP-09`）批准的 12 个认证扩展操作**（默认 `fail-closed`）。**手环/健康平台数据（`GH + GC`）另行审批，当前默认关闭**。

---

## 1. 全局协议约定

1. **鉴权与身份隔离**：
   - 所有受保护接口使用 `Authorization: Bearer <sessionToken>`；
   - 服务端从有效会话查表取得 `accountId`，**严禁接收或信任客户端请求中的 `accountId` / `userId`**；
   - 账号处于 `deleting` / `deleted` 状态时拒绝一切业务写入，仅允许查询本人注销进度。
2. **时间与统计口径（`Asia/Shanghai`）**：
   - 传输时间戳统一为 **UTC 毫秒整数**，日期参数与返回日键统一为北京时间 `YYYY-MM-DD`；
   - 时间区间均为左闭右开 `[start, end)`，自然周从北京时间周一 `00:00:00` 起算；
   - 活动按 `startAtMs` 归属开始日；总分钟先累加实际秒数再向下取整（`floor(sum_seconds / 60)`）。
3. **写操作幂等**：
   - 全部写接口必填 `requestId`（ASCII 区分大小写，长度 `16..64`）；
   - 同账号同操作同 `requestId` 且载荷哈希一致 → 重放原成功响应，不重复计入或授奖；
   - 同账号同操作同 `requestId` 但载荷哈希不同 → 返回 `409 IDEMPOTENCY_CONFLICT`。
4. **标准错误响应与错误码**：
   - 统一信封：`{"error": {"code": "<CODE>", "message": "<human message>", "retryable": false, "details": {}}}`；
   - 19 个标准错误码：基础 12 个 `VALIDATION_ERROR` (400)、`SESSION_INVALID` (401)、`CONSENT_DISABLED` (403)、`ITEM_NOT_OWNED` (403)、`RECORD_NOT_FOUND` (404)、`IDEMPOTENCY_CONFLICT` (409)、`VERSION_CONFLICT` (409)、`TARGET_DAY_OCCUPIED` (409)、`RECORD_ALREADY_DELETED` (409)、`ACCOUNT_DELETING` (409)、`QUALIFICATION_NOT_MET` (422)、`SERVICE_UNAVAILABLE` (503)，以及 `CCR-20261220-APP-09` 增量 7 个 `TOKEN_INVALID_OR_EXPIRED` (400)、`AUTH_INVALID_CREDENTIALS` (401)、`USERNAME_TAKEN` (409)、`CHALLENGE_INVALID` (409)、`POLICY_VERSION_MISMATCH` (409)、`AUTH_ACCOUNT_LOCKED` (429)、`AUTH_CHANNEL_DISABLED` (503)。

---

## 2. 已批准操作清单（16 个 `/api/v1` 路径与操作）

| # | 方法与路径 | 用途 | 核心规则 |
|---|---|---|---|
| 1 | `GET /api/v1/me` | 读取当前会话身份、授权快照、装扮与奖杯权益 | 返回脱敏 `accountId`、`accountStatus`、`consent`、`wardrobe`、`serverTimeMs` |
| 2 | `POST /api/v1/auth/logout` | 退出登录 | 带 `requestId` 幂等令当前令牌失效，不删已确认历史 |
| 3 | `POST /api/v1/account/deletion-requests` | 提交账号注销申请 | 事务内将账号置 `deleting`、批量失效所有会话；`slaDeadlineAtMs` 按配置 `MOCHI_DELETION_SLA_BUSINESS_DAYS`（默认 `15` 工作日，按北京时间跳过周六周日）计算；`202` **仅此一次**返回受限 `statusToken` 与 `statusTokenExpiresAtMs` |
| 4 | `GET /api/v1/account/deletion-requests/{deletionRequestId}` | 查询注销处理进度 | **仅接受本单对应的受限 `Bearer <statusToken>`**（旧会话令牌已失效并返回 `401`；`statusToken` 不能访问其他接口） |
| 5 | `PUT /api/v1/me/consent` | 开启或撤回个人记录保存授权 | 新号默认 `saveEnabled=false`；与写入同序锁定 `account_consents` 并递增 `consentVersion`；撤回后拦截旧版本队列，开启不被锁死 |
| 6 | `POST /api/v1/workouts` | 提交/补传有效运动 | 6 类枚举；`300 <= seconds <= totalSec`；`sourceEntry="a03_result_exception"` 仅限当前结果页单条；同事务首次唯一授予 `star_trophy`；遇删除墓碑返回 `409` |
| 7 | `DELETE /api/v1/workouts/{workoutId}` | 删除单条运动 | 写 `deleted_at_ms` 墓碑，幂等重算，不收回已获 `star_trophy` |
| 8 | `POST /api/v1/sessions` | 提交/补传有效助眠播放 | 计划 `900`/`1800`/`3600` 秒，`300 <= seconds <= totalSec`；**不开放 `a03_result_exception`**；同事务首次唯一授予 `star_trophy` |
| 9 | `DELETE /api/v1/sessions/{sessionId}` | 删除单条助眠记录 | 写 `deleted_at_ms` 墓碑，幂等重算，不收回已获 `star_trophy` |
| 10 | `GET /api/v1/home/summary?day=YYYY-MM-DD` | 首页与助眠页汇总 | 夜间回顾 `[D-1 18:00, D 04:00)` **仅引服务端已确认且未删的 `stretch` 与 `sessions`** |
| 11 | `GET /api/v1/workouts/weekly?weekStart=YYYY-MM-DD` | 本周运动打卡与明细 | 自然周周一 `00:00` 起算，按开始日归属，先加秒再 `floor` 取整分钟 |
| 12 | `GET /api/v1/records/history` | 分类历史记录游标分页 | `category=workouts\|sessions\|journals`、`cursor`、`limit` |
| 13 | `PUT /api/v1/journals/{wakeDay}` | 创建或更新晨记 | `wakeDay` 限近 7 个自然日；`bedAtMs`/`wakeAtMs` 成对且可由 `clearTimes=true` 清空；无时间返回 `null`（不作 `0` 参与均值）；乐观锁 `expectedVersion`；**`Q04`：服务端不设卧床硬上限，客户端锁定编辑日并在 `APP-14` 增加 `>16h` 非阻断温柔提醒** |
| 14 | `POST /api/v1/journals/{journalId}/move` | 原子跨日移动晨记 | 同事务按日序锁定原日与目标日，目标日已占返 `409 TARGET_DAY_OCCUPIED` + 目标日快照 |
| 15 | `DELETE /api/v1/journals/{journalId}` | 删除晨记 | 带 `requestId` 与 `expectedVersion` 逻辑删除，允许删后同日重建 |
| 16 | `PUT /api/v1/me/wardrobe/equipped` | 保存煤球单件穿戴 | 6 件单选枚举；**按 `G0`/`PRD §09` 仅核验登录与物品归属（`star_trophy` 核验已授奖），不依赖 `saveEnabled`** |

*(基础 16 个路径与认证扩展 12 个路径的完整 Schema 定义详见 [openapi.yaml](openapi.yaml)。)*

### 2.1 `GI + GC` 登录通道与邮箱找回扩展（12 个操作 · `CCR-20261220-APP-09`）

> 以下全部受 `Settings` 配置开关控制且默认 `false`（`fail-closed`）：`MOCHI_AUTH_PASSWORD_ENABLED`、`MOCHI_AUTH_WECHAT_ENABLED`、`MOCHI_AUTH_APPLE_ENABLED`、`MOCHI_EMAIL_DELIVERY_ENABLED`。

| # | 方法与路径 | 开关与鉴权 | 核心规则 |
|---|---|---|---|
| 17 | `POST /api/v1/auth/password/register` | 密码开关 · 公开 | 校验 `acceptedPolicyVersion == MOCHI_CURRENT_POLICY_VERSION`；Argon2id 慢哈希；新账号强制 `saveEnabled=false, consentVersion=1` 并初始化 `moon_collar`；签发不透明会话令牌 |
| 18 | `POST /api/v1/auth/password/login` | 密码开关 · 公开 | 不区分用户名不存在或密码错（统一 `401 AUTH_INVALID_CREDENTIALS`）；连续失败达阈值临时锁定 `429 AUTH_ACCOUNT_LOCKED`；注销态拒登 `409 ACCOUNT_DELETING` |
| 19 | `POST /api/v1/auth/password/change` | 密码开关 · Bearer | 校验当前密码后更新 Argon2id 哈希，**同事务吊销全部活跃会话** |
| 20 | `POST /api/v1/auth/password/reset/request` | 密码+发信开关 · 公开 | 仅向已验证邮箱发送一次性重置令牌，统一 `202` 防枚举，严禁响应回传令牌 |
| 21 | `POST /api/v1/auth/password/reset/confirm` | 密码开关 · 公开 | 校验单次重置令牌与归属，改密后作废令牌并**吊销全部活跃会话** |
| 22 | `POST /api/v1/me/email/bind-request` | 密码+发信开关 · Bearer | 发起邮箱验证令牌，禁止抢占他人已验证邮箱 |
| 23 | `POST /api/v1/me/email/verify` | 密码开关 · 公开/Bearer | 消费单次验证令牌并写入 `email_verified_at_ms`（受生成列唯一约束保护） |
| 24 | `POST /api/v1/auth/wechat/challenges` | 微信开关 · 公开 | 创建绑定 `deviceBindingHash` 的一次性登录挑战（默认 TTL `180s`），仅此一次返回 `challengeSecret` |
| 25 | `POST /api/v1/auth/wechat/challenges/{challengeId}/confirm` | 微信开关 · 小程序确认 | 经服务端 `WechatCodeVerifier` 核验 `code`，禁止信任客户端直传 `openId` |
| 26 | `POST /api/v1/auth/wechat/challenges/{challengeId}/cancel` | 微信开关 · 公开 | 取消待确认挑战（需匹配 `challengeSecret` 或 `deviceBindingHash`） |
| 27 | `POST /api/v1/auth/wechat/exchange` | 微信开关 · 公开 | 行锁校验 `confirmed` + 未过期 + `challengeSecret` + `deviceBindingHash`，原子置 `consumed` 并按 `(wechat_miniapp, open_id)` 建/登账号，**绝不按昵称/union_id 自动合号** |
| 28 | `POST /api/v1/auth/apple/exchange` | Apple 开关 · 公开 | 经 `AppleIdentityTokenVerifier` 验签、`iss`/`aud`/`exp`/`nonce`，按 `(apple, sub)` 唯一映射，**绝不自动合号** |

---

## 3. 并发与异常验收矩阵（`T1`–`T8`）

服务端在真实 MySQL 8.4 / InnoDB 上须用**双独立并发连接**覆盖 [CCR-20261218-APP-03 §3](../../planning/ccr/CCR-20261218-APP-03-session-records-contract.md#L155-L167) 定义的全部 8 组场景：
- `T1` 跨账号越权（`404 RECORD_NOT_FOUND`）
- `T2` 同 `requestId` 同载荷重放 vs 异载荷冲突（`409 IDEMPOTENCY_CONFLICT`）
- `T3` 撤回保存与上传竞态（`account_consents` 行锁串行化 + `403 CONSENT_DISABLED`）
- `T4` `A03` 当前结果页单条运动例外 vs 历史游客数据不追溯
- `T5` 晨记乐观锁冲突（`409 VERSION_CONFLICT`）与原子跨日移动冲突（`409 TARGET_DAY_OCCUPIED`）
- `T6` 删除墓碑优先于迟到补传（`409 RECORD_ALREADY_DELETED`）
- `T7` 运动与助眠并发满 300 秒确认仅授予 1 枚 `star_trophy`
- `T8` 注销后旧会话/旧重试拦截（`401` / `409 ACCOUNT_DELETING`）与切号零串号
