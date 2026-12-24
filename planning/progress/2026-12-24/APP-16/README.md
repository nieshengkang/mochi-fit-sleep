# APP-16 基础闭环集成验收报告（阶段性自动化验收，**禁止据此直接发布**）

- **日期**：2026-12-24
- **分支 / 基线**：`test/APP-16-core-loop-acceptance`（基于 `origin/develop @ 51caf8d`，含 `PR #1`～`#18` / `APP-01`～`04`、`APP-07`～`14`）
- **改动范围**：严格限定在 `e2e/app/` 与 `planning/progress/2026-12-24/APP-16/`（未修改 `backend/`、`frontend/`、`docs/`、`WORK_STATE.md`、`e2e/gates/` 及任何保护基线目录）。

> **发布红线声明**：本报告仅记录隔离环境自动化契约回归、真实 `MySQL 8.4.9` 迁移升降级演练、真实 FastAPI `uvicorn` 双账号端到端回归及代码/清单发布扫描结果。**物理真机项（锁屏音频、蓝牙关闭真机回归、Keychain/KeyStore、读屏/小屏大字）及外部审批项（真实微信/Apple/SMTP、`Q02` 法务定稿、`GH` 穿戴）仍未执行，严禁据此直接对外发布。**

## 1. 已实跑自动化验收结果

### 1.1 契约一致性与发布包扫描（`e2e/app/verify_contracts_and_release.py`）

命令：`cd backend && uv run python -B -X utf8 ../e2e/app/verify_contracts_and_release.py` → **`5/5 all_ok: true`**

| 检查项 | 结果 | 实测摘要 |
|---|---|---|
| `openapi_route_parity` | `PASS` | `docs/04-api/openapi.yaml` 全部 `28` 条操作与 FastAPI `app.openapi()` 100% 匹配（`missing: []`、`extra: []`、`docs_disabled: true`） |
| `fail_closed_backend_defaults` | `PASS` | `auth_password_enabled` / `auth_wechat_enabled` / `auth_apple_enabled` / `email_delivery_enabled` 默认均为 `false`；`prod` 库名与 `production` 环境均被拒绝；`max_future_clock_skew_ms=300000`；曲目白名单 `["rain_purr_v1"]` |
| `frontend_demo_isolation` | `PASS` | 扫描 `45` 个 Dart 源码文件，零演示/快进/假身份/时段切换残留 |
| `no_unapproved_analytics_events` | `PASS` | 扫描 `64` 个前后端源码与依赖文件，零未获批统计/上报 SDK |
| `permissions_and_wearable_gate` | `PASS` | Android 仅含 5 项最小获批权限（`INTERNET`、`FOREGROUND_SERVICE`、`FOREGROUND_SERVICE_MEDIA_PLAYBACK`、`WAKE_LOCK`、`POST_NOTIFICATIONS`）；`AndroidManifest.xml`、`Info.plist`、`pubspec.yaml` 均零 BLE / HealthKit / Health Connect / 步数 / 传感器权限 |

### 1.2 隔离 `MySQL 8.4.9` 迁移升降级演练与真实 HTTP 双账号端到端回归（`e2e/app/test_dual_account_e2e.py`）

命令：`cd backend && uv run python -B -X utf8 ../e2e/app/test_dual_account_e2e.py` → **`11/11 all_ok: true`**（`mysql_version: 8.4.9`）

