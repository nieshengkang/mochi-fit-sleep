"""Integration, boundary, and dual-connection MySQL 8.4 tests for APP-13 journals & review."""

from __future__ import annotations

import os
import subprocess
import sys
import threading
import uuid
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime, timezone
from pathlib import Path
from typing import Iterator

import pymysql
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import func, select
from sqlalchemy.exc import OperationalError

from app.auth_service import AuthConsentService
from app.config import Settings
from app.db import create_db_engine, create_session_factory
from app.errors import ApiError
from app.journal_service import JournalService
from app.main import create_app
from app.models import AccountReward, Journal
from app.ports import (
    UnconfiguredAppleIdentityTokenVerifier,
    UnconfiguredEmailSender,
    UnconfiguredWechatCodeVerifier,
)
from app.security import PasswordService
from app.time_utils import (
    SHANGHAI_TZ,
    average_bed_duration_minutes,
    bed_duration_minutes,
    is_within_recent_7_days,
    utc_now_ms,
)
from tests.conftest import IsolatedMySQLTarget

BACKEND_ROOT = Path(__file__).resolve().parents[1]
POLICY_VER = "draft-v0.1-isolated"


def _rid(prefix: str = "jreq") -> str:
    return f"{prefix}_{uuid.uuid4().hex}"


