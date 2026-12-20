# 01-SCHEMA · 会话、授权与核心记录基线（v1.0）

- **状态**：已批准生效（`GC` 基础域 · 2026-12-18）
- **来源裁决**：[CCR-20261218-APP-03](../../planning/ccr/CCR-20261218-APP-03-session-records-contract.md) · [01-SSOT](../00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md) · [10-双端App与手环边界人工裁决补充-v1.0.md](../01-prd/10-双端App与手环边界人工裁决补充-v1.0.md)
- **目标数据库**：`MySQL 8.4 LTS / InnoDB`（默认字符集 `utf8mb4`，排序规则 `utf8mb4_0900_ai_ci`；关键业务键、幂等键、令牌哈希与外部身份标识必须显式使用 `ascii_bin` 或 `utf8mb4_bin` 区分大小写）。
- **迁移工具**：Alembic 单一线性迁移历史（每次迁移须同时提供可验证 `upgrade()` 与可逆 `downgrade()`）。
- **范围声明**：本 Schema 覆盖基础会话、保存授权、6 项运动、3 档助眠、近 7 日晨记、装扮权益、幂等与注销请求 **10 张核心表**，以及 **2026-12-20 `GI + GC`（`CCR-20261220-APP-09`）批准的 4 张登录通道表**（共 14 张）；手环/健康指标表仍待 `GH + GC` 另批。

---

## 1. 全局设计硬约束

1. **时间戳与日界**：所有持久化时间戳采用 `BIGINT UNSIGNED` 存储 **UTC 毫秒整数**；自然日采用 `DATE`（或 `CHAR(10) CHARACTER SET ascii COLLATE ascii_bin` 存北京时间 `YYYY-MM-DD`，本基线统一用 `CHAR(10) CHARACTER SET ascii COLLATE ascii_bin` 以避免时区转换歧义）。
2. **禁止信任客户端账号**：所有业务表以 `account_id` 作为强外键/归属列，查询与更新一律带 `WHERE account_id = :session_account_id`。
3. **大小写敏感键**：`account_id`、`request_id`、`workout_id`、`session_id`、`journal_id`、`deletion_request_id`、`token_hash` 均使用 `ascii_bin`（区分大小写且索引紧凑）。
4. **固定加锁顺序（防死锁）**：
   - 任何写入或撤回事务涉及授权核验时：**先锁 `account_consents(account_id)` → 再锁目标业务行 / 幂等键 → 最后尝试 `account_rewards`**；
   - 晨记跨日移动事务：**先锁 `account_consents(account_id)` → 再按 `LEAST(from_wake_day, to_wake_day)` 到 `GREATEST(from_wake_day, to_wake_day)` 固定顺序锁定两日记录**。

---

## 2. 核心表清单（10 张）

### 2.1 `accounts`（账号主体表）

| 列名 | 类型与约束 | 说明 |
|---|---|---|
| `id` | `BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY` | 内部自增代理主键 |
| `account_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE` | 对外脱敏账号标识（ULID/UUID） |
| `status` | `ENUM('active','deleting','deleted') NOT NULL DEFAULT 'active'` | `deleting` / `deleted` 态拒绝一切业务写入 |
| `created_at_ms` | `BIGINT UNSIGNED NOT NULL` | 创建 UTC 毫秒 |
| `updated_at_ms` | `BIGINT UNSIGNED NOT NULL` | 更新 UTC 毫秒 |
| `deleted_at_ms` | `BIGINT UNSIGNED NULL` | 完成注销时间戳 |

### 2.2 `account_sessions`（登录会话表）

| 列名 | 类型与约束 | 说明 |
|---|---|---|
| `id` | `BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY` | 主键 |
| `session_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE` | 会话标识 |
| `account_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 所属账号 |
| `token_hash` | `CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE` | 会话令牌 SHA-256 摘要（严禁存明文令牌） |
| `expires_at_ms` | `BIGINT UNSIGNED NOT NULL` | 过期 UTC 毫秒 |
| `revoked_at_ms` | `BIGINT UNSIGNED NULL` | 退出/注销/换号失效时刻 |
| `created_at_ms` | `BIGINT UNSIGNED NOT NULL` | 创建 UTC 毫秒 |
| 索引 | `KEY idx_sessions_account_active (account_id, revoked_at_ms, expires_at_ms)` | 退出与注销批量失效查询 |

### 2.3 `account_consents`（个人记录保存授权表）

| 列名 | 类型与约束 | 说明 |
|---|---|---|
| `account_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY` | 每账号一行 |
| `save_enabled` | `TINYINT(1) NOT NULL DEFAULT 0` | **新账号默认关闭（`0`）** |
| `consent_version` | `INT UNSIGNED NOT NULL DEFAULT 1` | 每次开关切换严格单调递增 `+1` |
| `policy_version` | `VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 最近同意的协议/隐私版本号 |
| `updated_at_ms` | `BIGINT UNSIGNED NOT NULL` | 最近授权或撤回 UTC 毫秒 |

