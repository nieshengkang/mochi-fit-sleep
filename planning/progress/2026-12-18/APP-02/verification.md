# APP-02 验证记录 · 服务端最小工程

- **日期**：2026-12-18
- **分支 / Worktree**：`feat/APP-02-backend-scaffold`（`F:\chongwu\wt-app-02`）
- **范围**：仅新增 `backend/**` 基础工程、配置校验、日志脱敏、Alembic 空骨架、Docker/Compose 隔离配置与集成测试（无业务表、无业务接口、无生产连接）。

## 1. 复现命令与实测结果

### A. 本机隔离 MySQL 8.4.9 临时实例测试

```powershell
cd F:\chongwu\wt-app-02\backend
uv sync
uv run pytest -v
```

- Python `3.13.14` + `uv 0.12.18` 完成依赖锁定（`uv.lock`）；
- `pytest` 自动初始化临时 `MySQL 8.4.9` 实例，创建 `mochi_test_isolated`、`mochi_other_forbidden` 与最小权限账号 `mochi_app`：
  - **结果**：`7 passed, 1 warning in 13.81s`（退出码 `0`）。

### B. Docker Compose 隔离 `mysql:8.4` 容器测试

```powershell
cd F:\chongwu\wt-app-02\backend
$env:MOCHI_MYSQL_ROOT_PASSWORD='IsolatedRoot#2026'
$env:MOCHI_DB_USER='mochi_app'
$env:MOCHI_DB_PASSWORD='IsolatedTestPass#2026'
$env:MOCHI_DB_NAME='mochi_test_isolated'
docker compose config -q
docker compose up -d mysql --wait
$env:MOCHI_TEST_MYSQL_ADMIN_URL='mysql+pymysql://root:IsolatedRoot#2026@127.0.0.1:13306/mysql'
uv run pytest -v
docker compose down -v
```

- `docker compose config -q`：退出码 `0`；
- `backend-mysql-1`（`mysql:8.4`）健康就绪后执行 `pytest`：
  - **结果**：`7 passed, 1 warning in 3.53s`（退出码 `0`），测毕已执行 `docker compose down -v` 清理容器与卷。

## 2. 7 项测试覆盖清单

1. `test_isolated_mysql_startup_probes_empty_db_and_pool_release`：MySQL 8.4 空库启动、`/healthz`（200）、`/readyz`（200）、`SHOW TABLES` 为空、退出 `lifespan` 后 `information_schema.processlist` 确认 `mochi_app` 连接归零；
2. `test_alembic_current_succeeds_against_empty_isolated_db`：`python -m alembic current` 在空隔离库退出码 `0`；
3. `test_invalid_configurations_fail_closed`：拒绝空配置、`production` 环境、系统库（`mysql`/`sys`/`information_schema`/`performance_schema`）、`prod` 命名及 `sqlite` 驱动；
4. `test_readiness_returns_503_and_redacts_secrets_on_bad_credentials`：错误凭据下 `/readyz` 返回 `503`，HTTP 响应与日志均不泄露密码；
5. `test_least_privilege_db_isolation`：`mochi_app` 访问 `mochi_other_forbidden` 与 `mysql.user` 被拒绝；
6. `test_log_and_settings_redaction`：`repr(settings)`、`safe_dsn()`、`redact_text` 与 `SecretRedactionFilter` 均完成凭据与 Bearer 令牌脱敏；
7. `test_scaffold_has_only_probe_routes_and_sync_handlers`：仅存在 `/healthz` 与 `/readyz` 两个路由，且均使用同步 `def` 处理函数。

## 3. 连接池预算与未验证项

- 单 worker 默认配置 `MOCHI_DB_POOL_SIZE=2`、`MOCHI_DB_MAX_OVERFLOW=2`，单进程最大连接数上限 `4`；
- 暂未构建并运行 `backend/Dockerfile` 镜像本身（本次通过 `docker compose` 实测了 `mysql:8.4` 容器 + 宿主机 Python 3.13 运行 `uvicorn`/`pytest`），后续可由 `APP-04` 在 CI 中并入镜像构建检查。