| 用例编号 | 结果 | 验证点 |
|---|---|---|
| `MIGRATION_ROLLBACK_DRILL` | `PASS` | `alembic upgrade head`（14 张业务表）→ `downgrade base`（0 张残留表）→ `upgrade head`（14 张表完整重建） |
| `E2E-01_probes_and_fail_closed_channels` | `PASS` | `/healthz`、`200 /readyz`；微信挑战与 Apple 登录默认 `503 AUTH_CHANNEL_DISABLED` |
| `E2E-02_dual_account_register_defaults` | `PASS` | 双账号注册 `201`，新账号默认 `saveEnabled=false`、`consentVersion=1`、5 件默认装扮、`star_trophy` 未解锁 |
| `E2E-03_consent_gate_and_independent_wardrobe` | `PASS` | `saveEnabled=false` 阻断普通写入（`403 CONSENT_DISABLED`）；衣橱穿戴独立校验可用，未解锁奖杯拒绝（`403 ITEM_NOT_OWNED`） |
| `E2E-04_a03_single_quota_and_trophy_once` | `PASS` | `a03_result_exception` 会话单条补存成功并唯一解锁 `star_trophy`，第二条不同运动被 `403 CONSENT_DISABLED` 阻断 |
| `E2E-05_idempotency_tombstone_trophy_retained` | `PASS` | 解锁不自动穿戴；幂等重放；`299s` 短运动返回 `422 QUALIFICATION_NOT_MET`；删除后墓碑阻断重放复活（`409 RECORD_ALREADY_DELETED`）且奖杯不收回 |
| `E2E-06_nightly_review_window_accuracy` | `PASS` | `[D-1 18:00, D 04:00)` 夜间回顾仅统计确认 `stretch`（`420s`）与有效助眠（`1800s`），排除同窗口 `walk` |
| `E2E-07_journals_lifecycle_conflicts_move` | `PASS` | 创建带时间晨记、仅改感受保留时间、`VERSION_CONFLICT` 返回 `details.current`、>16h 无服务端硬上限（`Q04`）、移日 `TARGET_DAY_OCCUPIED` 不覆盖、保留时间跨日不一致返回 `400`、显式 `clearTimes=true` 原子移动 |
| `E2E-08_cross_account_isolation` | `PASS` | 账号 B 无法读取/删除/移动账号 A 的运动、助眠与晨记（返回空列表 / `404`） |
| `E2E-09_account_deletion_and_session_revocation` | `PASS` | `saveEnabled=false` 仍允许删除历史晨记；错确认词返回 `400`；`DELETE` 注销申请返回 `202` 并原子失效旧会话（`401`），受限 `statusToken` 可轮询进度，账号 B 完全不受影响 |
| `E2E-10_no_secret_echo_in_errors` | `PASS` | 校验错误与日志不回显密码与明文凭据 |

### 1.3 后端全量契约与并发回归（`backend/`）

命令：`cd backend && uv run pytest -v`（本地隔离 `MySQL 8.4.9`，含 `T1–T8` 双连接并发用例）→ **`38 passed, 1 warning in 116.57s`**（唯一告警为 `starlette.testclient` 上游弃用提示）。

### 1.4 客户端自动化基线（复用已合并至 `origin/develop @ 51caf8d` 的最新双路径 CI 证据）

- `PR #17` CI（`#51583476362` attempt 2）与 `develop` `push` CI（`#51586886965` attempt 3）已全绿：
  - `flutter analyze`：`No issues found!`
  - `flutter test`：`54/54`（含 `HttpMochiAuthGateway` / `HttpMochiRecordsGateway` / `HttpMochiJournalGateway` 回环 HTTP 测试、`320×568 @ 1.6x` 零溢出测试）
  - Android Debug APK 构建与 `macos-latest` `flutter build ios --no-codesign` 均通过

## 2. 小程序特有用例单列（相对双端 App 差异）

- 微信原生/小程序专用路径（如 wx.login 静默态、小程序 `BackgroundAudioManager` 限制、微信分包体积上限 `Q06`）**不在当前双端 App 主体（`G0`）本次回归范围内**；小程序仅按需保留极简登录确认页，提测前单独核验。

## 3. 未执行与阻断项清单（严禁据此直接发布）

| 类别 | 项目 | 状态 / 原因 | 后续解阻条件 |
|---|---|---|---|
| 真机音频 | `APP-08` · `Q01` / `C09` / `C10`（15/30/60 分钟锁屏连续播放、来电/拔耳机/后台回收） | **未执行** | 正式预混音源 + iOS/Android 物理真机验收 |
| 真机硬件 | `APP-05` / `APP-06` / `APP-15` · `GH`（BLE 心率、分级活动消耗、蓝牙关闭真机回归） | **BLOCKED（`GH`）** | 六组设备矩阵真机实测与人工签核（当前代码层已确认蓝牙/健康权限关闭且主流程完全可用） |
| 真实外部凭据 | 微信快捷登录、Apple 登录、SMTP 邮箱绑定/找回 | **fail-closed** | 线上凭据与域名回调真机联调 |
| 法律合规 | `Q02` 正式《用户协议》《隐私政策》主体与 SLA | **OPEN** | 法务定稿替换 `draft-v0.1-isolated` |
| 埋点分析 | `Q05` 周双用率/次晨记录率口径与统计批准 | **OPEN** | 正式批准前严禁接入任何分析上报 SDK |
| 兼容性/安全 | `Q06` 最低系统版本、真机 Keychain/KeyStore、TalkBack/VoiceOver 读屏、发布签名包（Release IPA/AAB）扫描 | **未执行** | 双端物理真机与 Release 签名流水线就绪 |