def _auth(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def _shanghai_ms(
    year: int, month: int, day: int, hour: int = 0, minute: int = 0, second: int = 0, ms: int = 0
) -> int:
    dt = datetime(year, month, day, hour, minute, second, ms * 1000, tzinfo=SHANGHAI_TZ)
    return int(round(dt.astimezone(timezone.utc).timestamp() * 1000))


def _alembic_env(isolated_mysql: IsolatedMySQLTarget) -> dict[str, str]:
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
    return env


def _run_alembic(isolated_mysql: IsolatedMySQLTarget, *args: str) -> None:
    proc = subprocess.run(
        [sys.executable, "-m", "alembic", *args],
        cwd=BACKEND_ROOT,
        env=_alembic_env(isolated_mysql),
        capture_output=True,
        text=True,
        check=False,
    )
    assert proc.returncode == 0, f"alembic {' '.join(args)} failed:\n{proc.stdout}\n{proc.stderr}"


def _make_settings(isolated_mysql: IsolatedMySQLTarget, **overrides: object) -> Settings:
    params: dict[str, object] = {
        "env": "test",
        "db_host": isolated_mysql.host,
        "db_port": isolated_mysql.port,
        "db_user": isolated_mysql.app_user,
        "db_password": isolated_mysql.app_password,
        "db_name": isolated_mysql.app_db,
        "db_pool_size": 4,
        "db_max_overflow": 4,
        "auth_password_enabled": True,
        "current_policy_version": POLICY_VER,
        "argon2_time_cost": 1,
        "argon2_memory_cost_kib": 8192,
        "argon2_parallelism": 1,
    }
    params.update(overrides)
    return Settings(**params)


@pytest.fixture()
def migrated_mysql(isolated_mysql: IsolatedMySQLTarget) -> Iterator[IsolatedMySQLTarget]:
    _run_alembic(isolated_mysql, "upgrade", "head")
    yield isolated_mysql
    _run_alembic(isolated_mysql, "downgrade", "base")


def _register_and_enable(
    client: TestClient, username: str, *, enable_save: bool = True
) -> tuple[str, str, int]:
    reg = client.post(
        "/api/v1/auth/password/register",
        json={
            "requestId": _rid("reg"),
            "username": username,
            "password": "JournalPass#2026",
            "acceptedPolicyVersion": POLICY_VER,
        },
    )
    assert reg.status_code == 201, reg.text
    body = reg.json()
    token = body["sessionToken"]
    account_id = body["accountId"]
    cv = body["consent"]["consentVersion"]
    if enable_save:
        upd = client.put(
            "/api/v1/me/consent",
            headers=_auth(token),
            json={
                "requestId": _rid("cns"),
                "saveEnabled": True,
                "policyVersion": POLICY_VER,
                "expectedConsentVersion": cv,
            },
        )
        assert upd.status_code == 200, upd.text
        cv = upd.json()["consentVersion"]
    return token, account_id, cv


def test_alembic_0003_roundtrip_collations_check_and_active_unique(
    isolated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify 0001->0002->0003(head)->0002(-1)->0003(head)->base, collations, CHECK, and generated unique key."""
    _run_alembic(isolated_mysql, "upgrade", "0001_auth_consent_core")
    _run_alembic(isolated_mysql, "upgrade", "0002_workouts_sleep_sessions")
    _run_alembic(isolated_mysql, "upgrade", "head")

    with isolated_mysql.app_connect() as conn:
        with conn.cursor() as cur:
            cur.execute("SHOW TABLES")
            tables = {row[0] for row in cur.fetchall()}
            assert len(tables) == 15
            assert "journals" in tables

            cur.execute(
                """
                SELECT COLUMN_NAME, COLLATION_NAME
                FROM information_schema.COLUMNS
                WHERE TABLE_SCHEMA = %s AND TABLE_NAME = 'journals'
                  AND COLUMN_NAME IN ('account_id', 'journal_id', 'wake_day', 'active_wake_day')
                """,
                (isolated_mysql.app_db,),
            )
            collations = {r[0]: r[1] for r in cur.fetchall()}
            assert collations == {
                "account_id": "ascii_bin",
                "journal_id": "ascii_bin",
                "wake_day": "ascii_bin",
                "active_wake_day": "ascii_bin",
            }

            now_ms = utc_now_ms()
            cur.execute(
                "INSERT INTO accounts (account_id, status, created_at_ms, updated_at_ms) "
                "VALUES ('acc_j_chk', 'active', %s, %s)",
                (now_ms, now_ms),
            )
            # CHECK constraint: bed/wake must be both null or both set with wake > bed.
            for jid, bed, wake in (
                ("j_only_bed", 1000, None),
                ("j_only_wake", None, 2000),
                ("j_equal", 2000, 2000),
                ("j_invert", 3000, 2000),
            ):
                with pytest.raises(pymysql.err.OperationalError):
                    cur.execute(
                        "INSERT INTO journals "
                        "(account_id, journal_id, wake_day, mood, bed_at_ms, wake_at_ms, "
                        "version, consent_version, created_at_ms, updated_at_ms) "
                        "VALUES ('acc_j_chk', %s, '2026-12-21', 'good', %s, %s, 1, 1, %s, %s)",
                        (jid, bed, wake, now_ms, now_ms),
                    )

            # Active wake day unique constraint prevents duplicates, but allows recreate after delete.
            cur.execute(
                "INSERT INTO journals "
                "(account_id, journal_id, wake_day, mood, version, consent_version, created_at_ms, updated_at_ms) "
                "VALUES ('acc_j_chk', 'j_a1', '2026-12-21', 'good', 1, 1, %s, %s)",
                (now_ms, now_ms),
            )
            with pytest.raises(pymysql.err.IntegrityError):
                cur.execute(
                    "INSERT INTO journals "
                    "(account_id, journal_id, wake_day, mood, version, consent_version, created_at_ms, updated_at_ms) "
                    "VALUES ('acc_j_chk', 'j_a2', '2026-12-21', 'fine', 1, 1, %s, %s)",
                    (now_ms, now_ms),
                )
            cur.execute(
                "UPDATE journals SET deleted_at_ms = %s WHERE account_id = 'acc_j_chk' AND journal_id = 'j_a1'",
                (now_ms,),
            )
            cur.execute(
                "INSERT INTO journals "
                "(account_id, journal_id, wake_day, mood, version, consent_version, created_at_ms, updated_at_ms) "
                "VALUES ('acc_j_chk', 'j_a3', '2026-12-21', 'poor', 1, 1, %s, %s)",
                (now_ms, now_ms),
            )

    # Downgrade -1 must drop journals cleanly without MySQL 8.4 errno 1553.
    _run_alembic(isolated_mysql, "downgrade", "-1")
    with isolated_mysql.app_connect() as conn:
        with conn.cursor() as cur:
            cur.execute("SHOW TABLES")
            remaining = {row[0] for row in cur.fetchall()}
            assert "journals" not in remaining
            assert len(remaining) == 14

    _run_alembic(isolated_mysql, "upgrade", "head")
    _run_alembic(isolated_mysql, "downgrade", "base")


def test_pure_7day_window_and_d10_bed_duration_mean() -> None:
    """Verify Asia/Shanghai 7-day window and D10 mean (7:10 + 8:01 + None -> 455m = 7:35)."""
    now_ms = _shanghai_ms(2026, 12, 21, 9, 0, 0)
    assert is_within_recent_7_days(date(2026, 12, 21), now_ms) is True
    assert is_within_recent_7_days(date(2026, 12, 15), now_ms) is True
    assert is_within_recent_7_days(date(2026, 12, 14), now_ms) is False
    assert is_within_recent_7_days(date(2026, 12, 22), now_ms) is False

    # 7:10 = 430m, 8:01 = 481m, mood-only = None -> (430 + 481) // 2 = 455m (7:35).
    d1 = bed_duration_minutes(
        _shanghai_ms(2026, 12, 19, 23, 50), _shanghai_ms(2026, 12, 20, 7, 0)
    )
    d2 = bed_duration_minutes(
        _shanghai_ms(2026, 12, 20, 23, 0), _shanghai_ms(2026, 12, 21, 7, 1)
    )
    assert d1 == 430
    assert d2 == 481
    assert bed_duration_minutes(None, None) is None
    assert average_bed_duration_minutes([d1, d2, None]) == 455
    assert average_bed_duration_minutes([None, None]) is None
    assert average_bed_duration_minutes([d1]) == 430


def test_journal_rejects_non_ascii_day_keys_without_consuming_request(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    fixed_now = _shanghai_ms(2026, 12, 21, 9)
    with TestClient(create_app(_make_settings(migrated_mysql), now_fn=lambda: fixed_now)) as client:
        tok, _, cv = _register_and_enable(client, "j_day_keys")
        headers = _auth(tok)
        create = {"requestId": _rid(), "mood": "fine", "expectedVersion": 0, "consentVersion": cv}
        invalid = client.put("/api/v1/journals/2026-12-２１", headers=headers, json=create)
        assert invalid.status_code == 400, invalid.text
        assert invalid.json()["error"]["code"] == "VALIDATION_ERROR"
        created = client.put("/api/v1/journals/2026-12-21", headers=headers, json=create)
        assert created.status_code == 200, created.text
        move_url = f"/api/v1/journals/{created.json()['journalId']}/move"
        move = {
            "requestId": _rid(),
            "fromWakeDay": "2026-12-21",
            "toWakeDay": "2026-12-２０",
            "expectedVersion": 1,
            "consentVersion": cv,
        }
        invalid = client.post(move_url, headers=headers, json=move)
        assert invalid.status_code == 400, invalid.text
        assert invalid.json()["error"]["code"] == "VALIDATION_ERROR"
        move["toWakeDay"] = "2026-12-20"
        moved = client.post(move_url, headers=headers, json=move)
        assert moved.status_code == 200, moved.text
        assert moved.json()["version"] == 2
        history = client.get("/api/v1/records/history?category=journals", headers=headers)
        assert [item["wakeDay"] for item in history.json()["items"]] == ["2026-12-20"]


def test_d02_d03_d04_q04_upsert_times_clear_and_no_trophy(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify mood-only, preserve times on mood edit, clearTimes, >16h Q04, D04 errors, and 0 trophy."""
    fixed_now = _shanghai_ms(2026, 12, 21, 9, 0, 0)
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings, now_fn=lambda: fixed_now)) as client:
        tok, account_id, cv = _register_and_enable(client, "j_d02_user")

        # Spoofed accountId rejected by extra="forbid".
        spoof = client.put(
            "/api/v1/journals/2026-12-21",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "mood": "fine",
                "expectedVersion": 0,
                "consentVersion": cv,
                "accountId": "acc_spoof",
            },
        )
        assert spoof.status_code == 400

        # Out of 7-day window (D-7 and D+1) -> 400.
        for bad_day in ("2026-12-14", "2026-12-22", "2026-02-30"):
            resp = client.put(
                f"/api/v1/journals/{bad_day}",
                headers=_auth(tok),
                json={
                    "requestId": _rid(),
                    "mood": "fine",
                    "expectedVersion": 0,
                    "consentVersion": cv,
                },
            )
            assert resp.status_code == 400, bad_day

        # D02: mood-only record has null times and null bedDurationMin (never 0).
        r1 = client.put(
            "/api/v1/journals/2026-12-21",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "mood": "fine",
                "expectedVersion": 0,
                "consentVersion": cv,
            },
        )
        assert r1.status_code == 200, r1.text
        j1 = r1.json()
        jid = j1["journalId"]
        assert j1["version"] == 1
        assert j1["mood"] == "fine"
        assert j1["bedAtMs"] is None
        assert j1["wakeAtMs"] is None
        assert j1["bedDurationMin"] is None

        # D03: add 23:00 -> 07:10 (490 min).
        bed_ms = _shanghai_ms(2026, 12, 20, 23, 0)
        wake_ms = _shanghai_ms(2026, 12, 21, 7, 10)
        r2 = client.put(
            "/api/v1/journals/2026-12-21",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "mood": "good",
                "bedAtMs": bed_ms,
                "wakeAtMs": wake_ms,
                "expectedVersion": 1,
                "consentVersion": cv,
            },
        )
        assert r2.status_code == 200, r2.text
        assert r2.json()["journalId"] == jid
        assert r2.json()["version"] == 2
        assert r2.json()["bedDurationMin"] == 490

        # Mood-only update with omitted times preserves existing bedAtMs/wakeAtMs.
        r3 = client.put(
            "/api/v1/journals/2026-12-21",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "mood": "poor",
                "expectedVersion": 2,
                "consentVersion": cv,
            },
        )
        assert r3.status_code == 200
        assert r3.json()["version"] == 3
        assert r3.json()["mood"] == "poor"
        assert r3.json()["bedAtMs"] == bed_ms
        assert r3.json()["wakeAtMs"] == wake_ms

        # clearTimes=true with non-null time rejected.
        bad_clear = client.put(
            "/api/v1/journals/2026-12-21",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "mood": "poor",
                "bedAtMs": bed_ms,
                "clearTimes": True,
                "expectedVersion": 3,
                "consentVersion": cv,
            },
        )
        assert bad_clear.status_code == 400

        # D04: single-end, wake<=bed, wake>now+5m, wake date mismatch -> all 400.
        for bad_times in (
            {"bedAtMs": bed_ms},
            {"wakeAtMs": wake_ms},
            {"bedAtMs": wake_ms, "wakeAtMs": wake_ms},
            {"bedAtMs": wake_ms + 60_000, "wakeAtMs": wake_ms},
            {"bedAtMs": bed_ms, "wakeAtMs": fixed_now + 301_000},
            {"bedAtMs": _shanghai_ms(2026, 12, 19, 23, 0), "wakeAtMs": _shanghai_ms(2026, 12, 20, 7, 0)},
        ):
            r_bad = client.put(
                "/api/v1/journals/2026-12-21",
                headers=_auth(tok),
                json={
                    "requestId": _rid(),
                    "mood": "poor",
                    "expectedVersion": 3,
                    "consentVersion": cv,
                    **bad_times,
                },
            )
            assert r_bad.status_code == 400, bad_times

        # D03: clearTimes=true clears both endpoints, keeping mood and wakeDay.
        r4 = client.put(
            "/api/v1/journals/2026-12-21",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "mood": "fine",
                "clearTimes": True,
                "expectedVersion": 3,
                "consentVersion": cv,
            },
        )
        assert r4.status_code == 200
        assert r4.json()["bedAtMs"] is None
        assert r4.json()["wakeAtMs"] is None
        assert r4.json()["bedDurationMin"] is None
        assert r4.json()["version"] == 4

        # D04 + Q04: earliest 7-day wakeDay (2026-12-15) allows bedAtMs on 2026-12-14 (D-7) and >16h duration.
        q04_bed = _shanghai_ms(2026, 12, 14, 15, 0)
        q04_wake = _shanghai_ms(2026, 12, 15, 8, 30)  # 17h 30m = 1050 min
        r_q04 = client.put(
            "/api/v1/journals/2026-12-15",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "mood": "good",
                "bedAtMs": q04_bed,
                "wakeAtMs": q04_wake,
                "expectedVersion": 0,
                "consentVersion": cv,
            },
        )
        assert r_q04.status_code == 200, r_q04.text
        assert r_q04.json()["bedDurationMin"] == 1050

        # Journals must NEVER grant star_trophy.
        me = client.get("/api/v1/me", headers=_auth(tok)).json()
        assert me["wardrobe"]["trophy"]["unlocked"] is False
        engine = create_db_engine(settings)
        sf = create_session_factory(engine)
        try:
            with sf() as db:
                cnt = db.execute(
                    select(func.count(AccountReward.id)).where(
                        AccountReward.account_id == account_id
                    )
                ).scalar_one()
                assert int(cnt) == 0
        finally:
            engine.dispose()