### 2.4 `workouts`（运动记录表）

| 列名 | 类型与约束 | 说明 |
|---|---|---|
| `id` | `BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY` | 主键 |
| `account_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 归属账号 |
| `workout_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 客户端活动开始时生成的唯一编号 |
| `type` | `ENUM('walk','stretch','run','rope','strength','kettlebell') NOT NULL` | PRD §03.1 六项运动 |
| `start_at_ms` | `BIGINT UNSIGNED NOT NULL` | 活动开始 UTC 毫秒 |
| `ended_at_ms` | `BIGINT UNSIGNED NOT NULL` | 活动结束 UTC 毫秒 |
| `activity_day` | `CHAR(10) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 按 `start_at_ms` 换算北京时间 `YYYY-MM-DD` |
| `total_sec` | `INT UNSIGNED NOT NULL` | 对应运动计划秒数（600 / 900 / 1200） |
| `seconds` | `INT UNSIGNED NOT NULL` | 实际累计有效秒数（`CHECK (seconds >= 300 AND seconds <= total_sec)`） |
| `end_reason` | `VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | `completed` / `early_stop` / `recovered_stop` |
| `source_entry` | `ENUM('normal','a03_result_exception') NOT NULL DEFAULT 'normal'` | 是否来自游客结果页单条主动保存例外 |
| `consent_version` | `INT UNSIGNED NOT NULL` | 写入时校验通过的授权版本 |
| `confirmed_at_ms` | `BIGINT UNSIGNED NOT NULL` | 服务端首次确认 UTC 毫秒 |
| `deleted_at_ms` | `BIGINT UNSIGNED NULL` | 逻辑删除墓碑（非空即拦截迟到重传复活） |
| 约束与索引 | `UNIQUE KEY uq_workouts_account_wid (account_id, workout_id)`<br>`KEY idx_workouts_day (account_id, deleted_at_ms, activity_day, start_at_ms)`<br>`KEY idx_workouts_night (account_id, type, deleted_at_ms, start_at_ms)` | 周历汇总、夜间 `[D-1 18:00, D 04:00)` `stretch` 过滤及墓碑防复活 |

### 2.5 `sleep_sessions`（助眠播放记录表）

