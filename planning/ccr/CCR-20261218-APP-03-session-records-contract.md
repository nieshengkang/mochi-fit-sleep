# CCR-20261218-APP-03 · 会话、授权与核心记录契约评审草案

- **提出方**：Backend Engineer（`APP-03` 任务产出）
- **关联任务 / Issue**：`APP-03`（来源 `PRD §10–11`、`Q02`、`Q03`、`Q04`、`G0`、`CCR-20261218-APP-01`）
- **当前 Contract**：`docs/03-database/`、`docs/04-api/` 目前仅含说明文件，尚无已批准生效的接口、Schema 或事件契约。
- **状态**：**已批准（`GC` 基础会话与记录域于 2026-12-18 批准生效；正式基线已落盘至 [01-SCHEMA-会话与核心记录-v1.0.md](../../docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md)、[01-SESSION-RECORDS-Contract-v1.0.md](../../docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md) 与 [openapi.yaml](../../docs/04-api/openapi.yaml)）**。登录通道扩展（`GI + GC`）与手环/健康平台扩展（`GH + GC`）仍未批且默认关闭。
- **发现的问题**（先用人话描述用户/系统会遇到什么问题）：
  原浏览器原型把用户状态全存在本机 `localStorage`，一旦换到双端 App + 服务端持久化，如果不在编码前把规则钉死，会出现 6 类典型事故：
  1. 断网重试或快速连点把同一条 10 分钟运动计成 2 次、甚至提前把奖杯发给非同一账号或重复授奖；
  2. 用户关掉「保存记录」后，之前排队里的离线草稿在后台恢复网络时又偷偷传上去，违背隐私撤回承诺；
  3. 晨记在跨午夜或弱网下修改/跨日移动，把目标日已经写好的那晚记录覆盖掉，或者删掉原日却没写成目标日；
  4. 游客刚做完一条 300 秒运动点「登录保存本次记录」（`A03`）时，把之前未登录体验的历史也误传上来，或扩大到助眠/手环；
  5. 删掉一条已确认记录后，设备里一条迟到的重传请求又把这条记录“复活”；
  6. 微信快捷登录、账号密码登录与 iOS Apple 登录各自成号或按昵称乱合并，造成换号串数据。
- **是否已有 SSOT / PRD 支撑**：`YES`（主体规则已有 [01-SSOT](../../docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md)、[01-PRD §10–11](../../docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md) 与 [10-双端App与手环边界人工裁决补充-v1.0.md](../../docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md) 支撑；`Q02` 注销时限、`Q04` 长跨度卧床提醒阈值、登录资质 `GI` 与手环扩展 `GH` 仍按对应待裁决项独立审批）。
- **是否涉及产品裁决**：`NO`（基础会话与记录规则按已批准 `G0` 与 `PRD §10–11` 落契约；文中单列的 `Q02` 法务时限、`Q04` 提醒阈值、登录扩展 `GI` 及手环/健康平台扩展 `GH` 仍保持待批与默认关闭，不越权自裁）。

---

## 1. 全局契约约定（Contract Baseline Rules）

1. **统一前缀与鉴权身份边界**：
   - 正式 REST 接口统一挂载 `/api/v1`；
   - 服务端**仅从有效登录会话令牌解析并校验 `accountId`**，所有读写接口严禁接收或信任请求体、Query 或路径中客户端传入的 `accountId` / `userId`；
   - 退出登录或注销生效后，旧会话令牌立即失效，客户端同步清空旧身份缓存与终止异步上传/音频。
2. **时间口径与区间定义（`Asia/Shanghai`）**：
   - 传输时间戳统一为 **UTC 毫秒整数**（非负 64 位整数）；业务自然日为北京时间 `YYYY-MM-DD`；
   - 所有日/周/夜间窗口均采用**左闭右开 `[start, end)`**；自然周从北京时间周一 `00:00:00` 起算；
   - 活动归属按 `startAt` 对应的北京时间自然日归档，跨午夜不拆分；周/日总时长先按实际有效秒数相加，再统一向下取整为分钟（`floor(sum_seconds / 60)`）。