def test_d01_d08_nightly_recap_today_journal_and_independent_delete(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify D01 [D-1 18:00, D 04:00) recap + D08 independent deletion of journal vs session."""
    fixed_now = _shanghai_ms(2026, 12, 21, 9, 0, 0)
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings, now_fn=lambda: fixed_now)) as client:
        tok, _, cv = _register_and_enable(client, "j_d01_user")

        def _post_w(wtype: str, total: int, sec: int, st: int, wid: str) -> None:
            r = client.post(
                "/api/v1/workouts",
                headers=_auth(tok),
                json={
                    "requestId": _rid("wrk"),
                    "workoutId": wid,
                    "type": wtype,
                    "startAtMs": st,
                    "endedAtMs": st + sec * 1000,
                    "totalSec": total,
                    "seconds": sec,
                    "endReason": "early_stop",
                    "consentVersion": cv,
                    "sourceEntry": "normal",
                },
            )
            assert r.status_code == 200, r.text

        # Window for 2026-12-21 is [2026-12-20 18:00:00.000, 2026-12-21 04:00:00.000).
        _post_w("stretch", 600, 300, _shanghai_ms(2026, 12, 20, 17, 59, 59, 999), "jw_out1")
        _post_w("stretch", 600, 350, _shanghai_ms(2026, 12, 20, 18, 0, 0, 0), "jw_in1")
        _post_w("stretch", 600, 350, _shanghai_ms(2026, 12, 21, 3, 59, 59, 999), "jw_in2")
        _post_w("stretch", 600, 300, _shanghai_ms(2026, 12, 21, 4, 0, 0, 0), "jw_out2")
        _post_w("walk", 600, 600, _shanghai_ms(2026, 12, 20, 21, 0, 0, 0), "jw_walk")

        # <300s rejected (never enters recap).
        short_s = client.post(
            "/api/v1/sessions",
            headers=_auth(tok),
            json={
                "requestId": _rid("slp"),
                "sessionId": "js_short",
                "trackId": "rain_purr_v1",
                "startAtMs": _shanghai_ms(2026, 12, 20, 22, 0),
                "endedAtMs": _shanghai_ms(2026, 12, 20, 22, 4, 59),
                "totalSec": 900,
                "seconds": 299,
                "interrupted": False,
                "endReason": "manual_stop",
                "consentVersion": cv,
            },
        )
        assert short_s.status_code == 422

        valid_s = client.post(
            "/api/v1/sessions",
            headers=_auth(tok),
            json={
                "requestId": _rid("slp"),
                "sessionId": "js_valid",
                "trackId": "rain_purr_v1",
                "startAtMs": _shanghai_ms(2026, 12, 20, 22, 30),
                "endedAtMs": _shanghai_ms(2026, 12, 20, 22, 40),
                "totalSec": 900,
                "seconds": 600,
                "interrupted": True,
                "endReason": "interrupted",
                "consentVersion": cv,
            },
        )
        assert valid_s.status_code == 200
        # Trophy was already unlocked by the first qualified workout (jw_out1) above.
        assert valid_s.json()["newlyGrantedTrophy"] is False

        j = client.put(
            "/api/v1/journals/2026-12-21",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "mood": "good",
                "expectedVersion": 0,
                "consentVersion": cv,
            },
        ).json()

        s1 = client.get("/api/v1/home/summary?day=2026-12-21", headers=_auth(tok)).json()
        assert s1["nightStretchSeconds"] == 700
        assert s1["nightSleepSeconds"] == 600
        assert s1["todayJournal"] == j

        # D08: delete journal first -> todayJournal becomes null while night facts remain.
        del_j = client.request(
            "DELETE",
            f"/api/v1/journals/{j['journalId']}",
            headers=_auth(tok),
            json={"requestId": _rid("dj"), "expectedVersion": 1},
        )
        assert del_j.status_code == 200
        s2 = client.get("/api/v1/home/summary?day=2026-12-21", headers=_auth(tok)).json()
        assert s2["todayJournal"] is None
        assert s2["nightStretchSeconds"] == 700
        assert s2["nightSleepSeconds"] == 600

        # Delete sleep session -> nightSleepSeconds becomes 0, trophy remains unlocked.
        client.request(
            "DELETE",
            "/api/v1/sessions/js_valid",
            headers=_auth(tok),
            json={"requestId": _rid("ds")},
        )
        s3 = client.get("/api/v1/home/summary?day=2026-12-21", headers=_auth(tok)).json()
        assert s3["nightSleepSeconds"] == 0
        assert client.get("/api/v1/me", headers=_auth(tok)).json()["wardrobe"]["trophy"]["unlocked"] is True


def test_d05_d10_atomic_move_errors_and_delete_recreate(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify atomic move preserves journalId, validates target & wakeDay, and allows delete+recreate."""
    fixed_now = _shanghai_ms(2026, 12, 21, 9, 0, 0)
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings, now_fn=lambda: fixed_now)) as client:
        tok, _, cv = _register_and_enable(client, "j_move_user")

        j_src = client.put(
            "/api/v1/journals/2026-12-20",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "mood": "fine",
                "bedAtMs": _shanghai_ms(2026, 12, 19, 23, 0),
                "wakeAtMs": _shanghai_ms(2026, 12, 20, 7, 10),
                "expectedVersion": 0,
                "consentVersion": cv,
            },
        ).json()
        jid = j_src["journalId"]

        j_occ = client.put(
            "/api/v1/journals/2026-12-19",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "mood": "good",
                "expectedVersion": 0,
                "consentVersion": cv,
            },
        ).json()

        # fromWakeDay == toWakeDay -> 400.
        assert (
            client.post(
                f"/api/v1/journals/{jid}/move",
                headers=_auth(tok),
                json={
                    "requestId": _rid(),
                    "fromWakeDay": "2026-12-20",
                    "toWakeDay": "2026-12-20",
                    "expectedVersion": 1,
                    "consentVersion": cv,
                },
            ).status_code
            == 400
        )

        # Target occupied -> 409 TARGET_DAY_OCCUPIED with details.target.
        occ = client.post(
            f"/api/v1/journals/{jid}/move",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "fromWakeDay": "2026-12-20",
                "toWakeDay": "2026-12-19",
                "expectedVersion": 1,
                "consentVersion": cv,
            },
        )
        assert occ.status_code == 409
        assert occ.json()["error"]["code"] == "TARGET_DAY_OCCUPIED"
        assert occ.json()["error"]["details"]["target"]["journalId"] == j_occ["journalId"]

        # Moving with preserved wakeAtMs on old date (2026-12-20) to 2026-12-18 -> 400, source intact!
        mismatch = client.post(
            f"/api/v1/journals/{jid}/move",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "fromWakeDay": "2026-12-20",
                "toWakeDay": "2026-12-18",
                "expectedVersion": 1,
                "consentVersion": cv,
            },
        )
        assert mismatch.status_code == 400
        assert (
            client.get("/api/v1/home/summary?day=2026-12-20", headers=_auth(tok)).json()[
                "todayJournal"
            ]["journalId"]
            == jid
        )

        # Atomic move with updated times succeeds and keeps journalId.
        moved = client.post(
            f"/api/v1/journals/{jid}/move",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "fromWakeDay": "2026-12-20",
                "toWakeDay": "2026-12-18",
                "expectedVersion": 1,
                "bedAtMs": _shanghai_ms(2026, 12, 17, 23, 0),
                "wakeAtMs": _shanghai_ms(2026, 12, 18, 7, 1),
                "consentVersion": cv,
            },
        )
        assert moved.status_code == 200, moved.text
        assert moved.json()["journalId"] == jid
        assert moved.json()["wakeDay"] == "2026-12-18"
        assert moved.json()["version"] == 2
        assert moved.json()["bedDurationMin"] == 481
        assert (
            client.get("/api/v1/home/summary?day=2026-12-20", headers=_auth(tok)).json()[
                "todayJournal"
            ]
            is None
        )

        # Delete 2026-12-19, then recreate with expectedVersion=0 (new journalId, version=1).
        del_occ = client.request(
            "DELETE",
            f"/api/v1/journals/{j_occ['journalId']}",
            headers=_auth(tok),
            json={"requestId": _rid(), "expectedVersion": 1},
        )
        assert del_occ.status_code == 200
        recreated = client.put(
            "/api/v1/journals/2026-12-19",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "mood": "poor",
                "expectedVersion": 0,
                "consentVersion": cv,
            },
        )
        assert recreated.status_code == 200
        assert recreated.json()["journalId"] != j_occ["journalId"]
        assert recreated.json()["version"] == 1

        # Calling PUT with expectedVersion=0 when active record exists -> 409 VERSION_CONFLICT.
        dup0 = client.put(
            "/api/v1/journals/2026-12-19",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "mood": "good",
                "expectedVersion": 0,
                "consentVersion": cv,
            },
        )
        assert dup0.status_code == 409
        assert dup0.json()["error"]["code"] == "VERSION_CONFLICT"
        assert dup0.json()["error"]["details"]["current"]["journalId"] == recreated.json()["journalId"]


