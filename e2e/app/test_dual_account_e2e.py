"""APP-16: Isolated MySQL 8.4 migration rollback drill & live HTTP dual-account E2E.

Runs strictly against an isolated ephemeral MySQL 8.4 instance (managed via
backend/tests/conftest.py logic) and a real localhost uvicorn FastAPI server.
External auth channels (WeChat / Apple / SMTP) remain strictly fail-closed.

Usage:
    cd backend && uv run python -B -X utf8 ../e2e/app/test_dual_account_e2e.py
    Add --mysql-docker to use a fresh loopback-only mysql:8.4 container.
    Append --dart local or --dart docker for HTTP gateways, and --queue
    to also exercise the Flutter queue with a real interrupted response.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import socket
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Iterator

import httpx
import pymysql
import uvicorn
from alembic import command
from alembic.config import Config
from sqlalchemy import text

REPO_ROOT = Path(__file__).resolve().parents[2]
BACKEND_DIR = REPO_ROOT / "backend"
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from app.config import Settings
from app.main import create_app

APP_DB = "mochi_app16_isolated"
APP_USER = "mochi_app16"
APP_PASS = "App16IsolatedPass#2026"
SHANGHAI_TZ = timezone(timedelta(hours=8))

EXPECTED_TABLES = {
    "accounts",
    "account_credentials",
    "external_identities",
    "account_consents",
    "account_sessions",
    "account_wardrobes",
    "account_rewards",
    "account_deletion_requests",
    "one_time_auth_tokens",
    "wechat_login_challenges",
    "idempotency_records",
    "workouts",
    "sleep_sessions",
    "journals",
}


def _find_free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", 0))
        return int(s.getsockname()[1])


def _find_mysqld() -> Path:
    for candidate in (
        shutil.which("mysqld"),
        r"E:\softWare\MySQL\mysql-8.4.9-winx64\bin\mysqld.exe",
    ):
        if candidate and Path(candidate).is_file():
            return Path(candidate)
    raise RuntimeError("MySQL 8.4 mysqld binary not found.")


def _wait_mysql(port: int, proc: subprocess.Popen[str]) -> str:
    deadline = time.monotonic() + 45.0
    last_err: Exception | None = None
    while time.monotonic() < deadline:
        if proc.poll() is not None:
            raise RuntimeError(f"mysqld exited early: {proc.returncode}")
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
                    cur.execute("SELECT VERSION()")
                    return str(cur.fetchone()[0])
        except Exception as exc:
            last_err = exc
            time.sleep(0.25)
    raise RuntimeError(f"Timed out waiting for MySQL 8.4: {last_err}")


def _list_tables(port: int) -> set[str]:
    with pymysql.connect(
        host="127.0.0.1",
        port=port,
        user=APP_USER,
        password=APP_PASS,
        database=APP_DB,
        autocommit=True,
    ) as conn:
        with conn.cursor() as cur:
            cur.execute("SHOW TABLES")
            return {str(row[0]) for row in cur.fetchall()}


def _run_migration_rollback_drill(dsn: str, mysql_port: int) -> dict[str, Any]:
    prev_db_url = os.environ.get("MOCHI_DATABASE_URL")
    os.environ["MOCHI_DATABASE_URL"] = dsn
    try:
        alembic_cfg = Config(str(BACKEND_DIR / "alembic.ini"))
        alembic_cfg.set_main_option("script_location", str(BACKEND_DIR / "alembic"))

        # 1. Fresh upgrade head
        command.upgrade(alembic_cfg, "head")
        tables_after_up = _list_tables(mysql_port)
        missing = sorted(EXPECTED_TABLES - tables_after_up)
        assert not missing, f"Missing migrated tables: {missing}"

        # 2. Full rollback to base
        command.downgrade(alembic_cfg, "base")
        tables_after_down = _list_tables(mysql_port) - {"alembic_version"}
        assert not tables_after_down, f"Tables lingered after downgrade base: {sorted(tables_after_down)}"

        # 3. Clean re-upgrade head
        command.upgrade(alembic_cfg, "head")
        tables_after_reup = _list_tables(mysql_port)
        assert EXPECTED_TABLES.issubset(tables_after_reup), "Re-upgrade missing tables"

        return {
            "case": "MIGRATION_ROLLBACK_DRILL",
            "ok": True,
            "tables_after_upgrade": len(tables_after_up - {"alembic_version"}),
            "tables_after_downgrade_base": len(tables_after_down),
            "tables_after_reupgrade": len(tables_after_reup - {"alembic_version"}),
        }
    finally:
        if prev_db_url is None:
            os.environ.pop("MOCHI_DATABASE_URL", None)
        else:
            os.environ["MOCHI_DATABASE_URL"] = prev_db_url


def _bjt_ms(y: int, m: int, d: int, hh: int, mm: int = 0) -> int:
    dt = datetime(y, m, d, hh, mm, tzinfo=SHANGHAI_TZ).astimezone(timezone.utc)
    return int(dt.timestamp() * 1000)


def _run_e2e_scenarios(base_url: str, now_ms: int, *, load_probe: bool = False) -> list[dict[str, Any]]:
    report: list[dict[str, Any]] = []
    # Fixed Beijing clock: 2026-12-24 10:00:00+08:00
    today = "2026-12-24"
    yesterday = "2026-12-23"
    day_m2 = "2026-12-22"

    def hdr(tok: str) -> dict[str, str]:
        return {"Authorization": f"Bearer {tok}"}

    with httpx.Client(base_url=base_url, timeout=10.0, trust_env=False) as client:
        # E2E-01: Probes & fail-closed external auth channels
        assert client.get("/healthz").status_code == 200
        r_ready = client.get("/readyz")
        assert r_ready.status_code == 200 and r_ready.json()["database"] == "ok"
        r_wx = client.post(
            "/api/v1/auth/wechat/challenges",
            json={"requestId": "e2e-wx-challenge-0001", "deviceBindingHash": "a" * 64},
        )
        assert r_wx.status_code == 503 and r_wx.json()["error"]["code"] == "AUTH_CHANNEL_DISABLED", r_wx.text
        r_apple = client.post(
            "/api/v1/auth/apple/exchange",
            json={
                "identityToken": "fake.identity.token.placeholder",
                "nonce": "n" * 32,
                "acceptedPolicyVersion": "draft-v0.1-isolated",
            },
        )
        assert r_apple.status_code == 503 and r_apple.json()["error"]["code"] == "AUTH_CHANNEL_DISABLED", r_apple.text
        report.append({"case": "E2E-01_probes_and_fail_closed_channels", "ok": True})

        # E2E-02: Dual-account registration (saveEnabled defaults to false)
        reg_a = client.post(
            "/api/v1/auth/password/register",
            json={
                "requestId": "e2e-reg-alice-0001",
                "username": "e2e_alice",
                "password": "AlicePassword#2026",
                "acceptedPolicyVersion": "draft-v0.1-isolated",
            },
        )
        assert reg_a.status_code == 201, reg_a.status_code
        a = reg_a.json()
        assert a["consent"]["saveEnabled"] is False
        assert a["wardrobe"]["trophy"]["unlocked"] is False
        assert len(a["wardrobe"]["unlockedOutfits"]) == 5
        tok_a = a["sessionToken"]
        cv_a = a["consent"]["consentVersion"]

        reg_b = client.post(
            "/api/v1/auth/password/register",
            json={
                "requestId": "e2e-reg-bob-000001",
                "username": "e2e_bob",
                "password": "BobPassword#2026",
                "acceptedPolicyVersion": "draft-v0.1-isolated",
            },
        )
        assert reg_b.status_code == 201, reg_b.status_code
        b = reg_b.json()
        assert b["consent"]["saveEnabled"] is False
        tok_b = b["sessionToken"]
        cv_b = b["consent"]["consentVersion"]
        assert a["accountId"] != b["accountId"]
        report.append({"case": "E2E-02_dual_account_register_defaults", "ok": True})

        # E2E-03: saveEnabled=false blocks normal writes; wardrobe stays independent
        r_block_wk = client.post(
            "/api/v1/workouts",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-wk-blocked-001",
                "workoutId": "wk-blocked-1",
                "type": "walk",
                "startAtMs": _bjt_ms(2026, 12, 24, 7, 0),
                "endedAtMs": _bjt_ms(2026, 12, 24, 7, 6),
                "totalSec": 600,
                "seconds": 360,
                "endReason": "early_stop",
                "consentVersion": cv_a,
                "sourceEntry": "normal",
            },
        )
        assert r_block_wk.status_code == 403 and r_block_wk.json()["error"]["code"] == "CONSENT_DISABLED"

        r_equip_ok = client.put(
            "/api/v1/me/wardrobe/equipped",
            headers=hdr(tok_a),
            json={"requestId": "e2e-equip-ok-00001", "outfitId": "aurora_phones"},
        )
        assert r_equip_ok.status_code == 200 and r_equip_ok.json()["equippedOutfit"] == "aurora_phones"

        r_equip_locked = client.put(
            "/api/v1/me/wardrobe/equipped",
            headers=hdr(tok_a),
            json={"requestId": "e2e-equip-lock-001", "outfitId": "star_trophy"},
        )
        assert r_equip_locked.status_code == 403 and r_equip_locked.json()["error"]["code"] == "ITEM_NOT_OWNED"
        report.append({"case": "E2E-03_consent_gate_and_independent_wardrobe", "ok": True})

        # E2E-04: Enable save consent for A & B; verify A03 single-result quota
        c_a = client.put(
            "/api/v1/me/consent",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-consent-a-on-1",
                "saveEnabled": True,
                "policyVersion": "draft-v0.1-isolated",
                "expectedConsentVersion": cv_a,
            },
        )
        assert c_a.status_code == 200, c_a.text
        cv_a = c_a.json()["consentVersion"]

        c_b = client.put(
            "/api/v1/me/consent",
            headers=hdr(tok_b),
            json={
                "requestId": "e2e-consent-b-on-1",
                "saveEnabled": True,
                "policyVersion": "draft-v0.1-isolated",
                "expectedConsentVersion": cv_b,
            },
        )
        assert c_b.status_code == 200, c_b.text
        cv_b = c_b.json()["consentVersion"]

        r_a03_1 = client.post(
            "/api/v1/workouts",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-a03-first-0001",
                "workoutId": "wk-a03-1",
                "type": "walk",
                "startAtMs": _bjt_ms(2026, 12, 24, 7, 10),
                "endedAtMs": _bjt_ms(2026, 12, 24, 7, 16),
                "totalSec": 600,
                "seconds": 360,
                "endReason": "early_stop",
                "consentVersion": cv_a,
                "sourceEntry": "a03_result_exception",
            },
        )
        assert r_a03_1.status_code == 200 and r_a03_1.json()["newlyGrantedTrophy"] is True, r_a03_1.text

        r_a03_2 = client.post(
            "/api/v1/workouts",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-a03-second-002",
                "workoutId": "wk-a03-2",
                "type": "walk",
                "startAtMs": _bjt_ms(2026, 12, 24, 7, 20),
                "endedAtMs": _bjt_ms(2026, 12, 24, 7, 26),
                "totalSec": 600,
                "seconds": 360,
                "endReason": "early_stop",
                "consentVersion": cv_a,
                "sourceEntry": "a03_result_exception",
            },
        )
        assert r_a03_2.status_code == 403 and r_a03_2.json()["error"]["code"] == "CONSENT_DISABLED"
        report.append({"case": "E2E-04_a03_single_quota_and_trophy_once", "ok": True})

        # E2E-05: Trophy never auto-equipped; idempotency replay; delete keeps trophy & tombstone blocks resurrection
        me_a = client.get("/api/v1/me", headers=hdr(tok_a)).json()
        assert me_a["wardrobe"]["trophy"]["unlocked"] is True
        assert me_a["wardrobe"]["equippedOutfit"] == "aurora_phones"

        r_replay = client.post(
            "/api/v1/workouts",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-a03-first-0001",
                "workoutId": "wk-a03-1",
                "type": "walk",
                "startAtMs": _bjt_ms(2026, 12, 24, 7, 10),
                "endedAtMs": _bjt_ms(2026, 12, 24, 7, 16),
                "totalSec": 600,
                "seconds": 360,
                "endReason": "early_stop",
                "consentVersion": cv_a,
                "sourceEntry": "a03_result_exception",
            },
        )
        assert r_replay.status_code == 200 and r_replay.json()["recordId"] == "wk-a03-1"

        r_short = client.post(
            "/api/v1/workouts",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-wk-short-00001",
                "workoutId": "wk-short-1",
                "type": "walk",
                "startAtMs": _bjt_ms(2026, 12, 24, 7, 30),
                "endedAtMs": _bjt_ms(2026, 12, 24, 7, 34),
                "totalSec": 600,
                "seconds": 299,
                "endReason": "early_stop",
                "consentVersion": cv_a,
                "sourceEntry": "normal",
            },
        )
        assert r_short.status_code == 422 and r_short.json()["error"]["code"] == "QUALIFICATION_NOT_MET"

        r_del_a = client.request(
            "DELETE",
            "/api/v1/workouts/wk-a03-1",
            headers=hdr(tok_a),
            json={"requestId": "e2e-del-wk-0000001"},
        )
        assert r_del_a.status_code == 200 and r_del_a.json()["deleted"] is True

        # Tombstone must beat replay
        r_resurrect = client.post(
            "/api/v1/workouts",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-a03-first-0001",
                "workoutId": "wk-a03-1",
                "type": "walk",
                "startAtMs": _bjt_ms(2026, 12, 24, 7, 10),
                "endedAtMs": _bjt_ms(2026, 12, 24, 7, 16),
                "totalSec": 600,
                "seconds": 360,
                "endReason": "early_stop",
                "consentVersion": cv_a,
                "sourceEntry": "a03_result_exception",
            },
        )
        assert r_resurrect.status_code == 409 and r_resurrect.json()["error"]["code"] == "RECORD_ALREADY_DELETED"
        assert client.get("/api/v1/me", headers=hdr(tok_a)).json()["wardrobe"]["trophy"]["unlocked"] is True
        report.append({"case": "E2E-05_idempotency_tombstone_trophy_retained", "ok": True})

        # E2E-06: Nightly review window [D-1 18:00, D 04:00)
        assert client.post(
            "/api/v1/workouts",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-stretch-in-001",
                "workoutId": "wk-str-in",
                "type": "stretch",
                "startAtMs": _bjt_ms(2026, 12, 23, 21, 0),
                "endedAtMs": _bjt_ms(2026, 12, 23, 21, 10),
                "totalSec": 600,
                "seconds": 420,
                "endReason": "early_stop",
                "consentVersion": cv_a,
                "sourceEntry": "normal",
            },
        ).status_code == 200
        # Non-stretch walk inside window MUST be excluded from nightStretchSeconds
        assert client.post(
            "/api/v1/workouts",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-walk-in-000001",
                "workoutId": "wk-wlk-in",
                "type": "walk",
                "startAtMs": _bjt_ms(2026, 12, 23, 20, 0),
                "endedAtMs": _bjt_ms(2026, 12, 23, 20, 10),
                "totalSec": 600,
                "seconds": 360,
                "endReason": "early_stop",
                "consentVersion": cv_a,
                "sourceEntry": "normal",
            },
        ).status_code == 200
        assert client.post(
            "/api/v1/sessions",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-sleep-in-00001",
                "sessionId": "slp-in-1",
                "trackId": "rain_purr_v1",
                "startAtMs": _bjt_ms(2026, 12, 23, 23, 0),
                "endedAtMs": _bjt_ms(2026, 12, 23, 23, 30),
                "totalSec": 1800,
                "seconds": 1800,
                "interrupted": False,
                "endReason": "timer_ended",
                "consentVersion": cv_a,
            },
        ).status_code == 200
        summary_a = client.get(f"/api/v1/home/summary?day={today}", headers=hdr(tok_a)).json()
        assert summary_a["nightStretchSeconds"] == 420
        assert summary_a["nightSleepSeconds"] == 1800
        assert summary_a["todayWorkoutCount"] == 0
        if load_probe:
            from recovery_drill import benchmark
            report.append(benchmark(client, today, hdr(tok_a), summary_a))
        report.append({"case": "E2E-06_nightly_review_window_accuracy", "ok": True})

        # E2E-07: Morning journals (preserve times, clearTimes, >16h, conflicts, move, delete with saveEnabled=false)
        bed_ms = _bjt_ms(2026, 12, 23, 23, 0)
        wake_ms = _bjt_ms(2026, 12, 24, 7, 0)
        j1 = client.put(
            f"/api/v1/journals/{today}",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-j1-create-0001",
                "mood": "good",
                "bedAtMs": bed_ms,
                "wakeAtMs": wake_ms,
                "clearTimes": False,
                "expectedVersion": 0,
                "consentVersion": cv_a,
            },
        )
        assert j1.status_code == 200 and j1.json()["bedDurationMin"] == 480
        j1_id = j1.json()["journalId"]

        # Mood-only update omits times -> preserves 480m
        j1_v2 = client.put(
            f"/api/v1/journals/{today}",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-j1-mood-000001",
                "mood": "poor",
                "clearTimes": False,
                "expectedVersion": 1,
                "consentVersion": cv_a,
            },
        )
        assert j1_v2.status_code == 200 and j1_v2.json()["bedDurationMin"] == 480 and j1_v2.json()["version"] == 2

        # Stale version conflict returns details.current
        j1_conflict = client.put(
            f"/api/v1/journals/{today}",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-j1-stale-00001",
                "mood": "fine",
                "clearTimes": False,
                "expectedVersion": 1,
                "consentVersion": cv_a,
            },
        )
        assert j1_conflict.status_code == 409
        assert j1_conflict.json()["error"]["code"] == "VERSION_CONFLICT"
        assert j1_conflict.json()["error"]["details"]["current"]["version"] == 2

        # >16h allowed (Q04: no server hard cap)
        j2 = client.put(
            f"/api/v1/journals/{yesterday}",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-j2-long-000001",
                "mood": "good",
                "bedAtMs": _bjt_ms(2026, 12, 22, 13, 0),
                "wakeAtMs": _bjt_ms(2026, 12, 23, 7, 0),
                "clearTimes": False,
                "expectedVersion": 0,
                "consentVersion": cv_a,
            },
        )
        assert j2.status_code == 200 and j2.json()["bedDurationMin"] == 1080
        j2_id = j2.json()["journalId"]

        # Move to occupied day rejected without overwriting
        mv_occ = client.post(
            f"/api/v1/journals/{j1_id}/move",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-mv-occupied-01",
                "fromWakeDay": today,
                "toWakeDay": yesterday,
                "expectedVersion": 2,
                "clearTimes": True,
                "consentVersion": cv_a,
            },
        )
        assert mv_occ.status_code == 409 and mv_occ.json()["error"]["code"] == "TARGET_DAY_OCCUPIED"

        # Move retaining mismatched wakeAtMs day rejected (400)
        mv_mismatch = client.post(
            f"/api/v1/journals/{j1_id}/move",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-mv-bad-time-01",
                "fromWakeDay": today,
                "toWakeDay": day_m2,
                "expectedVersion": 2,
                "clearTimes": False,
                "consentVersion": cv_a,
            },
        )
        assert mv_mismatch.status_code == 400

        # Move with explicit clearTimes=true succeeds atomically
        mv_ok = client.post(
            f"/api/v1/journals/{j1_id}/move",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-mv-ok-00000001",
                "fromWakeDay": today,
                "toWakeDay": day_m2,
                "expectedVersion": 2,
                "clearTimes": True,
                "consentVersion": cv_a,
            },
        )
        assert mv_ok.status_code == 200 and mv_ok.json()["wakeDay"] == day_m2 and mv_ok.json()["bedDurationMin"] is None
        report.append({"case": "E2E-07_journals_lifecycle_conflicts_move", "ok": True})

        # E2E-08: Strict cross-account isolation (Bob cannot see/modify/delete Alice's data)
        bob_hist = client.get("/api/v1/records/history?category=workouts", headers=hdr(tok_b)).json()
        assert bob_hist["items"] == []
        bob_del_wk = client.request(
            "DELETE",
            "/api/v1/workouts/wk-str-in",
            headers=hdr(tok_b),
            json={"requestId": "e2e-bob-del-a-wk01"},
        )
        assert bob_del_wk.status_code == 404
        bob_del_j = client.request(
            "DELETE",
            f"/api/v1/journals/{j2_id}",
            headers=hdr(tok_b),
            json={"requestId": "e2e-bob-del-a-j001", "expectedVersion": 1},
        )
        assert bob_del_j.status_code == 404
        bob_mv_j = client.post(
            f"/api/v1/journals/{j2_id}/move",
            headers=hdr(tok_b),
            json={
                "requestId": "e2e-bob-mv-a-j0001",
                "fromWakeDay": yesterday,
                "toWakeDay": today,
                "expectedVersion": 1,
                "clearTimes": True,
                "consentVersion": cv_b,
            },
        )
        assert bob_mv_j.status_code == 404
        report.append({"case": "E2E-08_cross_account_isolation", "ok": True})

        # Revoke Alice's consent -> DELETE historical journal must STILL work!
        rev_a = client.put(
            "/api/v1/me/consent",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-consent-a-off1",
                "saveEnabled": False,
                "policyVersion": "draft-v0.1-isolated",
                "expectedConsentVersion": cv_a,
            },
        )
        assert rev_a.status_code == 200 and rev_a.json()["saveEnabled"] is False
        del_j2 = client.request(
            "DELETE",
            f"/api/v1/journals/{j2_id}",
            headers=hdr(tok_a),
            json={"requestId": "e2e-del-j2-noconsent", "expectedVersion": 1},
        )
        assert del_j2.status_code == 200 and del_j2.json()["deleted"] is True

        # E2E-09: Alice account deletion (wrong confirm rejected, exact DELETE revokes session, Bob unaffected)
        bad_del = client.post(
            "/api/v1/account/deletion-requests",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-del-bad-000001",
                "confirmText": "NO",
                "policyVersion": "draft-v0.1-isolated",
            },
        )
        assert bad_del.status_code == 400
        # Exercise validation with an actual sensitive field in this request.
        sentinel = "isolated-private-canary"
        invalid = client.post(
            "/api/v1/auth/password/register",
            json={"password": sentinel, "username": "!!"},
        )
        assert invalid.status_code == 400 and invalid.json()["error"]["code"] == "VALIDATION_ERROR"
        assert sentinel not in invalid.text and tok_a not in bad_del.text

        ok_del = client.post(
            "/api/v1/account/deletion-requests",
            headers=hdr(tok_a),
            json={
                "requestId": "e2e-del-ok-0000001",
                "confirmText": "DELETE",
                "policyVersion": "draft-v0.1-isolated",
            },
        )
        assert ok_del.status_code == 202, ok_del.status_code
        del_id = ok_del.json()["deletionRequestId"]
        status_tok = ok_del.json()["statusToken"]

        # Alice's session MUST be immediately invalidated
        assert client.get("/api/v1/me", headers=hdr(tok_a)).status_code == 401

        # Scoped statusToken reads status cleanly
        poll = client.get(
            f"/api/v1/account/deletion-requests/{del_id}",
            headers=hdr(status_tok),
        )
        assert poll.status_code == 200 and poll.json()["status"] == "pending"

        # Bob stays completely unaffected
        assert client.get("/api/v1/me", headers=hdr(tok_b)).status_code == 200
        report.append({"case": "E2E-09_account_deletion_and_session_revocation", "ok": True})
        report.append({"case": "E2E-10_no_secret_echo_in_errors", "ok": True})

        # A consent withdrawal may be retried before the first response arrives.
        # All retries must return the committed snapshot, never a stale version.
        withdrawal = {
            "requestId": "e2e-consent-b-off-1",
            "saveEnabled": False,
            "policyVersion": "draft-v0.1-isolated",
            "expectedConsentVersion": cv_b,
        }
        start = threading.Barrier(4, timeout=10)

        def withdraw() -> httpx.Response:
            start.wait()
            return client.put("/api/v1/me/consent", headers=hdr(tok_b), json=withdrawal)

        with ThreadPoolExecutor(max_workers=start.parties) as pool:
            attempts = [pool.submit(withdraw) for _ in range(start.parties)]
            replies = [attempt.result() for attempt in attempts]
        assert all(r.status_code == 200 for r in replies), [r.status_code for r in replies]
        saved = replies[0].json()
        assert saved["saveEnabled"] is False and saved["consentVersion"] == cv_b + 1
        assert all(r.json() == saved for r in replies)
        conflict = client.put(
            "/api/v1/me/consent", headers=hdr(tok_b), json={**withdrawal, "saveEnabled": True},
        )
        assert conflict.status_code == 409 and conflict.json()["error"]["code"] == "IDEMPOTENCY_CONFLICT"
        assert client.get("/api/v1/me", headers=hdr(tok_b)).json()["consent"] == saved
        report.append({"case": "E2E-11_concurrent_consent_withdrawal", "ok": True})

    return report


def _run_gateway_client(mode: str, port: int) -> list[dict[str, Any]]:
    # Only ever connect to the isolated server just created by this process.
    script = "e2e/app/live_gateways.dart"
    if mode == "docker":
        cmd = [
            "docker", "run", "--rm", "--pull=never",
            "-v", f"{REPO_ROOT / 'frontend' / 'lib'}:/repo/frontend/lib:ro",
            "-v", f"{REPO_ROOT / 'e2e' / 'app'}:/repo/e2e/app:ro",
            "-w", "/repo", "mochi-flutter-builder:3.50.3",
            "dart", script, "host.docker.internal", str(port),
        ]
    else:
        cmd = ["dart", script, "127.0.0.1", str(port)]
    proc = subprocess.run(cmd, cwd=REPO_ROOT, text=True, stdout=subprocess.PIPE,
                          encoding="utf-8", timeout=120, check=True)
    cases = json.loads(proc.stdout)
    expected = [
        "DART-account", "DART-activity", "DART-journal", "DART-revocation",
        "DART-password-revocation",
    ]
    if cases != expected:
        raise RuntimeError("Dart client returned an incomplete result")
    return [{"case": case, "ok": True} for case in cases]


def _stage_flutter_manifest(frontend: Path, stage: Path, mode: str) -> None:
    shutil.copyfile(frontend / "pubspec.yaml", stage / "pubspec.yaml")
    lock = (frontend / "pubspec.lock").read_bytes()
    # Pub treats the mirror and pub.dev as distinct package sources. Keep
    # all locked versions and digests, changing only the temporary SDK input.
    hosted_url = os.environ.get("PUB_HOSTED_URL", "https://pub.dev").rstrip("/")
    if mode == "local" and hosted_url == "https://pub.dev":
        lock = lock.replace(b'url: "https://pub.flutter-io.cn"', b'url: "https://pub.dev"')
    (stage / "pubspec.lock").write_bytes(lock)


def _run_flutter_queue(mode: str, port: int) -> dict[str, Any]:
    # Stage outside the source tree: this script never enters a normal App build.
    frontend = REPO_ROOT / "frontend"
    with tempfile.TemporaryDirectory(prefix="mochi_queue_") as work:
        stage = Path(work)
        _stage_flutter_manifest(frontend, stage, mode)
        for name in ("lib", "assets"):
            shutil.copytree(frontend / name, stage / name)
        (stage / "test").mkdir()
        script = "test/live_queue_test.dart"
        shutil.copyfile(Path(__file__).with_name("live_queue_test.dart"), stage / script)
        host = "host.docker.internal" if mode == "docker" else "127.0.0.1"
        endpoint = f"--dart-define=MOCHI_API_BASE_URL=http://{host}:{port}"
        if mode == "docker":
            commands = [[
                "docker", "run", "--rm", "--pull=never",
                "-v", f"{stage}:/src:ro", "-v", "mochi_swarm_pub:/root/.pub-cache",
                "-w", "/workspace", "mochi-flutter-builder:3.50.3", "sh", "-ec",
                "cp -r /src/. . && flutter pub get --offline --enforce-lockfile && "
                f"flutter test --no-pub --reporter expanded {endpoint} {script}",
            ]]
        else:
            commands = [
                ["flutter", "pub", "get", "--enforce-lockfile"],
                ["flutter", "test", "--no-pub", "--reporter", "expanded", endpoint, script],
            ]
        for cmd in commands:
            subprocess.run(cmd, cwd=stage, timeout=360, stdout=sys.stderr, check=True)
    return {"case": "FLUTTER-queue-restart", "ok": True}


@contextmanager
def _local_mysql() -> Iterator[tuple[int, str]]:
    mysqld = _find_mysqld()
    tmpdir = Path(tempfile.mkdtemp(prefix="mochi_app16_mysql_"))
    datadir = tmpdir / "data"
    datadir.mkdir(parents=True, exist_ok=True)
    mysql_port = _find_free_port()

    proc = None
    try:
        init_res = subprocess.run(
            [str(mysqld), "--no-defaults", "--initialize-insecure", f"--datadir={datadir}", "--console"],
            capture_output=True,
            text=True,
            check=False,
        )
        if init_res.returncode != 0:
            raise RuntimeError(f"mysqld init failed: {init_res.stdout}\n{init_res.stderr}")

        init_sql = tmpdir / "init.sql"
        init_sql.write_text(
            "CREATE USER IF NOT EXISTS 'root'@'127.0.0.1' IDENTIFIED BY '';\n"
            "GRANT ALL PRIVILEGES ON *.* TO 'root'@'127.0.0.1' WITH GRANT OPTION;\n"
            "FLUSH PRIVILEGES;\n",
            encoding="utf-8",
        )
        proc = subprocess.Popen(
            [
                str(mysqld),
                "--no-defaults",
                f"--datadir={datadir}",
                f"--port={mysql_port}",
                "--bind-address=127.0.0.1",
                f"--init-file={init_sql}",
                "--mysqlx=OFF",
                "--skip-name-resolve",
                "--innodb-buffer-pool-size=64M",
                "--max-connections=40",
                "--console",
            ],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
        )
        mysql_version = _wait_mysql(mysql_port, proc)

        with pymysql.connect(
            host="127.0.0.1",
            port=mysql_port,
            user="root",
            password="",
            autocommit=True,
        ) as conn:
            with conn.cursor() as cur:
                cur.execute(
                    f"CREATE DATABASE `{APP_DB}` CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci"
                )
                cur.execute(
                    f"CREATE USER '{APP_USER}'@'127.0.0.1' IDENTIFIED BY '{APP_PASS}'"
                )
                cur.execute(
                    f"GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, DROP, INDEX, REFERENCES "
                    f"ON `{APP_DB}`.* TO '{APP_USER}'@'127.0.0.1'"
                )
                cur.execute("FLUSH PRIVILEGES")

        yield mysql_port, mysql_version
    finally:
        if proc is not None:
            try:
                with pymysql.connect(
                    host="127.0.0.1",
                    port=mysql_port,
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
        shutil.rmtree(tmpdir, ignore_errors=True)


@contextmanager
def _docker_mysql() -> Iterator[tuple[int, str, str]]:
    """Only use the new container's random loopback port. Never take a caller-supplied DSN."""
    container_id = subprocess.check_output(
        [
            "docker", "run", "--detach", "--rm", "--pull=never",
            "--publish", "127.0.0.1::3306",
            "-e", "MYSQL_RANDOM_ROOT_PASSWORD=yes",
            "-e", f"MYSQL_DATABASE={APP_DB}", "-e", f"MYSQL_USER={APP_USER}",
            "-e", f"MYSQL_PASSWORD={APP_PASS}", "mysql:8.4",
        ],
        text=True,
    ).strip()
    try:
        address = subprocess.check_output(
            ["docker", "port", container_id, "3306/tcp"], text=True, timeout=15,
        ).strip()
        host, _, port_text = address.rpartition(":")
        if host != "127.0.0.1" or not port_text.isdecimal():
            raise RuntimeError("Expected one loopback-only MySQL port")
        port = int(port_text)
        deadline = time.monotonic() + 90
        while True:
            try:
                with pymysql.connect(
                    host=host, port=port, user=APP_USER, password=APP_PASS,
                    database=APP_DB, connect_timeout=2, read_timeout=5,
                ) as conn, conn.cursor() as cur:
                    cur.execute("SELECT VERSION()")
                    version = str(cur.fetchone()[0])
                break
            except pymysql.MySQLError:
                if time.monotonic() >= deadline:
                    raise RuntimeError("Timed out waiting for the isolated MySQL container") from None
                time.sleep(0.5)
        yield port, version, container_id
    finally:
        subprocess.run(
            ["docker", "rm", "--force", container_id],
            check=True, timeout=30, stdout=subprocess.DEVNULL,
        )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dart", choices=["local", "docker"],
                        help="Also exercise the production Dart HTTP gateways (local SDK or Docker Desktop)")
    parser.add_argument("--queue", action="store_true", help="Run Flutter queue regression with --dart")
    parser.add_argument("--mysql-docker", action="store_true",
                        help="Create a disposable MySQL 8.4 container using the local mysql:8.4 image")
    parser.add_argument("--operations", action="store_true",
                        help="Run a bounded load probe and restore a dump on a second disposable MySQL instance")
    args = parser.parse_args()
    if args.operations and not args.mysql_docker:
        parser.error("--operations requires --mysql-docker")
    if args.queue and not args.dart:
        parser.error("--queue requires --dart local or --dart docker")
    if not __debug__:
        raise RuntimeError("E2E checks require Python assertions enabled")
    database = _docker_mysql if args.mysql_docker else _local_mysql
    with database() as (port, version, *ids):
        if not version.startswith("8.4.") or _list_tables(port):
            raise RuntimeError("APP-16 requires a fresh, empty MySQL 8.4 database")
        _run_suite(args, port, version, ids[0] if ids else None)