3. **写操作幂等与字符集/排序规则要求**：
   - 所有写接口（授权变更、活动上报、晨记写入/移动、单条删除、装扮保存、退出/注销）均须携带客户端生成的唯一操作号 `requestId`（建议 UUIDv4/ULID，ASCII 长度 `16..64`）；
   - 幂等记录按 **`(account_id, operation_type, request_id)` 唯一约束**存储；MySQL 存储 `request_id`、业务主键及外部身份标识（如 `open_id`、`union_id`、`apple_sub`）须使用 **`ascii_bin` 或 `utf8mb4_bin`** 区分大小写排序规则，并在集成测试中验证大小写差异不被误合；
   - **同账号同 `requestId` 同载荷哈希** → 幂等重放原成功结果（不重复计入、不重复授奖）；
   - **同账号同 `requestId` 不同载荷哈希** → 返回 `409 IDEMPOTENCY_CONFLICT`，拒绝覆盖并附提示。
4. **统一错误响应信封**：

```json
{
  "error": {
    "code": "CONSENT_DISABLED",
    "message": "Record saving is disabled for this account.",
    "retryable": false,
    "details": {}
  }
}
```

| HTTP | 错误码 `code` | 触发场景 | `retryable` | 客户端处理 |
|---|---|---|---|---|
| 400 | `VALIDATION_ERROR` | 枚举非法、时长越界、`bedAt`/`wakeAt` 不成对、日期不在近 7 日等 | `false` | 定位字段提示，保留输入不入待同步 |
| 401 | `SESSION_INVALID` | 令牌缺失、过期、已退出或已注销 | `false` | 停旧写入并清旧态，按入口决定是否提示重登 |
| 403 | `CONSENT_DISABLED` | `saveEnabled = false` 或 `consentVersion` 过期/已撤回 | `false` | 丢弃未提交健康队列，还原服务端确认快照 |
| 403 | `ITEM_NOT_OWNED` | 尝试穿戴未解锁装扮（如未获 `star_trophy`） | `false` | 回退为试穿预览态并提示解锁条件 |
| 404 | `RECORD_NOT_FOUND` | 目标活动或晨记不存在、或属于其他账号（禁止暴露跨账号存在性） | `false` | 按不存在处理或同步刷新列表 |
| 409 | `IDEMPOTENCY_CONFLICT` | 同 `requestId` 但请求载荷哈希不一致 | `false` | 停止自动重试，刷新服务端状态核对 |
| 409 | `VERSION_CONFLICT` | 晨记 `expectedVersion` 过期，返回服务端最新记录 | `false` | 不覆盖，弹出最新记录与草稿供用户选择 |
| 409 | `TARGET_DAY_OCCUPIED` | 晨记跨日移动目标日已有未删除记录，返回目标日最新记录 | `false` | 取消移动，展示目标日记录由用户决定 |
| 409 | `RECORD_ALREADY_DELETED` | 迟到补传或重试遇到已删除记录 tombstones | `false` | 丢弃旧重试任务，禁止复活已删除数据 |
| 409 | `ACCOUNT_DELETING` | 账号处于注销处理中或已注销完成 | `false` | 阻止一切业务写入，仅允许查询注销状态 |
| 422 | `QUALIFICATION_NOT_MET` | 运动或助眠有效秒数 `< 300` 或时间戳倒挂/超计划 | `false` | 拒绝入库，展示仅当次会话结果 |
| 503 | `SERVICE_UNAVAILABLE` | 数据库不可用或瞬时锁冲突耗尽有限重试 | `true` | 保留原 `requestId` 与已落盘草稿待重试 |

---

## 2. 分域接口与数据契约草案（待 `GC` 审批）

