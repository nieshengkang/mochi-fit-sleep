"""Integration and contract boundary tests for APP-02 backend scaffold."""

from __future__ import annotations

import inspect
import logging
import os
import subprocess
import sys
from pathlib import Path

import pymysql
import pytest
from fastapi.testclient import TestClient
from pydantic import ValidationError

from app.config import Settings
from app.logging_utils import SecretRedactionFilter, redact_text
from app.main import create_app
from tests.conftest import IsolatedMySQLTarget

BACKEND_ROOT = Path(__file__).resolve().parents[1]


def _make_settings(isolated_mysql: IsolatedMySQLTarget, **overrides: object) -> Settings:
    params: dict[str, object] = {
        "env": "test",
        "db_host": isolated_mysql.host,
        "db_port": isolated_mysql.port,
        "db_user": isolated_mysql.app_user,
        "db_password": isolated_mysql.app_password,
        "db_name": isolated_mysql.app_db,
        "db_pool_size": 2,
        "db_max_overflow": 2,
        "db_pool_timeout": 5,
        "db_pool_recycle": 1800,
        "db_connect_timeout": 3,
    }
    params.update(overrides)
    return Settings(**params)


def test_isolated_mysql_startup_probes_empty_db_and_pool_release(
    isolated_mysql: IsolatedMySQLTarget,
    caplog: pytest.LogCaptureFixture,
) -> None:
    """Verify MySQL 8.4 empty DB startup, probes, zero business tables, and full pool release."""
    assert isolated_mysql.mysql_version.startswith("8.4.")
    settings = _make_settings(isolated_mysql)

    with caplog.at_level(logging.INFO, logger="mochi.app"):
        app = create_app(settings)
        with TestClient(app) as client:
            health = client.get("/healthz")
            assert health.status_code == 200
            assert health.json() == {"status": "ok", "env": "test"}

            ready = client.get("/readyz")
            assert ready.status_code == 200
            body = ready.json()
            assert body["status"] == "ready"
            assert body["database"] == "ok"
            assert body["mysql_version"].startswith("8.4.")

            assert app.state.engine.pool.size() == 2
            assert app.state.engine.pool._max_overflow == 2

            with isolated_mysql.app_connect() as conn:
                with conn.cursor() as cur:
                    cur.execute("SHOW TABLES")
                    tables = {row[0] for row in cur.fetchall()}
                    assert tables <= {"alembic_version"}

    # After TestClient exits lifespan, engine.dispose() must release all app connections.
    with isolated_mysql.admin_connect() as conn:
        with conn.cursor() as cur:
            cur.execute(
                "SELECT COUNT(*) FROM information_schema.processlist WHERE USER = %s",
                (isolated_mysql.app_user,),
            )
            assert cur.fetchone()[0] == 0

    assert isolated_mysql.app_password not in caplog.text