def test_d07_cross_midnight_history_pagination_and_old_delete(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify D07 midnight rollover, >7-day history paging, cross-category cursor error, and >7-day delete."""
    clock = {"now": _shanghai_ms(2026, 12, 21, 23, 59, 0)}
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings, now_fn=lambda: clock["now"])) as client:
        tok, _, cv = _register_and_enable(client, "j_d07_user")

        # Create 7 days of journals while "today" is 2026-12-21 (oldest is 2026-12-15).
        created_ids: dict[str, str] = {}
        for day_num in range(15, 22):
            day_key = f"2026-12-{day_num:02d}"
            r = client.put(
                f"/api/v1/journals/{day_key}",
                headers=_auth(tok),
                json={
                    "requestId": _rid(),
                    "mood": "good",
                    "expectedVersion": 0,
                    "consentVersion": cv,
                },
            )
            assert r.status_code == 200, (day_key, r.text)
            created_ids[day_key] = r.json()["journalId"]

        # Advance across midnight into 2026-12-22 00:01:00; 2026-12-15 is now outside 7-day window.
        clock["now"] = _shanghai_ms(2026, 12, 22, 0, 1, 0)
        stale_edit = client.put(
            "/api/v1/journals/2026-12-15",
            headers=_auth(tok),
            json={
                "requestId": _rid(),
                "mood": "poor",
                "expectedVersion": 1,
                "consentVersion": cv,
            },
        )
        assert stale_edit.status_code == 400

        # History pagination still returns all 7 entries ordered by wake_day DESC.
        seen_days: list[str] = []
        cursor: str | None = None
        while True:
            url = "/api/v1/records/history?category=journals&limit=3"
            if cursor:
                url += f"&cursor={cursor}"
            page = client.get(url, headers=_auth(tok)).json()
            assert page["category"] == "journals"
            for item in page["items"]:
                assert item["recordId"] == item["journalId"]
                assert "bedDurationMin" in item
                seen_days.append(item["wakeDay"])
            if not page["hasMore"]:
                assert page["nextCursor"] is None
                break
            cursor = page["nextCursor"]
        assert seen_days == [f"2026-12-{d:02d}" for d in range(21, 14, -1)]

        # Workout cursor passed to journals category must return 400 VALIDATION_ERROR.
        import base64, json

        workout_cursor = (
            base64.urlsafe_b64encode(json.dumps({"s": 123456, "i": 1}).encode("utf-8"))
            .rstrip(b"=")
            .decode("ascii")
        )
        assert (
            client.get(
                f"/api/v1/records/history?category=journals&cursor={workout_cursor}",
                headers=_auth(tok),
            ).status_code
            == 400
        )

        # Disable saving; deleting the >7-day journal (2026-12-15) must still succeed!
        assert (
            client.put(
                "/api/v1/me/consent",
                headers=_auth(tok),
                json={
                    "requestId": _rid("wd"),
                    "saveEnabled": False,
                    "policyVersion": POLICY_VER,
                    "expectedConsentVersion": cv,
                },
            ).status_code
            == 200
        )
        del_old = client.request(
            "DELETE",
            f"/api/v1/journals/{created_ids['2026-12-15']}",
            headers=_auth(tok),
            json={"requestId": _rid("dold"), "expectedVersion": 1},
        )
        assert del_old.status_code == 200
        assert del_old.json()["deleted"] is True


def test_journal_retries_after_move_withdraw_delete_and_recreate(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Delayed writes must neither restore the moved journal nor replace the new one."""
    fixed_now = _shanghai_ms(2026, 1, 1, 9)
    with TestClient(create_app(_make_settings(migrated_mysql), now_fn=lambda: fixed_now)) as client:
        tok, _, cv = _register_and_enable(client, "j_retries")
        headers = _auth(tok)
        source = "/api/v1/journals/2026-01-01"
        create = {"requestId": _rid(), "mood": "fine", "expectedVersion": 0, "consentVersion": cv}
        old = client.put(source, headers=headers, json=create)
        assert old.status_code == 200, old.text
        old_url = f"/api/v1/journals/{old.json()['journalId']}"
        move = {
            "requestId": _rid(),
            "fromWakeDay": "2026-01-01",
            "toWakeDay": "2025-12-31",
            "expectedVersion": 1,
            "consentVersion": cv,
        }
        moved = client.post(f"{old_url}/move", headers=headers, json=move)
        assert moved.status_code == 200, moved.text
        assert moved.json()["version"] == 2

        def set_consent(enabled: bool, version: int) -> int:
            response = client.put(
                "/api/v1/me/consent",
                headers=headers,
                json={
                    "requestId": _rid(),
                    "saveEnabled": enabled,
                    "policyVersion": POLICY_VER,
                    "expectedConsentVersion": version,
                },
            )
            assert response.status_code == 200, response.text
            return response.json()["consentVersion"]

        revoked = set_consent(False, cv)
        delete = {"requestId": _rid(), "expectedVersion": 2}
        deleted = client.request("DELETE", old_url, headers=headers, json=delete)
        assert deleted.status_code == 200, deleted.text
        renewed = set_consent(True, revoked)
        stale = client.put(source, headers=headers, json={**create, "requestId": _rid()})
        assert stale.status_code == 403
        assert stale.json()["error"]["code"] == "CONSENT_DISABLED"
        replacement = client.put(
            source, headers=headers,
            json={**create, "requestId": _rid(), "mood": "good", "consentVersion": renewed},
        )
        assert replacement.status_code == 200, replacement.text
        current = replacement.json()
        assert current["journalId"] != old.json()["journalId"]

        for retry in (
            client.put(source, headers=headers, json=create),
            client.post(f"{old_url}/move", headers=headers, json=move),
        ):
            assert retry.status_code == 409
            assert retry.json()["error"]["code"] == "RECORD_ALREADY_DELETED"
        replay = client.request("DELETE", old_url, headers=headers, json=delete)
        assert replay.status_code == 200 and replay.json() == deleted.json()
        home = client.get("/api/v1/home/summary?day=2026-01-01", headers=headers)
        assert home.json()["todayJournal"] == current
        history = client.get("/api/v1/records/history?category=journals", headers=headers)
        assert history.json()["items"] == [{**current, "recordId": current["journalId"]}]


def test_t1_t2_t6_t8_isolation_idempotency_tombstone_and_deletion(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify T1 cross-account 404, T2 idempotency, T6 tombstone > replay, and T8 account deletion."""
    fixed_now = _shanghai_ms(2026, 12, 21, 9, 0, 0)
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings, now_fn=lambda: fixed_now)) as client:
        tok_a, _, cv_a = _register_and_enable(client, "jt_user_a")
        tok_b, _, cv_b = _register_and_enable(client, "jt_user_b")

        rid = _rid("jidem")
        payload = {
            "requestId": rid,
            "mood": "good",
            "expectedVersion": 0,
            "consentVersion": cv_a,
        }
        first = client.put("/api/v1/journals/2026-12-21", headers=_auth(tok_a), json=payload)
        assert first.status_code == 200
        jid = first.json()["journalId"]

        # T2: same requestId + same payload replays; different payload conflicts.
        replay = client.put("/api/v1/journals/2026-12-21", headers=_auth(tok_a), json=payload)
        assert replay.status_code == 200
        assert replay.json() == first.json()

        conflict = client.put(
            "/api/v1/journals/2026-12-21",
            headers=_auth(tok_a),
            json={**payload, "mood": "poor"},
        )
        assert conflict.status_code == 409
        assert conflict.json()["error"]["code"] == "IDEMPOTENCY_CONFLICT"

        # T1: account B cannot move or delete A's journal.
        assert (
            client.post(
                f"/api/v1/journals/{jid}/move",
                headers=_auth(tok_b),
                json={
                    "requestId": _rid(),
                    "fromWakeDay": "2026-12-21",
                    "toWakeDay": "2026-12-20",
                    "expectedVersion": 1,
                    "consentVersion": cv_b,
                },
            ).status_code
            == 404
        )
        assert (
            client.request(
                "DELETE",
                f"/api/v1/journals/{jid}",
                headers=_auth(tok_b),
                json={"requestId": _rid(), "expectedVersion": 1},
            ).status_code
            == 404
        )

        # Stale expectedVersion on active delete -> 409 VERSION_CONFLICT.
        stale_del = client.request(
            "DELETE",
            f"/api/v1/journals/{jid}",
            headers=_auth(tok_a),
            json={"requestId": _rid(), "expectedVersion": 99},
        )
        assert stale_del.status_code == 409
        assert stale_del.json()["error"]["code"] == "VERSION_CONFLICT"

        # T6: delete writes tombstone; re-delete returns original deletedAtMs; late replay -> 409.
        del1 = client.request(
            "DELETE",
            f"/api/v1/journals/{jid}",
            headers=_auth(tok_a),
            json={"requestId": _rid(), "expectedVersion": 1},
        )
        assert del1.status_code == 200
        del2 = client.request(
            "DELETE",
            f"/api/v1/journals/{jid}",
            headers=_auth(tok_a),
            json={"requestId": _rid(), "expectedVersion": 1},
        )
        assert del2.status_code == 200
        assert del2.json()["deletedAtMs"] == del1.json()["deletedAtMs"]

        late_replay = client.put("/api/v1/journals/2026-12-21", headers=_auth(tok_a), json=payload)
        assert late_replay.status_code == 409
        assert late_replay.json()["error"]["code"] == "RECORD_ALREADY_DELETED"

        # T8: after deletion request, old tokens rejected across all journal routes.
        del_acc = client.post(
            "/api/v1/account/deletion-requests",
            headers=_auth(tok_a),
            json={"requestId": _rid("dacc"), "confirmText": "DELETE", "policyVersion": POLICY_VER},
        )
        assert del_acc.status_code == 202
        assert (
            client.put(
                "/api/v1/journals/2026-12-20",
                headers=_auth(tok_a),
                json={
                    "requestId": _rid(),
                    "mood": "fine",
                    "expectedVersion": 0,
                    "consentVersion": cv_a,
                },
            ).status_code
            == 401
        )
        assert (
            client.post(
                f"/api/v1/journals/{jid}/move",
                headers=_auth(tok_a),
                json={
                    "requestId": _rid(),
                    "fromWakeDay": "2026-12-21",
                    "toWakeDay": "2026-12-20",
                    "expectedVersion": 1,
                    "consentVersion": cv_a,
                },
            ).status_code
            == 401
        )
        assert (
            client.request(
                "DELETE",
                f"/api/v1/journals/{jid}",
                headers=_auth(tok_a),
                json={"requestId": _rid(), "expectedVersion": 1},
            ).status_code
            == 401
        )


def test_t3_dual_connection_consent_withdraw_race(migrated_mysql: IsolatedMySQLTarget) -> None:
    """Verify T3 concurrent consent withdrawal vs journal upsert under InnoDB row locks."""
    fixed_now = _shanghai_ms(2026, 12, 21, 9, 0, 0)
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings, now_fn=lambda: fixed_now)) as client:
        tok, _, cv = _register_and_enable(client, "jt3_user")

        barrier = threading.Barrier(2)

        def _withdraw() -> int:
            with TestClient(create_app(settings, now_fn=lambda: fixed_now)) as c:
                barrier.wait()
                return c.put(
                    "/api/v1/me/consent",
                    headers=_auth(tok),
                    json={
                        "requestId": _rid("wd"),
                        "saveEnabled": False,
                        "policyVersion": POLICY_VER,
                        "expectedConsentVersion": cv,
                    },
                ).status_code

        def _save() -> int:
            with TestClient(create_app(settings, now_fn=lambda: fixed_now)) as c:
                barrier.wait()
                return c.put(
                    "/api/v1/journals/2026-12-21",
                    headers=_auth(tok),
                    json={
                        "requestId": _rid("jv"),
                        "mood": "good",
                        "expectedVersion": 0,
                        "consentVersion": cv,
                    },
                ).status_code

        with ThreadPoolExecutor(max_workers=2) as pool:
            f_wd = pool.submit(_withdraw)
            f_sv = pool.submit(_save)
            wd_status = f_wd.result()
            sv_status = f_sv.result()

        assert wd_status == 200
        assert sv_status in {200, 403}
        hist = client.get("/api/v1/records/history?category=journals", headers=_auth(tok)).json()
        assert len(hist["items"]) == (1 if sv_status == 200 else 0)


def test_t5_dual_connection_concurrent_create_move_edit_delete(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify T5 dual-connection races: same-day create, move vs PUT, opposing moves, PUT vs DELETE."""
    fixed_now = _shanghai_ms(2026, 12, 21, 9, 0, 0)
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings, now_fn=lambda: fixed_now)) as client:
        tok, account_id, cv = _register_and_enable(client, "jt5_user")

        # 1) Concurrent expectedVersion=0 creation on 2026-12-21 -> exactly one 200, one 409.
        b1 = threading.Barrier(2)

        def _create(mood: str) -> int:
            with TestClient(create_app(settings, now_fn=lambda: fixed_now)) as c:
                b1.wait()
                return c.put(
                    "/api/v1/journals/2026-12-21",
                    headers=_auth(tok),
                    json={
                        "requestId": _rid("cr"),
                        "mood": mood,
                        "expectedVersion": 0,
                        "consentVersion": cv,
                    },
                ).status_code

        with ThreadPoolExecutor(max_workers=2) as pool:
            statuses = sorted(pool.map(_create, ["good", "poor"]))
        assert statuses == [200, 409]

        d1 = client.get("/api/v1/home/summary?day=2026-12-21", headers=_auth(tok)).json()["todayJournal"]
        jid1 = d1["journalId"]

        # 2) Concurrent move(21->20) vs PUT(21) expecting version 1 -> exactly one 200, one 409.
        b2 = threading.Barrier(2)

        def _move_21_to_20() -> int:
            with TestClient(create_app(settings, now_fn=lambda: fixed_now)) as c:
                b2.wait()
                return c.post(
                    f"/api/v1/journals/{jid1}/move",
                    headers=_auth(tok),
                    json={
                        "requestId": _rid("mv"),
                        "fromWakeDay": "2026-12-21",
                        "toWakeDay": "2026-12-20",
                        "expectedVersion": 1,
                        "consentVersion": cv,
                    },
                ).status_code

        def _edit_21() -> int:
            with TestClient(create_app(settings, now_fn=lambda: fixed_now)) as c:
                b2.wait()
                return c.put(
                    "/api/v1/journals/2026-12-21",
                    headers=_auth(tok),
                    json={
                        "requestId": _rid("ed"),
                        "mood": "fine",
                        "expectedVersion": 1,
                        "consentVersion": cv,
                    },
                ).status_code

        with ThreadPoolExecutor(max_workers=2) as pool:
            f_m = pool.submit(_move_21_to_20)
            f_e = pool.submit(_edit_21)
            assert sorted([f_m.result(), f_e.result()]) == [200, 409]

        # 3) Opposing moves: seed D1 (2026-12-16) and D2 (2026-12-17), move concurrently -> no deadlock!
        j_16 = client.put(
            "/api/v1/journals/2026-12-16",
            headers=_auth(tok),
            json={"requestId": _rid(), "mood": "good", "expectedVersion": 0, "consentVersion": cv},
        ).json()
        j_17 = client.put(
            "/api/v1/journals/2026-12-17",
            headers=_auth(tok),
            json={"requestId": _rid(), "mood": "poor", "expectedVersion": 0, "consentVersion": cv},
        ).json()
        b3 = threading.Barrier(2)

        def _oppose(args: tuple[str, str, str]) -> tuple[int, str]:
            jid, frm, to = args
            with TestClient(create_app(settings, now_fn=lambda: fixed_now)) as c:
                b3.wait()
                r = c.post(
                    f"/api/v1/journals/{jid}/move",
                    headers=_auth(tok),
                    json={
                        "requestId": _rid("opp"),
                        "fromWakeDay": frm,
                        "toWakeDay": to,
                        "expectedVersion": 1,
                        "consentVersion": cv,
                    },
                )
                return r.status_code, r.json()["error"]["code"]

        with ThreadPoolExecutor(max_workers=2) as pool:
            res = list(
                pool.map(
                    _oppose,
                    [
                        (j_16["journalId"], "2026-12-16", "2026-12-17"),
                        (j_17["journalId"], "2026-12-17", "2026-12-16"),
                    ],
                )
            )
        assert res == [(409, "TARGET_DAY_OCCUPIED"), (409, "TARGET_DAY_OCCUPIED")]

        # 4) Concurrent PUT vs DELETE on 2026-12-16 -> exactly one 200, one 409.
        b4 = threading.Barrier(2)

        def _put_16() -> int:
            with TestClient(create_app(settings, now_fn=lambda: fixed_now)) as c:
                b4.wait()
                return c.put(
                    "/api/v1/journals/2026-12-16",
                    headers=_auth(tok),
                    json={
                        "requestId": _rid("pu"),
                        "mood": "fine",
                        "expectedVersion": 1,
                        "consentVersion": cv,
                    },
                ).status_code

        def _del_16() -> int:
            with TestClient(create_app(settings, now_fn=lambda: fixed_now)) as c:
                b4.wait()
                return c.request(
                    "DELETE",
                    f"/api/v1/journals/{j_16['journalId']}",
                    headers=_auth(tok),
                    json={"requestId": _rid("dl"), "expectedVersion": 1},
                ).status_code

        with ThreadPoolExecutor(max_workers=2) as pool:
            f_p = pool.submit(_put_16)
            f_d = pool.submit(_del_16)
            assert sorted([f_p.result(), f_d.result()]) == [200, 409]

    engine = create_db_engine(settings)
    sf = create_session_factory(engine)
    try:
        with sf() as db:
            # Verify no duplicate active_wake_day exists for the account.
            dups = db.execute(
                select(Journal.active_wake_day, func.count(Journal.id))
                .where(Journal.account_id == account_id, Journal.active_wake_day.is_not(None))
                .group_by(Journal.active_wake_day)
                .having(func.count(Journal.id) > 1)
            ).all()
            assert dups == []
    finally:
        engine.dispose()


