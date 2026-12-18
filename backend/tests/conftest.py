"""Isolated MySQL 8.4 fixtures for APP-02 integration tests."""

from __future__ import annotations

import os
import shutil
import socket
import subprocess
import time
from dataclasses import dataclass
from pathlib import Path
from typing import Iterator

import pymysql
import pytest
from sqlalchemy.engine import make_url

APP_DB = "mochi_test_isolated"
FORBIDDEN_DB = "mochi_other_forbidden"
APP_USER = "mochi_app"
APP_PASS = "IsolatedTestPass#2026"


@dataclass(frozen=True)
class IsolatedMySQLTarget:
    host: str
    port: int
    admin_user: str
    admin_password: str
    app_user: str
    app_password: str
    app_db: str
    forbidden_db: str
    mysql_version: str

    def admin_connect(self, database: str | None = None) -> pymysql.Connection:
        return pymysql.connect(
            host=self.host,
            port=self.port,
            user=self.admin_user,
            password=self.admin_password,
            database=database,
            charset="utf8mb4",
            autocommit=True,
        )

    def app_connect(self, database: str | None = None) -> pymysql.Connection:
        return pymysql.connect(
            host=self.host,
            port=self.port,
            user=self.app_user,
            password=self.app_password,
            database=database or self.app_db,
            charset="utf8mb4",
            autocommit=True,
        )


def _find_free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.bind(("127.0.0.1", 0))
        return int(sock.getsockname()[1])


def _find_mysqld() -> Path:
    candidates = [
        shutil.which("mysqld"),
        r"E:\softWare\MySQL\mysql-8.4.9-winx64\bin\mysqld.exe",
    ]
    for item in candidates:
        if item and Path(item).is_file():
            return Path(item)
    raise RuntimeError(
        "MySQL 8.4 mysqld binary not found and MOCHI_TEST_MYSQL_ADMIN_URL is not set."
    )


def _wait_for_mysql(host: str, port: int, user: str, password: str, proc: subprocess.Popen[str]) -> str:
    deadline = time.monotonic() + 45.0
    last_error: Exception | None = None
    while time.monotonic() < deadline:
        if proc.poll() is not None:
            output = proc.stdout.read() if proc.stdout else ""
            raise RuntimeError(f"Temporary mysqld exited prematurely ({proc.returncode}): {output}")
        try:
            with pymysql.connect(
                host=host,
                port=port,
                user=user,
                password=password,
                connect_timeout=2,
                autocommit=True,
            ) as conn:
                with conn.cursor() as cur:
                    cur.execute("SELECT VERSION()")
                    return str(cur.fetchone()[0])
        except Exception as exc:
            last_error = exc
            time.sleep(0.25)
    raise RuntimeError(f"Timed out waiting for temporary mysqld on {host}:{port}: {last_error}")


def _provision_isolated_databases(
    host: str, port: int, admin_user: str, admin_password: str
) -> str:
    with pymysql.connect(
        host=host,
        port=port,
        user=admin_user,
        password=admin_password,
        charset="utf8mb4",
        autocommit=True,
    ) as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT VERSION()")
            version = str(cur.fetchone()[0])
            cur.execute(
                f"CREATE DATABASE IF NOT EXISTS `{APP_DB}` "
                "CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci"
            )
            cur.execute(
                f"CREATE DATABASE IF NOT EXISTS `{FORBIDDEN_DB}` "
                "CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci"
            )
            cur.execute(
                f"CREATE USER IF NOT EXISTS '{APP_USER}'@'127.0.0.1' "
                f"IDENTIFIED BY '{APP_PASS}'"
            )
            cur.execute(
                f"CREATE USER IF NOT EXISTS '{APP_USER}'@'localhost' "
                f"IDENTIFIED BY '{APP_PASS}'"
            )
            cur.execute(
                f"ALTER USER '{APP_USER}'@'127.0.0.1' IDENTIFIED BY '{APP_PASS}'"
            )
            cur.execute(
                f"ALTER USER '{APP_USER}'@'localhost' IDENTIFIED BY '{APP_PASS}'"
            )
            cur.execute(f"REVOKE ALL PRIVILEGES, GRANT OPTION FROM '{APP_USER}'@'127.0.0.1'")
            cur.execute(f"REVOKE ALL PRIVILEGES, GRANT OPTION FROM '{APP_USER}'@'localhost'")
            cur.execute(
                f"GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, DROP, INDEX, REFERENCES "
                f"ON `{APP_DB}`.* TO '{APP_USER}'@'127.0.0.1'"
            )
            cur.execute(
                f"GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, DROP, INDEX, REFERENCES "
                f"ON `{APP_DB}`.* TO '{APP_USER}'@'localhost'"
            )
            cur.execute("FLUSH PRIVILEGES")
            return version