def _run_suite(args: argparse.Namespace, mysql_port: int, mysql_version: str, source_id: str | None) -> None:
    api_port = _find_free_port()
    server = None
    server_thread = None
    try:
        dsn = f"mysql+pymysql://{APP_USER}:{APP_PASS}@127.0.0.1:{mysql_port}/{APP_DB}?charset=utf8mb4"
        drill_result = _run_migration_rollback_drill(dsn, mysql_port)

        fixed_now_ms = _bjt_ms(2026, 12, 24, 10, 0)
        settings = Settings(
            env="test",
            log_level="WARNING",
            database_url=dsn,
            auth_password_enabled=True,
            auth_wechat_enabled=False,
            auth_apple_enabled=False,
            email_delivery_enabled=False,
            argon2_time_cost=1,
            argon2_memory_cost_kib=8192,
            argon2_parallelism=1,
        )
        app = create_app(settings, now_fn=lambda: fixed_now_ms)
        config = uvicorn.Config(
            app=app,
            host="127.0.0.1",
            port=api_port,
            log_level="warning",
        )
        server = uvicorn.Server(config)
        server_thread = threading.Thread(target=server.run, daemon=True)
        server_thread.start()

        deadline = time.monotonic() + 15.0
        while not server.started and time.monotonic() < deadline:
            time.sleep(0.1)
        assert server.started, "uvicorn server failed to start"

        e2e_cases = _run_e2e_scenarios(f"http://127.0.0.1:{api_port}", fixed_now_ms, load_probe=args.operations)
        if args.dart:
            e2e_cases.extend(_run_gateway_client(args.dart, api_port))
        if args.queue:
            e2e_cases.append(_run_flutter_queue(args.dart, api_port))
        if args.operations:
            from recovery_drill import restore
            assert source_id and app.state.engine.pool.checkedout() == 0
            with _docker_mysql() as (other_port, _, target_id):
                e2e_cases.append(restore(source_id, target_id, mysql_port, other_port, APP_DB, APP_USER, APP_PASS))
        output = {
            "flutter_queue": args.dart if args.queue else "NOT_RUN",
            "dart_gateways": args.dart or "NOT_RUN",
            "suite": "APP-16 migration rollback drill + live dual-account HTTP E2E",
            "mysql_version": mysql_version,
            "all_ok": True,
            "total_cases": 1 + len(e2e_cases),
            "cases": [drill_result, *e2e_cases],
        }
        print(json.dumps(output, ensure_ascii=False, indent=2))
    finally:
        if server is not None:
            server.should_exit = True
        if server_thread is not None:
            server_thread.join(timeout=5.0)


if __name__ == "__main__":
    main()
