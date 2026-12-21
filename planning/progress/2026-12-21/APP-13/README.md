# APP-13 · 晨记和回顾服务验证证据

- **任务编号**：`APP-13`（`feat/APP-13-journal-review-service`）
- **基线提交**：`origin/develop @ 2e11501`（PR `#10` 已合入，`develop` `push` CI Run `#50704015178` `success`）
- **工作树**：`F:\chongwu\wt-app-13`
- **范围**：仅修改 `backend/` 与本证据目录；未改动 `frontend/`、`docs/`、`planning/ISSUE_CATALOG.csv`、`WORK_STATE.md`、`planning/BLOCKED_QUEUE.md`、`planning/OPEN_DECISIONS.md`、`docs/diagram/` 或任何保护基线；真实微信/Apple/SMTP 与 `GH` 手环能力保持 `fail-closed`（默认 `false`）。

## 1. 已确认的 5 项契约细则（2026-12-21）

1. **时间字段更新语义（`PUT` 与 `move`）**：仅 `clearTimes=true` 才清空 `bedAtMs`/`wakeAtMs`（若同时传非空时间则返 `400 VALIDATION_ERROR`）；`clearTimes=false` 且两者均省略或均 `null` 时保留已有时间（匹配 `PRD §08.1`「改选感受保留已存时间」）；只传一端返 `400 VALIDATION_ERROR`。
2. **起床时间未来偏差与 7 天窗口**：`wakeAtMs` 沿用 `5 分钟`（`300_000ms`）未来容差（超限返 `400 VALIDATION_ERROR`），服务端不设卧床时长硬上限（按 `Q04`）；`PUT` 的 `wakeDay` 与 `move` 的 `fromWakeDay`/`toWakeDay` 须落在北京时间近 7 个自然日 `[today - 6d, today]` 内（超窗返 `400 VALIDATION_ERROR`）；`DELETE` 与 `records/history?category=journals` 不限 7 天（匹配 `PRD §10.1`）。
3. **跨日移动（`POST /api/v1/journals/{journalId}/move`）约束与错误顺序**：`fromWakeDay == toWakeDay` 返 `400`；不存在/跨账号返 `404 RECORD_NOT_FOUND`；已删除返 `409 RECORD_ALREADY_DELETED`；`wake_day != fromWakeDay` 或 `version != expectedVersion` 返 `409 VERSION_CONFLICT`（附 `details.current`）；目标日被占返 `409 TARGET_DAY_OCCUPIED`（附 `details.target`）；移动后若保留时间但 `beijing_day_from_ms(wakeAtMs) != toWakeDay` 则返 `400 VALIDATION_ERROR`。
4. **删除幂等与同日重建**：`DELETE /api/v1/journals/{journalId}` 不依赖 `saveEnabled`；活跃记录传过期 `expectedVersion` 返 `409 VERSION_CONFLICT`（附 `details.current`）；已删除记录以新 `requestId` 重复删除幂等返 `200`（保留原 `deletedAtMs`）；删除后同日以 `expectedVersion=0` 调 `PUT` 允许重建新 `journalId`（`version=1`），活跃记录存在时传 `expectedVersion=0` 返 `409 VERSION_CONFLICT`（附 `details.current`）。
5. **历史分页与排序（`GET /api/v1/records/history?category=journals`）**：按 `(wake_day DESC, id DESC)` 排序，使用独立游标 `base64url({"d":"YYYY-MM-DD","i":int})`（与活动/助眠游标严格区分，错格式返 `400 VALIDATION_ERROR`），每项返回 `journalId`、`recordId`、`wakeDay`、`mood`、`bedAtMs`、`wakeAtMs`、`bedDurationMin`（无时间为 `null`，有时间为 `floor((wakeAtMs - bedAtMs) / 60000)`）、`version`、`updatedAtMs`；不输出评分/建议/埋点字段。

## 2. 主要交付

- **Alembic 线性迁移**：`backend/alembic/versions/0003_journals.py`（`down_revision = "0002_workouts_sleep_sessions"`）
  - 新增 `journals` 表（关键键显式 `ascii_bin`、`active_wake_day` 持久化生成列参与活跃单日唯一 `uq_journals_active_day`、`uq_journals_account_jid`、`ck_journals_bed_wake_pair` CHECK 约束、`fk_journals_account` 外键、`idx_journals_history` 索引）。
  - `downgrade()` 直接 `op.drop_table("journals")`（避免 MySQL 8.4 errno `1553`）。
- **模型、时间工具与严格校验**：`backend/app/models.py`（`Journal`）、`backend/app/time_utils.py`（`is_within_recent_7_days`、`bed_duration_minutes`、`average_bed_duration_minutes`）、`backend/app/schemas.py`（`JournalMood`、`JournalUpsertRequest`、`JournalMoveRequest`、`JournalDeleteRequest`，全部 `extra="forbid"` + `strict=True`）。
- **服务与路由**：`backend/app/journal_service.py`、`backend/app/routes_journals.py`（3 条同步 `def` 路由）、`backend/app/activity_service.py`（接线 `home/summary.todayJournal` 与 `records/history?category=journals` 独立游标分页）、`backend/app/main.py`（注入 `journal_service`、可选 `now_fn`、挂载 `journals_router`）。
- **固定锁序与重试**：`PUT` 按 `account_consents → accounts → account_sessions → active journal`；`move` 按 `Schema §1.4` 在此之后按 `min(from, to) → max(from, to) → journal_id` 顺序锁定；`errno 1213/1205` 有限次安全回滚重试（耗尽返 `503 SERVICE_UNAVAILABLE`, `retryable: true`）；晨记绝不授予 `star_trophy`。
- **既有测试最小同步**：
  - `backend/tests/test_app_scaffold.py`：纳入新增 3 条同步 `/journals` 路由断言；
  - `backend/tests/test_activity_wardrobe_app11.py`：`0002` 迁移回环断言改为定向 `0002_workouts_sleep_sessions`（避免 `head` 推进至 `0003` 后表数断言漂移）。