### 2.1 身份、会话与注销域（基础会话骨架）

> **门禁声明**：以下定义基础会话查看、退出与注销状态查询骨架；**具体登录通道扩展**（微信一次性请求+小程序确认回跳兑换、账号密码慢哈希注册/找回、iOS 并列 Apple 登录）依赖 `GI` 平台资质与 `Q02` 法务告知，**另行随 `GI + GC` 审批后生效，未批前保持关闭（`fail-closed`）**。

| 方法与路径 | 说明与核心校验 | 关键请求/响应字段 |
|---|---|---|
| `GET /api/v1/me` | 读取当前有效会话对应的账号概况、授权快照、当前穿戴、奖杯权益与注销状态 | 响应：`accountId`（脱敏对外标识）、`accountStatus`（`active` / `deleting`）、`consent`（`saveEnabled`, `consentVersion`, `policyVersion`）、`wardrobe`（`equippedOutfit`, `unlockedOutfits`, `trophy`）、`serverTimeMs` |
| `POST /api/v1/auth/logout` | 幂等使当前会话令牌立即失效；不删除已确认账号历史 | 请求：`requestId`；响应：`loggedOut: true` |
| `POST /api/v1/account/deletion-requests` | 发起账号注销申请，要求明确确认动作与告知版本；事务内把账号置为 `deleting`、使所有有效会话失效并进入注销异步清理 | 请求：`requestId`, `confirmText`, `policyVersion`；响应：`deletionRequestId`, `status`（`pending`/`processing`/`completed`）, `slaDeadlineAtMs`（`Q02` 已批定为契约层可配置 `MOCHI_DELETION_SLA_BUSINESS_DAYS`，默认 `15` 个工作日，正式上线前以法务定稿《隐私政策》为准） |
| `GET /api/v1/account/deletion-requests/{deletionRequestId}` | 查询注销进度；支持以原注销凭据或受限状态令牌查询（仅允许查询本人申请） | 响应：`deletionRequestId`, `status`, `requestedAtMs`, `completedAtMs` |

- **登录扩展待并审条款（`GI + GC` 单独签批）**：
  - 微信小程序快捷登录：App 申请一次性 `loginChallengeId`（绑定发起端设备指纹哈希与短 TTL，仅可兑换一次）；用户在小程序确认后回跳原设备，服务端校验并签发新会话；取消/过期/换号均不自动登录或合并。
  - 账号密码注册/登录：密码服务端加盐慢哈希（如 Argon2id / bcrypt）；可选绑定已验证邮箱用于找回；严禁按昵称自动归并第三方身份。
  - iOS Apple 登录：核验 Apple Identity Token `sub` 绑定独立身份映射表，冲突时引导归属验证而非直接合并。

---

### 2.2 个人记录保存授权与撤回域

| 方法与路径 | 说明与核心校验 |
|---|---|
| `PUT /api/v1/me/consent` | 请求：`requestId`, `saveEnabled`（bool）, `policyVersion`, `expectedConsentVersion`（可选，防多端并发误覆盖）。 |

- **核心约束**：
  1. 新账号创建时初始 `saveEnabled = false`、`consentVersion = 1`；
  2. **同序锁规则**：授权切换与所有写入事务均先 `SELECT ... FOR UPDATE` 锁定 `account_consents` 行；每次状态变更递增 `consentVersion`；
  3. **开启不被锁死**：即使因历史状态异常需要重新开启，校验会话、账号未注销及协议版本有效即可开启；
  4. **撤回即停**：用户关闭 `saveEnabled = false` 后，服务端递增 `consentVersion`，旧队列携带的旧 `consentVersion` 或关闭后的保存请求全部返回 `403 CONSENT_DISABLED`；客户端确认关闭后立即停止新采集、清空未提交队列、恢复服务端已确认快照；若撤回请求超时未确认，客户端仅重试该撤回 `requestId`，禁止恢复数据上传队列。

