# APP-11 · 活动保存与衣橱权益验证证据

- **任务编号**：`APP-11`（`feat/APP-11-activity-wardrobe-service`）
- **基线提交**：`origin/develop @ fb95965`（PR `#8`）
- **工作树**：`F:\chongwu\wt-app-11`
- **范围**：仅修改 `backend/` 与本证据目录；未改动 `frontend/`、`docs/`、`planning/ISSUE_CATALOG.csv`、`WORK_STATE.md`、`OPEN_DECISIONS.md`、`docs/diagram/` 或任何保护基线；真实微信/Apple/SMTP 与 `GH` 手环能力继续保持 `fail-closed`（默认 `false`）。

## 1. 已获人工确认的 5 项契约细则（2026-12-20）

1. **`sleep_sessions.track_id` 白名单**：`MOCHI_ALLOWED_SLEEP_TRACK_IDS` 默认 `("rain_purr_v1",)`（对齐 `APP-08` `kDefaultSleepTrackId`），非法曲目返 `400 VALIDATION_ERROR`。
2. **运动 `type ↔ totalSec`、资格错误码与未来时钟偏差**：严格按 `PRD §03.1` 绑定（`walk/stretch/kettlebell=600`、`rope=900`、`run/strength=1200`，不匹配返 `400 VALIDATION_ERROR`）；`seconds < 300` / `> totalSec` / `endedAtMs < startAtMs` / `endedAtMs - startAtMs < seconds * 1000` / `endedAtMs > now + 300_000ms` 均由服务层返 `422 QUALIFICATION_NOT_MET`（不限制历史时间以支持离线补传与边界测试）。
3. **`a03_result_exception` 零 DDL 边界**：`POST /api/v1/sessions` 由 Pydantic `extra="forbid"` 自动拒绝 `sourceEntry`；`POST /api/v1/workouts` 限当前登录会话内（`confirmed_at_ms >= session.created_at_ms`，不排除已删除行）最多 `1` 个不同 `workout_id` 使用 `a03_result_exception`（超限返 `403 CONSENT_DISABLED`，`details.reason="a03_limit_exceeded"`）；不对 `normal` 限制历史时间戳。
4. **删除墓碑与幂等重放优先级**：墓碑优先（`T6 > T2`）——已逻辑删除记录即使迟到 `POST` 复用原 `requestId` 也返 `409 RECORD_ALREADY_DELETED`；未删除时同 `requestId` 同载荷返原 `200`、异载荷返 `409 IDEMPOTENCY_CONFLICT`；新 `requestId` 命中未删同记录时，核心字段一致幂等返 `200 (newlyGrantedTrophy: false)`、不一致返 `409 IDEMPOTENCY_CONFLICT`。
5. **`weekly` 与 `records/history` 字段及排序**：严格对齐 `docs/04-api/openapi.yaml`，不在 `weekly` 私加未声明的 `totalMinutes` 字段（接口返回 `weekStart`/`totalSeconds`/`checkedDays`/`days`，由客户端/测试按 `floor(sum_seconds / 60)` 派生）；`records/history` 按 `(start_at_ms DESC, id DESC)` 游标分页（`base64url({"s","i"})`，非法游标返 `400 VALIDATION_ERROR`），`APP-13` 前 `category=journals` 返回空页 `{"category": "journals", "items": [], "nextCursor": null, "hasMore": false}`，`home/summary` 的 `todayJournal` 返回 `null`。

## 2. 主要交付

- **Alembic 线性迁移**：`backend/alembic/versions/0002_workouts_sleep_sessions.py`（`down_revision = "0001_auth_consent_core"`）
  - 新增 `workouts`、`sleep_sessions`（关键业务键显式 `ascii_bin`，含 InnoDB `CHECK` 约束、`deleted_at_ms` 墓碑与日/夜间索引，外键 `fk_workouts_account` / `fk_sleep_sessions_account` 命名唯一）。
  - `downgrade()` 直接 `op.drop_table(...)`（避免 MySQL 8.4 errno `1553`）。
- **模型与配置/时间工具**：`backend/app/models.py`、`backend/app/config.py`（`allowed_sleep_track_ids`、`max_future_clock_skew_ms`、`db_deadlock_max_retries`）、`backend/app/time_utils.py`（整数毫秒口径的 `Asia/Shanghai` 日/夜间窗口计算与 `floor_minutes`）、`backend/app/schemas.py`（严格 `extra="forbid"` + `strict=True` 类型防强转）。
- **共享鉴权与锁序**：`backend/app/auth_service.py` 暴露 `resolve_active_account_id`、`lock_session_consent_account`、`check_idempotency`、`save_idempotency`、`build_wardrobe_summary`（避免跨模块访问私有方法）。
- **服务与 8 条同步 `def` 路由**：`backend/app/activity_service.py`、`backend/app/routes_activity.py`、`backend/app/main.py`
  1. `POST /api/v1/workouts`
  2. `DELETE /api/v1/workouts/{workout_id}`
  3. `POST /api/v1/sessions`
  4. `DELETE /api/v1/sessions/{session_id}`
  5. `GET /api/v1/home/summary`
  6. `GET /api/v1/workouts/weekly`
  7. `GET /api/v1/records/history`
  8. `PUT /api/v1/me/wardrobe/equipped`