def test_alembic_current_succeeds_against_empty_isolated_db(
    isolated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify Alembic CLI reads isolated env settings and inspects an empty migration tree."""
    env = os.environ.copy()
    env.update(
        {
            "MOCHI_ENV": "test",
            "MOCHI_DB_HOST": isolated_mysql.host,
            "MOCHI_DB_PORT": str(isolated_mysql.port),
            "MOCHI_DB_USER": isolated_mysql.app_user,
            "MOCHI_DB_PASSWORD": isolated_mysql.app_password,
            "MOCHI_DB_NAME": isolated_mysql.app_db,
        }
    )
    proc = subprocess.run(
        [sys.executable, "-m", "alembic", "current"],
        cwd=BACKEND_ROOT,
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )
    assert proc.returncode == 0, f"alembic failed: {proc.stdout}\n{proc.stderr}"
    assert isolated_mysql.app_password not in proc.stdout
    assert isolated_mysql.app_password not in proc.stderr


def test_invalid_configurations_fail_closed(monkeypatch: pytest.MonkeyPatch) -> None:
    """Reject missing credentials, system databases, non-MySQL drivers, and prod environments."""
    for key in list(os.environ):
        if key.startswith("MOCHI_") and key != "MOCHI_TEST_MYSQL_ADMIN_URL":
            monkeypatch.delenv(key, raising=False)

    with pytest.raises(ValidationError):
        Settings()

    with pytest.raises(ValidationError):
        Settings(
            env="production",
            db_host="127.0.0.1",
            db_user="mochi_app",
            db_password="Secret#123",
            db_name="mochi_test",
        )

    for forbidden_db in ("mysql", "sys", "information_schema", "performance_schema", "mochi_prod"):
        with pytest.raises(ValidationError):
            Settings(
                env="test",
                db_host="127.0.0.1",
                db_user="mochi_app",
                db_password="Secret#123",
                db_name=forbidden_db,
            )

    with pytest.raises(ValidationError):
        Settings(
            env="test",
            database_url="sqlite:///./local.db",
        )


def test_readiness_returns_503_and_redacts_secrets_on_bad_credentials(
    isolated_mysql: IsolatedMySQLTarget,
    caplog: pytest.LogCaptureFixture,
) -> None:
    """Return 503 when DB auth fails and never leak password into HTTP body or logs."""
    wrong_secret = "WrongSecret#998877"
    settings = _make_settings(isolated_mysql, db_password=wrong_secret)

    with caplog.at_level(logging.WARNING, logger="mochi.app"):
        app = create_app(settings)
        with TestClient(app) as client:
            resp = client.get("/readyz")
            assert resp.status_code == 503
            assert resp.json() == {"status": "not_ready", "database": "unavailable"}
            assert wrong_secret not in resp.text

    assert wrong_secret not in caplog.text


def test_least_privilege_db_isolation(isolated_mysql: IsolatedMySQLTarget) -> None:
    """Least-privilege app user must be denied access to sibling DB and mysql.user."""
    with isolated_mysql.app_connect() as conn:
        with conn.cursor() as cur:
            with pytest.raises(pymysql.err.OperationalError):
                cur.execute(f"SHOW TABLES FROM `{isolated_mysql.forbidden_db}`")
            with pytest.raises(pymysql.err.OperationalError):
                cur.execute("SELECT user FROM mysql.user LIMIT 1")


def test_log_and_settings_redaction(isolated_mysql: IsolatedMySQLTarget) -> None:
    """Verify Settings.__repr__, safe_dsn, redact_text, and logging filter mask secrets."""
    settings = _make_settings(isolated_mysql)
    secret = isolated_mysql.app_password

    assert secret not in repr(settings)
    assert secret not in settings.safe_dsn()
    assert "***" in settings.safe_dsn()

    raw_line = (
        f"connect mysql+pymysql://{isolated_mysql.app_user}:{secret}@127.0.0.1:3306/db "
        f"password={secret} Authorization: Bearer header.payload.sig"
    )
    masked = redact_text(raw_line, settings.secret_values())
    assert secret not in masked
    assert "header.payload.sig" not in masked

    flt = SecretRedactionFilter(settings.secret_values())
    record = logging.LogRecord(
        name="mochi.test",
        level=logging.ERROR,
        pathname=__file__,
        lineno=1,
        msg="failed with url %s",
        args=(f"mysql+pymysql://u:{secret}@localhost/db",),
        exc_info=None,
    )
    assert flt.filter(record) is True
    assert secret not in record.getMessage()


def _iter_route_endpoints(routes: list[object], prefix: str = "") -> list[tuple[str, object]]:
    """Flatten FastAPI routes including nested _IncludedRouter wrappers (FastAPI 0.168+)."""
    found: list[tuple[str, object]] = []
    for route in routes:
        inner_router = getattr(route, "original_router", None)
        if inner_router is not None:
            route_prefix = str(getattr(route, "prefix", "") or "")
            found.extend(_iter_route_endpoints(list(inner_router.routes), prefix + route_prefix))
            continue
        path = getattr(route, "path", None)
        endpoint = getattr(route, "endpoint", None)
        if path is not None and endpoint is not None:
            found.append((prefix + str(path), endpoint))
    return found


def test_scaffold_has_only_approved_routes_and_sync_handlers(
    isolated_mysql: IsolatedMySQLTarget,
) -> None:
    """Ensure only probes and approved APP-09/APP-11/APP-13 routes exist, all sync."""
    settings = _make_settings(isolated_mysql)
    app = create_app(settings)
    expected_paths = {
        "/healthz",
        "/readyz",
        "/api/v1/me",
        "/api/v1/auth/logout",
        "/api/v1/me/consent",
        "/api/v1/account/deletion-requests",
        "/api/v1/account/deletion-requests/{deletion_request_id}",
        "/api/v1/auth/password/register",
        "/api/v1/auth/password/login",
        "/api/v1/auth/password/change",
        "/api/v1/auth/password/reset/request",
        "/api/v1/auth/password/reset/confirm",
        "/api/v1/me/email/bind-request",
        "/api/v1/me/email/verify",
        "/api/v1/auth/wechat/challenges",
        "/api/v1/auth/wechat/challenges/{challenge_id}/confirm",
        "/api/v1/auth/wechat/challenges/{challenge_id}/cancel",
        "/api/v1/auth/wechat/exchange",
        "/api/v1/auth/apple/exchange",
        "/api/v1/workouts",
        "/api/v1/workouts/{workout_id}",
        "/api/v1/sessions",
        "/api/v1/sessions/{session_id}",
        "/api/v1/home/summary",
        "/api/v1/workouts/weekly",
        "/api/v1/records/history",
        "/api/v1/me/wardrobe/equipped",
        "/api/v1/journals/{wake_day}",
        "/api/v1/journals/{journal_id}/move",
        "/api/v1/journals/{journal_id}",
    }
    flattened = _iter_route_endpoints(list(app.routes))
    paths = {path for path, _endpoint in flattened}
    assert paths == expected_paths

    for path, endpoint in flattened:
        if path in expected_paths:
            assert inspect.iscoroutinefunction(endpoint) is False