---

### 2.3 运动与助眠活动域（含 `A03` 例外与唯一授奖）

| 方法与路径 | 说明与核心校验 |
|---|---|
| `POST /api/v1/workouts` | 提交/补传有效运动记录。必填：`requestId`, `workoutId`（客户端活动开始时生成，跨重试复用）, `type`（`walk` \| `stretch` \| `run` \| `rope` \| `strength` \| `kettlebell`）, `startAtMs`, `endedAtMs`, `totalSec`, `seconds`, `endReason`, `consentVersion`, `sourceEntry`（`normal` \| `a03_result_exception`）。 |
| `POST /api/v1/sessions` | 提交/补传有效助眠播放记录。必填：`requestId`, `sessionId`, `trackId`（首期仅允许单一默认预混曲目标识）, `startAtMs`, `endedAtMs`, `totalSec`（`900` \| `1800` \| `3600`）, `seconds`, `interrupted`（bool）, `endReason`, `consentVersion`。 |
| `GET /api/v1/home/summary?day=YYYY-MM-DD` | 读取首页 `02` 与 `04` 所需的服务端已确认汇总（夜间拉伸+助眠回顾事实、今日晨记状态、最近统计）。 |
| `GET /api/v1/workouts/weekly?weekStart=YYYY-MM-DD` | 按北京时间周一零点起算的自然周返回每天总秒数（由前端或接口按日/周先加秒再向下取整为分钟）与明细列表。 |
| `GET /api/v1/records/history?category=workouts\|sessions\|journals&cursor=...` | 游标分页读取分类历史记录（已确认、未删除），返回 `items` 与 `nextCursor` / `hasMore`。 |
| `DELETE /api/v1/workouts/{workoutId}` / `DELETE /api/v1/sessions/{sessionId}` | 逻辑删除（写 `deleted_at_ms` 墓碑），带 `requestId` 幂等；重复删除返回最终已删除状态，不重复扣减，不收回已授予的 `star_trophy`。 |

- **硬校验与事务语义**：
  1. **时长与起止校验**：必须满足 `300 <= seconds <= totalSec`，`endedAtMs >= startAtMs`，且 `(endedAtMs - startAtMs) / 1000 >= seconds`（允许合理时钟抖动上限在契约细则定界，超时/倒挂拒绝）；`workouts.totalSec` 严格匹配对应 6 类运动计划秒数；
  2. **夜间回顾过滤口径**：`GET /api/v1/home/summary` 计算昨晚 `[D-1 18:00, D 04:00)` 回顾事实时，**仅查询 `deleted_at_ms IS NULL` 且已入库的 `workouts(type='stretch')` 与 `sessions`**；严格排除其他 5 项运动、`<300s`、未确认与已删除记录；
  3. **`PRD A03` 主动保存例外校验**：仅当 `sourceEntry = "a03_result_exception"` 且接口为 `POST /api/v1/workouts` 时允许在登录并开启保存后提交**仍在结果页展示的那一笔**活动；**助眠 `POST /api/v1/sessions` 不开放 `a03_result_exception`**，也不允许批量追溯更早的游客活动；
  4. **首次达标唯一授奖（`star_trophy`）**：在 `POST /api/v1/workouts` 或 `POST /api/v1/sessions` 成功插入活动后的**同一数据库事务内**，使用 `INSERT IGNORE` / 唯一约束 `(account_id, reward_code='star_trophy')` 尝试写入 `account_rewards` 表（记录 `source_kind`、`source_record_id`、`granted_at_ms`）；仅真正新插入的那笔返回 `newlyGrantedTrophy: true`（运动与助眠并发同时满 300 秒确认时，数据库主键/唯一约束保证严格只授奖一次，且先落活动后授奖，失败整笔回滚）；
  5. **删除优先与墓碑防复活**：一旦 `(account_id, workout_id)` 或 `(account_id, session_id)` 存在 `deleted_at_ms IS NOT NULL`，任何后续到达或重试的 `POST` 均直接返回 `409 RECORD_ALREADY_DELETED`，绝不复活记录。