## 3. 自动化验证结果

| 命令 | 结果 |
|---|---|
| `Set-Location "F:\chongwu\wt-app-13\backend"; uv sync --frozen; uv run pytest -v`（临时隔离 `MySQL 8.4.9`） | **EXIT 0 · `38 passed, 1 warning in 121.11s (0:02:01)`**（`app11` 13、`scaffold` 7、`app09` 8、`app13` 10；1 warning 为 Starlette `httpx`/`httpx2` 弃用提示） |
| `python -B -X utf8 e2e/gates/check_architecture_and_isolation.py` | **EXIT 0 · `GATE OK: 5/5 checks passed for F:\chongwu\wt-app-13`** |
| `python -B -X utf8 -m unittest discover -s e2e/gates -v` | **EXIT 0 · `Ran 6 tests in 1.435s · OK`** |
| `python -B -X utf8 planning/progress/2026-12-18/p1-app/verify.py` | **EXIT 0 · `Ran 5 tests in 0.010s · OK · 16 tasks, DAG OK, 49/49 PRD IDs mapped`** |

### `APP-13` 关键场景覆盖（`backend/tests/test_journals_review_app13.py`，10 项）

- 迁移与 DB 约束：`0001 → 0002 → 0003(head, 15 表) → 0002(-1, 14 表，无 errno 1553) → 0003(head) → base`、`ascii_bin`、`ck_journals_bed_wake_pair`、`active_wake_day` 生成列唯一性与删后重建；
- 纯日期与均值边界：近 7 天窗口边界、`D10` 卧床时长均值（`7:10` + `8:01` + 缺失时间 → `455m` = `7:35`，缺失绝不按 `0` 计算）；
- `D02`/`D03`/`D04`/`Q04`：仅感受（时间与时长为 `null`）、改感受保留已存时间、`clearTimes=true` 清空时间、最早可选日允许 `D-7` 上床、`>16h`（1050 分）允许保存、单端/未来超 5 分钟/倒挂/日期错配/超窗均返 `400`、晨记永不解锁 `star_trophy`；
- `D01`/`D08`：夜间 `[D-1 18:00, D 04:00)` 毫秒边界、`stretch` 专属过滤、`<300s` 排除、`todayJournal` 与夜间活动独立删除；
- `D05`/`D09`/`D10`：原子跨日移动保留 `journalId`、`fromWakeDay == toWakeDay` 返 `400`、保留旧时间移日错配返 `400` 且源日无损、目标日占用返 `409 TARGET_DAY_OCCUPIED` + `details.target`、删后同日 `expectedVersion=0` 重建、活跃存在时 `expectedVersion=0` 返 `409 VERSION_CONFLICT`；
- `D07`：跨午夜时钟推进后超 7 天编辑返 `400`、`records/history?category=journals` 降序游标分页（含跨类别游标拒 `400`）与 `saveEnabled=false` 下超 7 天删除成功；
- `T1`/`T2`/`T3`/`T6`/`T8`：跨账号 `404`、幂等重放与异载冲突 `409`、双连接并发撤回授权竞态、墓碑优先于旧 `requestId` 重放（`409 RECORD_ALREADY_DELETED`）、活跃删除过期版本 `409 VERSION_CONFLICT`、注销后旧令牌全拒 `401`；
- `T5` 双独立并发连接（`ThreadPoolExecutor` + `threading.Barrier(2)`）：同日 `expectedVersion=0` 并发创建（`[200, 409]`）、`move(21→20)` vs `PUT(21)`（`[200, 409]`）、对向 `move(16→17)` vs `move(17→16)`（无死锁，双 `409 TARGET_DAY_OCCUPIED`）、`PUT` vs `DELETE`（`[200, 409]`）；
- 瞬时锁重试：注入 `errno 1213` 瞬时恢复、`errno 1205` 耗尽返 `503 SERVICE_UNAVAILABLE (retryable=true)`。

## 4. 回滚与未验证边界

- **回滚方案**：若合入前需回退，弃用本分支或 `git revert`；库表回退可执行 `alembic downgrade -1`（回至 `0002_workouts_sleep_sessions`，已实测无 errno `1553`）。
- **未覆盖/待后续任务**：
  - 客户端锁定编辑起床日、`>16h` 非阻断温柔提醒、7 天趋势图与双端交互联调属 `APP-14`；
  - `errno 1213/1205` 重试为注入式 `OperationalError` 验证；
  - 尚未推送远端或触发云端 CI，合入后按方案 A 另开台账/画布归档 PR。