def test_journal_deadlock_retry_1213_1205_and_503(isolated_mysql: IsolatedMySQLTarget) -> None:
    """Verify bounded retry on MySQL errno 1213/1205 and 503 SERVICE_UNAVAILABLE on exhaustion."""
    settings = _make_settings(isolated_mysql, db_deadlock_max_retries=3)
    auth_svc = AuthConsentService(
        settings,
        PasswordService(time_cost=1, memory_cost_kib=8192, parallelism=1),
        UnconfiguredEmailSender(),
        UnconfiguredWechatCodeVerifier(),
        UnconfiguredAppleIdentityTokenVerifier(),
    )
    svc = JournalService(settings, auth_svc)

    class _FakeBegin:
        def __enter__(self) -> None:
            return None

        def __exit__(self, *_args: object) -> bool:
            return False

    class _FakeDB:
        def begin(self) -> _FakeBegin:
            return _FakeBegin()

    def _op_err(errno: int) -> OperationalError:
        return OperationalError("UPDATE ...", {}, pymysql.err.OperationalError(errno, "lock error"))

    attempts = {"n": 0}

    def _flaky_1213() -> str:
        attempts["n"] += 1
        if attempts["n"] == 1:
            raise _op_err(1213)
        return "ok"

    assert svc._run_with_deadlock_retry(_FakeDB(), _flaky_1213) == "ok"  # type: ignore[arg-type]
    assert attempts["n"] == 2

    exhaust = {"n": 0}

    def _always_1205() -> None:
        exhaust["n"] += 1
        raise _op_err(1205)

    with pytest.raises(ApiError) as exc_info:
        svc._run_with_deadlock_retry(_FakeDB(), _always_1205)  # type: ignore[arg-type]
    assert exc_info.value.status_code == 503
    assert exc_info.value.code == "SERVICE_UNAVAILABLE"
    assert exc_info.value.retryable is True
    assert exhaust["n"] == 3