---

### 2.4 晨记与七日趋势域

| 方法与路径 | 说明与核心校验 |
|---|---|
| `PUT /api/v1/journals/{wakeDay}` | 按北京时间起床日 `YYYY-MM-DD` 创建或更新晨记。请求：`requestId`, `mood`（`good` \| `fine` \| `poor`）, `bedAtMs`（可选）, `wakeAtMs`（可选）, `clearTimes`（bool，显式清空时间对时传 `true`）, `expectedVersion`（新增传 `0`，更新传当前已知版本号）, `consentVersion`。 |
| `POST /api/v1/journals/{journalId}/move` | 单事务原子跨日移动晨记。请求：`requestId`, `fromWakeDay`, `toWakeDay`, `expectedVersion`, `mood`（可选覆盖）, `bedAtMs`/`wakeAtMs`/`clearTimes`, `consentVersion`。 |
| `DELETE /api/v1/journals/{journalId}` | 幂等删除晨记（须带 `requestId` 与 `expectedVersion`），保留删除墓碑/版本号约束防迟到更新覆盖。 |

- **硬校验与事务语义**：
  1. **七日窗口**：`wakeDay` 与 `toWakeDay` 必须处于服务端当前北京时间自然日 `[today - 6 days, today]` 闭区间内；
  2. **时间对完整性**：`bedAtMs` 与 `wakeAtMs` 必须同为 `null` 或同时存在；若同时存在，`wakeAtMs > bedAtMs` 且 `wakeAtMs` 转北京时间的自然日必须等于 `wakeDay`；卧床时长分钟数由查询时动态计算，无时间时返回 `null`（绝不返回 `0` 参与均值）；
  3. **唯一性与乐观锁**：`journals` 表按 `(account_id, active_wake_day)` 设唯一约束（使用生成列或删除标记拆分，确保删除后允许该日重建而不冲突）；更新检查 `version = expectedVersion`，过期返回 `409 VERSION_CONFLICT` + 最新服务端快照；
  4. **原子跨日移动**：同一事务内按 `(min(fromWakeDay, toWakeDay), max(fromWakeDay, toWakeDay))` 固定顺序锁定两日记录，检查源日 `journalId` 与 `expectedVersion` 匹配且目标日无有效记录后一次完成迁移，目标日已占则返回 `409 TARGET_DAY_OCCUPIED` + 目标日快照，绝不允许“删了原日但目标日失败”；
  5. **`Q04` 已批口径**：服务端**不设卧床时长硬上限**（不阻断保存）；客户端草稿须锁定开始编辑时的 `wakeDay`（不随跨过午夜 00:00 自动跳日），并在 `APP-14` 增加**超过 16 小时的非阻断温柔提醒**（提示确认日期，仍允许一键保存）。

---

### 2.5 煤球装扮域

| 方法与路径 | 说明与核心校验 |
|---|---|
| `PUT /api/v1/me/wardrobe/equipped` | 保存当前单件穿戴。请求：`requestId`, `outfitId`（`moon_collar` \| `amber_headband` \| `moon_pillow` \| `cloud_cap` \| `aurora_phones` \| `star_trophy`）。 |

- **核心约束（依据 `G0` 与 `PRD §09`）**：
  - 仅校验**有效登录会话**、账号未处于注销态、以及 `outfitId` 归属权（前 5 件默认拥有；`star_trophy` 须查 `account_rewards` 已有记录）；
  - **独立于 `saveEnabled`**：即使 `saveEnabled = false` 也可保存当前穿戴，不弹无关健康保存授权。

---

### 2.6 手环与健康平台扩展契约（独立门禁 · 当前默认关闭）