- **固定锁序与重试**：`account_consents → accounts → account_sessions → 业务行/幂等键 → account_rewards`；`account_rewards` 使用 `INSERT IGNORE` 保证唯一授奖且删除不收回；对 MySQL errno `1213` / `1205` 提供有限次安全回滚重试（默认 3 次），耗尽返 `503 SERVICE_UNAVAILABLE`（`retryable: true`）。
- **既有测试最小同步**：
  - `backend/tests/test_app_scaffold.py`：纳入新增 8 条同步路由断言，并将空库表检查改为 `tables <= {"alembic_version"}`（与 `test_auth_consent_app09.py` 一致，消除测试文件字母序影响）。
  - `backend/tests/test_auth_consent_app09.py`：原 12 表迁移回环测试定向至 `0001_auth_consent_core`，完整 `0001 -> 0002 -> 0001 -> 0002 -> base` 由 `APP-11` 测试覆盖。

## 3. 自动化验证结果

| 命令 | 结果 |
|---|---|
| `Set-Location "F:\chongwu\wt-app-11\backend"; uv sync --frozen; uv run pytest -v`（临时隔离 `MySQL 8.4.9`） | **EXIT 0 · `28 passed, 1 warning in 75.10s (0:01:15)`**（含 `test_activity_wardrobe_app11.py` 13 项、`test_app_scaffold.py` 7 项、`test_auth_consent_app09.py` 8 项；1 warning 为 Starlette `httpx`/`httpx2` 弃用提示） |
| `python -B -X utf8 e2e/gates/check_architecture_and_isolation.py` | **EXIT 0 · `GATE OK: 5/5 checks passed for F:\chongwu\wt-app-11`** |
| `python -B -X utf8 -m unittest discover -s e2e/gates -v` | **EXIT 0 · `Ran 6 tests in 1.808s · OK`** |
| `python -B -X utf8 planning/progress/2026-12-18/p1-app/verify.py` | **EXIT 0 · `Ran 5 tests in 0.009s · OK · 16 tasks, DAG OK, 49/49 PRD IDs mapped`** |

### `APP-11` 关键场景覆盖（`backend/tests/test_activity_wardrobe_app11.py`）

- 迁移与 DB 约束：`0001 -> 0002 -> 0001(-1) -> 0002 -> base`（无 errno `1553`）、`ascii_bin` 排序规则、InnoDB `CHECK` 约束；
- `T1` 跨账号隔离（`404 RECORD_NOT_FOUND`）与 `ascii_bin` 大小写区分；
- `T2` 同 `requestId` 重放 vs 异载荷冲突（`409 IDEMPOTENCY_CONFLICT`）、新 `requestId` 同/异核心字段行为；
- `T3` 双独立并发连接撤回授权与上传竞态（`account_consents` 行锁串行化，撤回后旧版本 `403 CONSENT_DISABLED`）；
- `T4` `A03` 当前会话单条例外、助眠禁止 `sourceEntry`、删除首条 A03 不重开配额；
- `T6` 墓碑优先于迟到补传（原/新 `requestId` 均 `409 RECORD_ALREADY_DELETED`）、`saveEnabled=false` 可删除自身记录、删除不收回 `star_trophy`；
- `T7` 双独立并发连接同时确认首条运动与助眠，严格仅授予 `1` 枚 `star_trophy`；
- `T8` 注销请求后旧令牌在活动/汇总/衣橱接口均返 `401 SESSION_INVALID`；
- 边界与分页：`299/300` 秒、时钟未来偏差、类型-时长绑定、`trackId` 白名单、周日 `23:59:59.999` vs 周一 `00:00:00.000` 跨周、夜间 `[D-1 18:00, D 04:00)` `stretch` 过滤与非拉伸排除、`sum(seconds)` 后 `floor` 取整、游标分页及 `journals` 空页、`todayJournal: null`；
- 衣橱独立性：`saveEnabled=false` 下可保存 5 件基础装扮、未解锁 `star_trophy` 返 `403 ITEM_NOT_OWNED`、解锁后即使删除原记录且 `saveEnabled=false` 仍可穿戴；
- 瞬时锁重试：注入 `errno 1213` 瞬时重试成功、`errno 1205` 耗尽返 `503 SERVICE_UNAVAILABLE (retryable=true)`、非重试错误 `1054` 立即上抛。

## 4. 回滚与未验证边界

- **回滚方案**：若合入前需回退，直接弃用本分支或 `git revert`；涉及库表回退可执行 `alembic downgrade -1`（回至 `0001_auth_consent_core`，演练确认无 errno `1553`）。
- **未覆盖/待后续任务**：
  - 晨记表 `journals` 与跨日原子移动属 `APP-13`；当前 `todayJournal` 固定 `null`、`records/history?category=journals` 固定返回空页；
  - 真实双端联调与弱网离线队列属 `APP-12` / `APP-16`；
  - 本次尚未执行云端 CI（GitHub Actions `MySQL 8.4`）与合入后的台账/画布归档 PR（按方案 A 待审后统一推进）；
  - `errno 1213` / `1205` 重试为注入式 `OperationalError` 验证，未在测试库构造人为环形死锁脚本（固定锁序已从设计上消除同账号写入死锁）。
