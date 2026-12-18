# APP-02 · 煤球运动睡眠助手服务端最小工程

本目录仅包含受控隔离的 **Python 3.13 + FastAPI + SQLAlchemy 2 + PyMySQL + Alembic** 最小工程骨架（无任何业务表、业务接口或线上连接）。

## 1. 运行环境与组件基线

- **Python**: `>=3.13,<3.14`（已验证 `3.13.14`）
- **Web 框架**: FastAPI + Uvicorn（所有数据库访问使用同步 `def` 路由与同步 `Session`，避免阻塞事件循环）
- **ORM / 迁移**: SQLAlchemy 2 + PyMySQL + cryptography + Alembic（`alembic/versions/` 保持为空）
- **数据库**: 隔离 MySQL `8.4 LTS / InnoDB`

## 2. 环境变量（Fail-Closed）

所有数据库凭据必须通过环境变量显式注入，缺失密码、使用系统库（`mysql`/`sys`/`information_schema`/`performance_schema`）、使用非 `mysql+pymysql` 协议或使用 `prod`/`production` 环境名都会在启动时直接拒绝配置。参考 [.env.example](.env.example)。

## 3. 最小接口（仅探活）

- `GET /healthz`：进程健康检查（返回 `{"status": "ok", "env": "<env>"}`）
- `GET /readyz`：使用同步会话对隔离 MySQL 执行 `SELECT 1`，正常返回 `200`，不可达返回 `503` 且日志与返回体均脱敏。

## 4. 连接池预算核算

按 `planning/progress/2026-12-18/p1-app/architecture.md` 的单机资源与连接数核算要求：

$$\text{单容器最大连接数} = (\text{pool\_size} + \text{max\_overflow}) \times \text{workers}$$

| 参数 | 默认值 | 单 worker 上限 | 说明 |
|---|---|---|---|
| `MOCHI_DB_POOL_SIZE` | `2` | 2 | 常驻连接池大小 |
| `MOCHI_DB_MAX_OVERFLOW` | `2` | 2 | 短时突发溢出上限 |
| `MOCHI_DB_POOL_TIMEOUT` | `5` 秒 | - | 获取连接超时 |
| `MOCHI_DB_POOL_RECYCLE` | `1800` 秒 | - | 空闲回收，配合 `pool_pre_ping=True` |
| **合计（1 worker）** | - | **4 连接** | 若将来扩至 2 workers，上限为 `8` 连接，且需在 MySQL `max_connections` 中额外预留管理与迁移连接（至少 10+）。未完成混合负载压测前严禁共机生产部署。 |

## 5. 本地测试与 Docker Compose 用法

### 运行自动化测试（自动在临时目录拉起隔离 MySQL 8.4.9）

```powershell
cd backend
uv sync
uv run pytest -v
```

### 使用 Docker Compose 隔离验证

```powershell
cd backend
# 先设置环境变量 MOCHI_MYSQL_ROOT_PASSWORD、MOCHI_DB_USER、MOCHI_DB_PASSWORD、MOCHI_DB_NAME
docker compose config -q
docker compose up -d --build
```