- **明确拆分审批**：手环心率统计（平均/峰值、缺测区间标识）、实测分级活动消耗（kcal）、以及 Apple HealthKit / Android Health Connect 读写契约，**不包含在本次基础会话与记录契约的自动生效范围内**；
- 须待 `APP-05` / `APP-06` / `APP-15` 真机取证与合规确认「心率/消耗仅存汇总还是存曲线、保留期限及删除策略」后，另提专项 CCR 经 `GH + GC` 审批落地，未批前所有健康指标上传与平台导入开关均保持 `fail-closed`。

---

## 3. 8 大并发与异常时序表（`PRD §10.4` & `Q03`）

| 编号 | 场景 | 前置状态 | 并发操作次序 | DB 锁 / 唯一约束策略 | 期望结果 |
|---|---|---|---|---|---|
| T1 | 跨账号越权读写 | 账号 A 有记录 `W1` | 账号 B 携带有效令牌请求读取/删除/修改 `W1` | 查询与更新条件强制 `WHERE account_id = :session_account_id` | 返回 `404 RECORD_NOT_FOUND`，`W1` 零变更 |
| T2 | 同 `requestId` 重复与异载荷 | 已登录且 `saveEnabled=true` | 1) 网络超时重发相同 `POST /workouts(R1, W1)`；2) 复用 `R1` 改 `seconds` 重发 | `(account_id, op, request_id)` 唯一键 + `payload_sha256` 比对 | 1) 返回原 `W1` 确认结果，不加倍、不重授奖；2) 返回 `409 IDEMPOTENCY_CONFLICT` |
| T3 | 撤回保存与上传竞态 | `saveEnabled=true, consentVersion=3` | 客户端队列发 `POST /workouts(cv=3)` 同时用户触发 `PUT /consent(false)` | 两事务均先锁 `account_consents` 行；若撤回先提交则 `saveEnabled=false, cv=4` | 后获锁的写入查见 `saveEnabled=false` 或 `cv!=4`，返回 `403 CONSENT_DISABLED`；客户端清未提交队列 |
| T4 | `A03` 单条例外 vs 历史追溯 | 游客有 1 条未存旧运动 + 当前结果页 `W_now(600s)` | 登录后开保存，发 `W_now(a03_result_exception)`，再发旧运动 | `a03_result_exception` 仅限单条当前结果且不开放助眠/批量补传 | `W_now` 保存成功；旧游客记录仍不追溯 |
| T5 | 晨记并发改与原子移日冲突 | `D1` 有记录(v1)，`D2` 已被另一端写入(v1) | 端 A 用 `v1` 调 `move(D1 -> D2)`；同时端 B 改 `D1` 为 `v2` | 按序锁 `D1` 与 `D2` 并校验 `expectedVersion` 与目标日占用 | 端 A 返回 `409 TARGET_DAY_OCCUPIED`（或 `VERSION_CONFLICT`）并附最新快照；`D1` 与 `D2` 均无损坏 |
| T6 | 删除优先 vs 迟到补传 | 账号有已确认 `W1` | 端 A 离线队列存有 `W1` 重试；端 B 联网执行 `DELETE /workouts/W1`；端 A 恢复联网重发 `POST` | `DELETE` 写 `deleted_at_ms` 墓碑；`POST` 检查主键是否已标记删除 | `DELETE` 成功并扣减周统计；端 A 迟到 `POST` 返回 `409 RECORD_ALREADY_DELETED`，`W1` 绝不复活 |
| T7 | 运动与助眠并行首次授奖 | 新号 `saveEnabled=true`，0 奖杯 | `POST /workouts(600s)` 与 `POST /sessions(900s)` 并发到达 | 插入各自活动后在同事务 `INSERT` `account_rewards(account_id, 'star_trophy')` 唯一键 | 两条记录均保存成功；先抢到唯一键的返回 `newlyGrantedTrophy=true`，另一条为 `false`，库内仅 1 枚奖杯 |
| T8 | 注销后旧重试与切号隔离 | 账号 A 发起注销成功 | 账号 A 旧客户端重发未完成写入；或设备切为账号 B | 校验 `accountStatus != 'deleting'` 与新会话 `accountId` | 旧账号 A 请求返回 `401/409 ACCOUNT_DELETING`；账号 B 仅见 B 数据，零串号 |