| 列名 | 类型与约束 | 说明 |
|---|---|---|
| `id` | `BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY` | 主键 |
| `account_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 归属账号 |
| `session_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 助眠会话唯一编号 |
| `track_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 首期仅允许单一默认预混曲目 |
| `start_at_ms` | `BIGINT UNSIGNED NOT NULL` | 开始播放 UTC 毫秒 |
| `ended_at_ms` | `BIGINT UNSIGNED NOT NULL` | 结束播放 UTC 毫秒 |
| `activity_day` | `CHAR(10) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 按 `start_at_ms` 换算北京时间 `YYYY-MM-DD` |
| `total_sec` | `INT UNSIGNED NOT NULL` | 计划档位（`CHECK (total_sec IN (900, 1800, 3600))`） |
| `seconds` | `INT UNSIGNED NOT NULL` | 实际播放有效秒数（`CHECK (seconds >= 300 AND seconds <= total_sec)`） |
| `interrupted` | `TINYINT(1) NOT NULL DEFAULT 0` | 异常重启/打断结算标记 |
| `end_reason` | `VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | `timer_ended` / `manual_stop` / `interrupted` |
| `consent_version` | `INT UNSIGNED NOT NULL` | 写入时校验通过的授权版本 |
| `confirmed_at_ms` | `BIGINT UNSIGNED NOT NULL` | 服务端确认 UTC 毫秒 |
| `deleted_at_ms` | `BIGINT UNSIGNED NULL` | 逻辑删除墓碑 |
| 约束与索引 | `UNIQUE KEY uq_sessions_account_sid (account_id, session_id)`<br>`KEY idx_sessions_night (account_id, deleted_at_ms, start_at_ms)` | 夜间回顾查询与墓碑防复活（**不开放 `a03_result_exception`**） |

### 2.6 `journals`（次晨晨记表）

| 列名 | 类型与约束 | 说明 |
|---|---|---|
| `id` | `BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY` | 主键 |
| `account_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 归属账号 |
| `journal_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 稳定晨记主键（跨日移动保持不变） |
| `wake_day` | `CHAR(10) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 北京时间起床日 `YYYY-MM-DD` |
| `active_wake_day` | `CHAR(10) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS (IF(deleted_at_ms IS NULL, wake_day, NULL)) STORED` | 仅未删除记录参与单日唯一性，允许删除后同日重建 |
| `mood` | `ENUM('good','fine','poor') NOT NULL` | 醒来感受 |
| `bed_at_ms` | `BIGINT UNSIGNED NULL` | 上床时间（与 `wake_at_ms` 同空或同有值） |
| `wake_at_ms` | `BIGINT UNSIGNED NULL` | 起床时间（须 `> bed_at_ms` 且北京时间自然日等于 `wake_day`） |
| `version` | `INT UNSIGNED NOT NULL DEFAULT 1` | 乐观锁版本号（每次修改/移动递增 `+1`） |
| `consent_version` | `INT UNSIGNED NOT NULL` | 最近确认写入时的授权版本 |
| `created_at_ms` | `BIGINT UNSIGNED NOT NULL` | 首次创建 UTC 毫秒 |
| `updated_at_ms` | `BIGINT UNSIGNED NOT NULL` | 最近修改/移动 UTC 毫秒 |
| `deleted_at_ms` | `BIGINT UNSIGNED NULL` | 逻辑删除墓碑 |
| 约束与索引 | `UNIQUE KEY uq_journals_account_jid (account_id, journal_id)`<br>`UNIQUE KEY uq_journals_active_day (account_id, active_wake_day)`<br>`CHECK ((bed_at_ms IS NULL AND wake_at_ms IS NULL) OR (bed_at_ms IS NOT NULL AND wake_at_ms IS NOT NULL AND wake_at_ms > bed_at_ms))` | 保证 `account + wakeDay` 活跃唯一、支持安全原子移日及删后重建 |

### 2.7 `account_wardrobes`（煤球装扮穿戴表）

| 列名 | 类型与约束 | 说明 |
|---|---|---|
| `account_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY` | 归属账号 |
| `equipped_outfit` | `ENUM('moon_collar','amber_headband','moon_pillow','cloud_cap','aurora_phones','star_trophy') NOT NULL DEFAULT 'moon_collar'` | 当前单选穿戴（`G0`/`PRD §09` 不依赖 `saveEnabled`） |
| `updated_at_ms` | `BIGINT UNSIGNED NOT NULL` | 更新 UTC 毫秒 |

### 2.8 `account_rewards`（唯一授奖权益表）