@pytest.fixture(scope="session")
def isolated_mysql(tmp_path_factory: pytest.TempPathFactory) -> Iterator[IsolatedMySQLTarget]:
    """Provide an isolated MySQL 8.4 instance (external test URL or local temporary mysqld)."""
    external_url = os.environ.get("MOCHI_TEST_MYSQL_ADMIN_URL", "").strip()
    if external_url:
        parsed = make_url(external_url)
        host = parsed.host or "127.0.0.1"
        port = int(parsed.port or 3306)
        admin_user = parsed.username or "root"
        admin_password = parsed.password or ""
        version = _provision_isolated_databases(host, port, admin_user, admin_password)
        yield IsolatedMySQLTarget(
            host=host,
            port=port,
            admin_user=admin_user,
            admin_password=admin_password,
            app_user=APP_USER,
            app_password=APP_PASS,
            app_db=APP_DB,
            forbidden_db=FORBIDDEN_DB,
            mysql_version=version,
        )
        return

    mysqld_exe = _find_mysqld()
    instance_dir = tmp_path_factory.mktemp("mysql84_isolated")
    datadir = instance_dir / "data"
    datadir.mkdir(parents=True, exist_ok=True)
    port = _find_free_port()

    init_cmd = [
        str(mysqld_exe),
        "--initialize-insecure",
        f"--datadir={datadir}",
        "--console",
    ]
    init_res = subprocess.run(init_cmd, capture_output=True, text=True, check=False)
    if init_res.returncode != 0:
        raise RuntimeError(f"mysqld --initialize-insecure failed: {init_res.stdout}\n{init_res.stderr}")

    init_sql = instance_dir / "init_root.sql"
    init_sql.write_text(
        "CREATE USER IF NOT EXISTS 'root'@'127.0.0.1' IDENTIFIED BY '';\n"
        "GRANT ALL PRIVILEGES ON *.* TO 'root'@'127.0.0.1' WITH GRANT OPTION;\n"
        "FLUSH PRIVILEGES;\n",
        encoding="utf-8",
    )

    server_cmd = [
        str(mysqld_exe),
        f"--datadir={datadir}",
        f"--port={port}",
        "--bind-address=127.0.0.1",
        f"--init-file={init_sql}",
        "--mysqlx=OFF",
        "--skip-name-resolve",
        "--innodb-buffer-pool-size=64M",
        "--max-connections=40",
        "--console",
    ]
    proc = subprocess.Popen(
        server_cmd,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )
    try:
        _wait_for_mysql("127.0.0.1", port, "root", "", proc)
        version = _provision_isolated_databases("127.0.0.1", port, "root", "")
        yield IsolatedMySQLTarget(
            host="127.0.0.1",
            port=port,
            admin_user="root",
            admin_password="",
            app_user=APP_USER,
            app_password=APP_PASS,
            app_db=APP_DB,
            forbidden_db=FORBIDDEN_DB,
            mysql_version=version,
        )
    finally:
        try:
            with pymysql.connect(
                host="127.0.0.1",
                port=port,
                user="root",
                password="",
                connect_timeout=2,
                autocommit=True,
            ) as conn:
                with conn.cursor() as cur:
                    cur.execute("SHUTDOWN")
        except Exception:
            pass
        try:
            proc.wait(timeout=15)
        except subprocess.TimeoutExpired:
            proc.terminate()
            proc.wait(timeout=10)
        if proc.stdout:
            proc.stdout.close()
        shutil.rmtree(instance_dir, ignore_errors=True)