---

## 4. 影响范围、版本兼容与回滚方案

- **影响范围（待 `GC` 审批后生效）**：
  - **DB Schema（`docs/03-database/`）**：新增 `accounts`、`account_consents`、`workouts`、`sleep_sessions`、`journals`、`account_wardrobes`、`account_rewards`、`idempotency_records`、`account_deletion_requests` 等核心表及 `alembic` 迁移；
  - **API 契约（`docs/04-api/`）**：落盘 OpenAPI 3.1 规范与错误码字典，生成合同冒烟测试接入 `APP-04`；
  - **客户端（`frontend/`）**：分离“已确认服务端快照”与“本机草稿/可撤回待同步队列”，按 `requestId` 与 `consentVersion` 重试；
  - **测试（`e2e/` & `backend/tests/`）**：在真实 MySQL 8.4 / InnoDB 上用两个独立并发连接跑通 `T1~T8` 全部并发用例。
- **兼容性与回滚**：
  - 所有接口采用 `/api/v1` 前缀与 Additive-only 字段扩展；未获批的登录/手环字段不进首版响应；
  - 若 `APP-09`/`APP-11`/`APP-13` 实施中发现契约冲突，仅更新未生效的草稿或追加修订 CCR，数据库迁移均须自带可逆 `downgrade()` 与演练记录，并配合模块开关保持 `fail-closed`。

---

## 5. `PRD §10–11`、`Q02`–`Q04` 核对矩阵

| 来源条文 | 核心要求 | 本契约对应章节与落地检查点 |
|---|---|---|
| `PRD 10.1` | 北京时间左闭右开、跨日不拆分、夜间 `[D-1 18:00, D 04:00)` 仅取确认 `stretch` + 助眠 | §1.2、§2.3 `GET /api/v1/home/summary` |
| `PRD 10.2–10.3` | 6 种记录态隔离、待同步不入回顾不授奖、修改后跨页同步规则 | §2.3、§2.4、§2.5 |
| `PRD 10.4` | 写入前核授权、复用活动号、同号异载冲突、晨记原子移日、删除优先、撤回清空队列 | §1.3、§2.2–2.4、§3 (`T2`, `T3`, `T5`, `T6`) |
| `PRD 11.1–11.3` | UTC 毫秒/`YYYY-MM-DD`、`accountId` 仅取会话、6 运动/3 档助眠/6 装扮枚举、统一失败分支 | §1.1–1.4、§2.1–2.5 |
| `PRD A03` & `§09` (`G0`) | 当前结果页单条有效运动例外；装扮保存独立于 `saveEnabled` | §2.3、§2.5、§3 (`T4`) |
| `Q02`（法务与注销） | 协议/隐私版本记录、注销处理时限与状态查询（2026-12-18 已批可配置 `DELETION_SLA_BUSINESS_DAYS`，默认 `15` 个工作日；法务条款待定稿） | §2.1 `deletion-requests`、`policyVersion` |
| `Q03`（弱网与多端并发） | 会话隔离、可撤回队列、穿戴后端核验、删除优先与注销态拦截（基础契约已批，待并发联调实测） | §1.3、§2.1–2.5、§3 (`T1~T8`) |
| `Q04`（晨记快照与跨午夜） | 分离确认快照与草稿、锁定编辑起床日、`clearTimes`、服务端无硬上限（2026-12-18 已批 `APP-14` 增加 `>16h` 非阻断温柔提醒） | §2.4 |