| 列名 | 类型与约束 | 说明 |
|---|---|---|
| `id` | `BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY` | 主键 |
| `account_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 归属账号 |
| `reward_code` | `VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 当前仅 `'star_trophy'` |
| `source_kind` | `ENUM('workout','sleep_session') NOT NULL` | 触发授奖的活动类型 |
| `source_record_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 对应 `workout_id` 或 `session_id` |
| `granted_at_ms` | `BIGINT UNSIGNED NOT NULL` | 授奖 UTC 毫秒 |
| 约束 | `UNIQUE KEY uq_rewards_account_code (account_id, reward_code)` | 并发首次达标仅授奖一次；删除活动记录不删除本行 |

### 2.9 `idempotency_records`（写操作幂等账本表）

| 列名 | 类型与约束 | 说明 |
|---|---|---|
| `id` | `BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY` | 主键 |
| `account_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 归属账号 |
| `operation_type` | `VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 操作域标识（如 `workout.create`, `journal.move`） |
| `request_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 客户端操作号（区分大小写） |
| `payload_sha256` | `CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 规范化请求体摘要，异载荷返回 `409 IDEMPOTENCY_CONFLICT` |
| `response_status` | `SMALLINT UNSIGNED NOT NULL` | 首次成功 HTTP 状态码 |
| `response_body_json` | `JSON NOT NULL` | 幂等重放响应体 |
| `created_at_ms` | `BIGINT UNSIGNED NOT NULL` | 记录时刻 |
| 约束 | `UNIQUE KEY uq_idem_key (account_id, operation_type, request_id)` | 跨重试精确重放 |

### 2.10 `account_deletion_requests`（账号注销申请表）

| 列名 | 类型与约束 | 说明 |
|---|---|---|
| `id` | `BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY` | 主键 |
| `deletion_request_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE` | 对外注销单号 |
| `account_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 申请注销账号 |
| `policy_version` | `VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 确认时协议版本 |
| `status` | `ENUM('pending','processing','completed') NOT NULL DEFAULT 'pending'` | 注销处理进度 |
| `requested_at_ms` | `BIGINT UNSIGNED NOT NULL` | 提交 UTC 毫秒 |
| `sla_deadline_at_ms` | `BIGINT UNSIGNED NOT NULL` | 依据 `MOCHI_DELETION_SLA_BUSINESS_DAYS`（默认 `15` 工作日，`Q02` 可配）计算 |
| `completed_at_ms` | `BIGINT UNSIGNED NULL` | 清理完成 UTC 毫秒 |
| `status_token_hash` | `CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL UNIQUE` | `D6`（`CCR-20261220-APP-09`）：受限注销状态查询令牌 SHA-256（仅在 `POST` `202` 返回明文一次） |
| `status_token_expires_at_ms` | `BIGINT UNSIGNED NULL` | 受限状态令牌过期 UTC 毫秒（完成后或过期失效） |
| 索引 | `KEY idx_del_account (account_id, requested_at_ms)`<br>`UNIQUE KEY uq_del_status_token_hash (status_token_hash)` | 本人查询注销状态与令牌定位 |

---

## 2B. 登录通道扩展表（4 张 · `GI + GC` · `CCR-20261220-APP-09`）

> 所有业务键、规范化用户名、邮箱规范值、外部身份标识与令牌哈希统一使用 `ascii_bin`（区分大小写）。未获微信开放平台/小程序及 Apple 真实资质前，对应运行开关默认关闭（`fail-closed`）。

### 2.11 `account_credentials`（账号名密码凭据表）

| 列名 | 类型与约束 | 说明 |
|---|---|---|
| `account_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY` | 所属账号（外键至 `accounts.account_id`） |
| `username_norm` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE` | 小写规范化登录名（ASCII 字母/数字/下划线/短横线） |
| `username_display` | `VARCHAR(64) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL` | 展示用原登录名 |
| `password_hash` | `VARCHAR(255) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | **Argon2id** 加盐慢哈希（`argon2-cffi`） |
| `email_norm` | `VARCHAR(254) CHARACTER SET ascii COLLATE ascii_bin NULL` | 可选规范化邮箱（小写 ASCII） |
| `email_verified_at_ms` | `BIGINT UNSIGNED NULL` | 邮箱归属验证完成 UTC 毫秒 |
| `active_verified_email` | `VARCHAR(254) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS (IF(email_verified_at_ms IS NOT NULL, email_norm, NULL)) STORED` | 仅已验证邮箱参与全局唯一性，严禁未验证邮箱抢占 |
| `failed_login_count` | `INT UNSIGNED NOT NULL DEFAULT 0` | 连续密码失败计数 |
| `locked_until_ms` | `BIGINT UNSIGNED NULL` | 临时锁定截止 UTC 毫秒 |
| `password_updated_at_ms` | `BIGINT UNSIGNED NOT NULL` | 最近设密/改密 UTC 毫秒 |
| `created_at_ms` | `BIGINT UNSIGNED NOT NULL` | 创建 UTC 毫秒 |
| `updated_at_ms` | `BIGINT UNSIGNED NOT NULL` | 更新 UTC 毫秒 |
| 约束 | `UNIQUE KEY uq_cred_username_norm (username_norm)`<br>`UNIQUE KEY uq_cred_verified_email (active_verified_email)` | 账号名唯一与已验证邮箱唯一 |

### 2.12 `external_identities`（第三方身份映射表）

| 列名 | 类型与约束 | 说明 |
|---|---|---|
| `id` | `BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY` | 主键 |
| `account_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 所属账号（外键至 `accounts.account_id`） |
| `provider` | `ENUM('wechat_miniapp','apple') NOT NULL` | 外部通道 |
| `provider_subject` | `VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 微信 `open_id` 或 Apple `sub`（区分大小写） |
| `union_id` | `VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NULL` | 仅记录，**`D4` 严禁按昵称或 `union_id` 自动合号** |
| `created_at_ms` | `BIGINT UNSIGNED NOT NULL` | 绑定 UTC 毫秒 |
| 约束与索引 | `UNIQUE KEY uq_ext_provider_subject (provider, provider_subject)`<br>`KEY idx_ext_account (account_id)` | 严防跨账号复用或误合并 |

### 2.13 `wechat_login_challenges`（微信一次性登录挑战表）

| 列名 | 类型与约束 | 说明 |
|---|---|---|
| `id` | `BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY` | 主键 |
| `challenge_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE` | 对外挑战单号 |
| `challenge_secret_hash` | `CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 发起端一次性密钥 SHA-256（仅创建时返回明文） |
| `device_binding_hash` | `CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 发起端设备指纹哈希，防跨端兑换 |
| `status` | `ENUM('pending','confirmed','cancelled','consumed','expired') NOT NULL DEFAULT 'pending'` | 挑战状态机 |
| `confirmed_open_id` | `VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NULL` | 经服务端核验后的微信 `open_id` |
| `confirmed_union_id` | `VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NULL` | 经服务端核验后的微信 `union_id` |
| `consumed_account_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL` | 兑换成功签发的账号标识 |
| `expires_at_ms` | `BIGINT UNSIGNED NOT NULL` | 过期 UTC 毫秒（默认 TTL `180s`） |
| `confirmed_at_ms` | `BIGINT UNSIGNED NULL` | 小程序确认 UTC 毫秒 |
| `consumed_at_ms` | `BIGINT UNSIGNED NULL` | 兑换完成 UTC 毫秒 |
| `created_at_ms` | `BIGINT UNSIGNED NOT NULL` | 创建 UTC 毫秒 |
| `updated_at_ms` | `BIGINT UNSIGNED NOT NULL` | 更新 UTC 毫秒 |
| 索引 | `KEY idx_wx_challenge_status_exp (status, expires_at_ms)` | 过期扫描与清理 |

### 2.14 `one_time_auth_tokens`（邮箱验证与密码找回一次性令牌表）

| 列名 | 类型与约束 | 说明 |
|---|---|---|
| `id` | `BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY` | 主键 |
| `account_id` | `VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 所属账号（外键至 `accounts.account_id`） |
| `purpose` | `ENUM('email_verify','password_reset') NOT NULL` | 令牌用途 |
| `target_email_norm` | `VARCHAR(254) CHARACTER SET ascii COLLATE ascii_bin NOT NULL` | 绑定的规范化邮箱 |
| `token_hash` | `CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE` | 一次性随机令牌 SHA-256（严禁存明文） |
| `expires_at_ms` | `BIGINT UNSIGNED NOT NULL` | 过期 UTC 毫秒 |
| `used_at_ms` | `BIGINT UNSIGNED NULL` | 已消费时刻（非空拒重放） |
| `revoked_at_ms` | `BIGINT UNSIGNED NULL` | 新令牌签发/注销时作废时刻 |
| `created_at_ms` | `BIGINT UNSIGNED NOT NULL` | 创建 UTC 毫秒 |
| 索引 | `KEY idx_ot_account_purpose (account_id, purpose, used_at_ms, revoked_at_ms)` | 按账号用途作废旧令牌 |

---

## 3. 兼容性与回滚约定

- **演进原则**：仅允许 Additive-only 变更（新增可空列或带默认值的列、新增表/索引）；严禁在无过渡期 CCR 的情况下直接删除或重命名已生效列。
- **迁移回滚**：每次 Alembic 迁移上线前须在隔离 MySQL 8.4 测试库演练 `alembic upgrade head` → `alembic downgrade -1` → `alembic upgrade head` 且无数据破坏。
- **未批能力隔离**：未获 `GH + GC` 批准前不建手环心率/消耗或健康平台导入表。`GI + GC` 仅放行契约与隔离测试（`MOCHI_AUTH_*` 与 `MOCHI_EMAIL_DELIVERY_ENABLED` 默认 `false`）。
