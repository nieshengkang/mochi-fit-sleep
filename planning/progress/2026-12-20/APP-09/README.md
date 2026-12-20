# APP-09 · 登录与授权服务实施与验证记录（2026-12-20）

- **任务 / 分支**：`APP-09` · `feat/APP-09-auth-consent-service`（基于 `origin/develop @ 923aca0`，隔离工作树 `F:\chongwu\wt-app-09`）
- **关联裁决**：[CCR-20261220-APP-09-auth-login-contract.md](../../../ccr/CCR-20261220-APP-09-auth-login-contract.md)（人工 CTO 批准 `D1`～`D8` 全部按推荐方案生效）
- **未放行外部边界**：微信开放平台/小程序与 Apple 真实线上凭据、真实 SMTP 邮件服务、`Q02` 法务正式条款主体均保持 `fail-closed`（运行开关默认 `false`）。

## 1. 变更范围

- **契约与 Schema**：
  - `planning/ccr/CCR-20261220-APP-09-auth-login-contract.md`
  - `docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md`（增 4 张 `GI` 表 + `account_deletion_requests.status_token_hash` / `status_token_expires_at_ms`）
  - `docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md` & `docs/04-api/openapi.yaml`（v1.1.0：增 12 个认证扩展操作与 7 个错误码，共 19 个错误码）
- **后端实现（`backend/`）**：
  - 依赖：`pyproject.toml` + `uv.lock` 新增 `argon2-cffi>=23.1,<26.0`（实际锁 `25.1.0`）
  - 迁移：`alembic/versions/0001_auth_consent_core.py`（11 张表：`accounts`、`account_sessions`、`account_consents`、`account_wardrobes`、`account_rewards`、`idempotency_records`、`account_deletion_requests`、`account_credentials`、`external_identities`、`wechat_login_challenges`、`one_time_auth_tokens`）
  - 代码：`app/{config,logging_utils,errors,time_utils,security,ports,models,schemas,auth_service,routes_auth,main}.py`、`alembic/env.py`、`.env.example`
  - 测试：`tests/test_app_scaffold.py`（更新受控路由断言，扁平化 FastAPI `0.168` `_IncludedRouter`）、`tests/test_auth_consent_app09.py`

## 2. 验证命令与结果

- **隔离 MySQL 8.4.9 全量测试**（`Set-Location backend; uv run pytest -v`）：
  - `15 passed, 1 warning in 34.42s`（`test_app_scaffold.py` 7/7 + `test_auth_consent_app09.py` 8/8）
  - 实测捕获并修复 4 个真实问题：
    1. MySQL 8.4 `DROP INDEX` 报错 1553（FK 支撑索引由 `DROP TABLE` 原子删除）；
    2. FastAPI `0.168` `_IncludedRouter` 扁平化路由遍历；
    3. SQLAlchemy `db.rollback()` 后访问 ORM 过期属性重新开启隐式事务，以及失败计数/锁定与挑战过期状态在抛 `ApiError` 时被事务回滚（改为事务提交后再抛 `deferred_error`）；
    4. SQLAlchemy 子 logger `sqlalchemy.engine.Engine` 绕过父 logger 脱敏过滤器且原正则未匹配带下划线/引号的 `password_hash` 与 `$argon2id$`。
- **架构与隔离门禁**：`python -B -X utf8 e2e/gates/check_architecture_and_isolation.py` → `GATE OK: 5/5 checks passed`
- **门禁正负例单测**：`python -B -X utf8 -m unittest discover -s e2e/gates -v` → `Ran 6 tests · OK`
- **排期与 PRD 覆盖校验**：`python -B -X utf8 planning/progress/2026-12-18/p1-app/verify.py` → `Ran 5 tests · OK`，`16 tasks, DAG OK, 49/49 PRD IDs mapped`

## 3. 未执行边界（严禁冒充）

- 未接入真实微信小程序登录回跳、Apple Sign-In 线上 JWKS 验签或真实 SMTP 邮件发送；
- 未执行 `APP-11`（`workouts` / `sleep_sessions` / 授奖 / 衣橱写）与 `APP-13`（`journals` / 夜间回顾）；
- 未合入 `develop` / `main`，未更新 `planning/ISSUE_CATALOG.csv`、`WORK_STATE.md`、`OPEN_DECISIONS.md` 或 `docs/diagram/*`（留待台账归档 PR 按方案 A 统一同步）。
