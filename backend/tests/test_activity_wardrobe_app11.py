"""Integration, boundary, and dual-connection MySQL 8.4 tests for APP-11."""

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

from app.activity_service import ActivityWardrobeService
from app.auth_service import AuthConsentService
from app.config import Settings
from app.db import create_db_engine, create_session_factory
from app.errors import ApiError
from app.main import create_app
from app.models import AccountReward
from app.ports import (
    UnconfiguredAppleIdentityTokenVerifier,
    UnconfiguredEmailSender,
    UnconfiguredWechatCodeVerifier,
)
from app.security import PasswordService
from app.time_utils import (
    SHANGHAI_TZ,
    beijing_day_from_ms,
    beijing_night_window_ms,
    floor_minutes,
    parse_beijing_day,
    utc_now_ms,
)
from tests.conftest import IsolatedMySQLTarget

BACKEND_ROOT = Path(__file__).resolve().parents[1]
POLICY_VER = "draft-v0.1-isolated"


def _rid(prefix: str = "req") -> str:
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


def _register_and_optionally_enable(
    client: TestClient, username: str, *, enable_save: bool = True
) -> tuple[str, str, int]:
    reg = client.post(
        "/api/v1/auth/password/register",
        json={
            "requestId": _rid("reg"),
            "username": username,
            "password": "ActivityPass#2026",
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


def _workout_payload(
    *,
    request_id: str | None = None,
    workout_id: str | None = None,
    wtype: str = "walk",
    start_at_ms: int | None = None,
    ended_at_ms: int | None = None,
    total_sec: int = 600,
    seconds: int = 600,
    end_reason: str = "completed",
    consent_version: int = 2,
    source_entry: str = "normal",
) -> dict[str, object]:
    start = start_at_ms if start_at_ms is not None else _shanghai_ms(2026, 12, 18, 12, 0, 0)
    end = ended_at_ms if ended_at_ms is not None else start + seconds * 1000
    return {
        "requestId": request_id or _rid("wrk"),
        "workoutId": workout_id or f"w_{uuid.uuid4().hex[:16]}",
        "type": wtype,
        "startAtMs": start,
        "endedAtMs": end,
        "totalSec": total_sec,
        "seconds": seconds,
        "endReason": end_reason,
        "consentVersion": consent_version,
        "sourceEntry": source_entry,
    }


def _session_payload(
    *,
    request_id: str | None = None,
    session_id: str | None = None,
    track_id: str = "rain_purr_v1",
    start_at_ms: int | None = None,
    ended_at_ms: int | None = None,
    total_sec: int = 900,
    seconds: int = 600,
    interrupted: bool = False,
    end_reason: str = "manual_stop",
    consent_version: int = 2,
) -> dict[str, object]:
    start = start_at_ms if start_at_ms is not None else _shanghai_ms(2026, 12, 18, 22, 0, 0)
    end = ended_at_ms if ended_at_ms is not None else start + seconds * 1000
    return {
        "requestId": request_id or _rid("slp"),
        "sessionId": session_id or f"s_{uuid.uuid4().hex[:16]}",
        "trackId": track_id,
        "startAtMs": start,
        "endedAtMs": end,
        "totalSec": total_sec,
        "seconds": seconds,
        "interrupted": interrupted,
        "endReason": end_reason,
        "consentVersion": consent_version,
    }


def test_alembic_0002_roundtrip_collations_and_check_constraints(
    isolated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify 0001->0002->0001->0002->base, ascii_bin collations, and InnoDB CHECK constraints."""
    _run_alembic(isolated_mysql, "upgrade", "0001_auth_consent_core")
    _run_alembic(isolated_mysql, "upgrade", "0002_workouts_sleep_sessions")

    with isolated_mysql.app_connect() as conn:
        with conn.cursor() as cur:
            cur.execute("SHOW TABLES")
            tables = {row[0] for row in cur.fetchall()}
            assert len(tables) == 14
            assert {"workouts", "sleep_sessions"} <= tables

            cur.execute(
                """
                SELECT TABLE_NAME, COLUMN_NAME, COLLATION_NAME
                FROM information_schema.COLUMNS
                WHERE TABLE_SCHEMA = %s
                  AND (TABLE_NAME, COLUMN_NAME) IN (
                    ('workouts', 'account_id'),
                    ('workouts', 'workout_id'),
                    ('workouts', 'activity_day'),
                    ('workouts', 'end_reason'),
                    ('sleep_sessions', 'account_id'),
                    ('sleep_sessions', 'session_id'),
                    ('sleep_sessions', 'track_id'),
                    ('sleep_sessions', 'activity_day'),
                    ('sleep_sessions', 'end_reason')
                  )
                """,
                (isolated_mysql.app_db,),
            )
            collations = {(r[0], r[1]): r[2] for r in cur.fetchall()}
            assert collations == {
                ("workouts", "account_id"): "ascii_bin",
                ("workouts", "workout_id"): "ascii_bin",
                ("workouts", "activity_day"): "ascii_bin",
                ("workouts", "end_reason"): "ascii_bin",
                ("sleep_sessions", "account_id"): "ascii_bin",
                ("sleep_sessions", "session_id"): "ascii_bin",
                ("sleep_sessions", "track_id"): "ascii_bin",
                ("sleep_sessions", "activity_day"): "ascii_bin",
                ("sleep_sessions", "end_reason"): "ascii_bin",
            }

            # Insert seed account to verify DB-level CHECK constraints fire.
            now_ms = utc_now_ms()
            cur.execute(
                "INSERT INTO accounts (account_id, status, created_at_ms, updated_at_ms) "
                "VALUES ('acc_chk_1', 'active', %s, %s)",
                (now_ms, now_ms),
            )
            bad_workouts = [
                ("w_short", "walk", 1000, 300000, 600, 299),
                ("w_over", "walk", 1000, 700000, 600, 601),
                ("w_inv", "walk", 500000, 1000, 600, 300),
                ("w_plan", "walk", 1000, 900000, 777, 300),
            ]
            for wid, wtype, st, en, total, sec in bad_workouts:
                with pytest.raises(pymysql.err.OperationalError):
                    cur.execute(
                        "INSERT INTO workouts "
                        "(account_id, workout_id, type, start_at_ms, ended_at_ms, activity_day, "
                        "total_sec, seconds, end_reason, source_entry, consent_version, confirmed_at_ms) "
                        "VALUES ('acc_chk_1', %s, %s, %s, %s, '2026-12-18', %s, %s, 'early_stop', 'normal', 1, %s)",
                        (wid, wtype, st, en, total, sec, now_ms),
                    )
            with pytest.raises(pymysql.err.OperationalError):
                cur.execute(
                    "INSERT INTO sleep_sessions "
                    "(account_id, session_id, track_id, start_at_ms, ended_at_ms, activity_day, "
                    "total_sec, seconds, interrupted, end_reason, consent_version, confirmed_at_ms) "
                    "VALUES ('acc_chk_1', 's_bad', 'rain_purr_v1', 1000, 900000, '2026-12-18', 1200, 300, 0, 'manual_stop', 1, %s)",
                    (now_ms,),
                )

    # Downgrade -1 must NOT fail with MySQL 8.4 errno 1553 on FK-supporting indexes.
    _run_alembic(isolated_mysql, "downgrade", "-1")
    with isolated_mysql.app_connect() as conn:
        with conn.cursor() as cur:
            cur.execute("SHOW TABLES")
            remaining = {row[0] for row in cur.fetchall()}
            assert "workouts" not in remaining
            assert "sleep_sessions" not in remaining
            assert len(remaining) == 12

    _run_alembic(isolated_mysql, "upgrade", "0002_workouts_sleep_sessions")
    _run_alembic(isolated_mysql, "downgrade", "base")


def test_pure_time_boundaries_and_floor_minutes() -> None:
    """Verify exact Asia/Shanghai millisecond boundaries and sum-before-floor arithmetic."""
    sun_end = _shanghai_ms(2026, 12, 13, 23, 59, 59, 999)
    mon_start = _shanghai_ms(2026, 12, 14, 0, 0, 0, 0)
    assert beijing_day_from_ms(sun_end) == "2026-12-13"
    assert beijing_day_from_ms(mon_start) == "2026-12-14"

    win_start, win_end = beijing_night_window_ms(date(2026, 12, 20))
    assert win_start == _shanghai_ms(2026, 12, 19, 18, 0, 0, 0)
    assert win_end == _shanghai_ms(2026, 12, 20, 4, 0, 0, 0)
    assert _shanghai_ms(2026, 12, 19, 17, 59, 59, 999) < win_start
    assert _shanghai_ms(2026, 12, 20, 3, 59, 59, 999) < win_end

    # Sum seconds before floor: 359 + 359 = 718s -> 11m (not 5 + 5 = 10m).
    assert floor_minutes(359 + 359) == 11
    assert floor_minutes(359) + floor_minutes(359) == 10

    with pytest.raises(ValueError):
        parse_beijing_day("2026-02-30")
    with pytest.raises(ValueError):
        parse_beijing_day("2026/12/20")


def test_workout_rechecks_session_after_logout_and_restores_pool_isolation(
    migrated_mysql: IsolatedMySQLTarget, monkeypatch: pytest.MonkeyPatch
) -> None:
    settings = _make_settings(migrated_mysql, db_pool_size=1, db_max_overflow=0)
    with TestClient(create_app(settings)) as api, TestClient(create_app(settings)) as other:
        token, account, version = _register_and_optionally_enable(api, "workout_logout")
        service = api.app.state.auth_service
        lock = service._lock_consent_and_account
        engine = api.app.state.engine

        def connection_state(conn):
            return conn.exec_driver_sql("SELECT CONNECTION_ID(), @@transaction_isolation").one()

        with engine.connect() as conn:
            previous = connection_state(conn)

        def logout_before_lock(db, account_id):
            assert account_id == account
            assert connection_state(db.connection()) == (previous[0], "READ-COMMITTED")
            response = other.post("/api/v1/auth/logout", headers=_auth(token), json={"requestId": _rid()})
            assert response.status_code == 200
            return lock(db, account_id)

        monkeypatch.setattr(service, "_lock_consent_and_account", logout_before_lock)
        result = api.post("/api/v1/workouts", headers=_auth(token), json=_workout_payload(
            consent_version=version, start_at_ms=utc_now_ms() - 700_000,
        ))
        assert result.status_code == 401
        assert result.json()["error"]["code"] == "SESSION_INVALID"
        with engine.connect() as conn:
            assert connection_state(conn) == previous
            for table in ("workouts", "account_rewards"):
                count = conn.exec_driver_sql(
                    f"SELECT COUNT(*) FROM {table} WHERE account_id=%s", (account,)
                ).scalar_one()
                assert count == 0


def test_consent_requires_explicit_boolean_and_typed_version(migrated_mysql: IsolatedMySQLTarget) -> None:
    """Invalid consent input must never change persisted permission or claim a request ID."""
    with TestClient(create_app(_make_settings(migrated_mysql))) as client:
        token, _, version = _register_and_optionally_enable(client, "consent_types", enable_save=False)
        headers = _auth(token)
        path = "/api/v1/me/consent"
        enable = {
            "requestId": _rid("enable"),
            "saveEnabled": True,
            "policyVersion": POLICY_VER,
            "expectedConsentVersion": version,
        }
        for invalid in (
            {"saveEnabled": "yes"},
            {"saveEnabled": 1},
            {"expectedConsentVersion": True},
            {"expectedConsentVersion": str(version)},
            {"expectedConsentVersion": None},
        ):
            response = client.put(path, headers=headers, json=enable | invalid)
            assert response.status_code == 400, invalid
            assert response.json()["error"]["code"] == "VALIDATION_ERROR"

        snapshot = client.get("/api/v1/me", headers=headers).json()["consent"]
        assert snapshot["saveEnabled"] is False and snapshot["consentVersion"] == version
        denied = client.post(
            "/api/v1/workouts", headers=headers,
            json=_workout_payload(consent_version=version, start_at_ms=utc_now_ms() - 700_000),
        )
        assert denied.status_code == 403 and denied.json()["error"]["code"] == "CONSENT_DISABLED"

        enabled = client.put(path, headers=headers, json=enable)
        assert enabled.status_code == 200 and enabled.json()["consentVersion"] == version + 1
        # Omission of the optional version remains valid. A false-like value cannot revoke consent.
        revoke = {"requestId": _rid("revoke"), "policyVersion": POLICY_VER, "saveEnabled": False}
        for value in ("false", 0):
            malformed = client.put(path, headers=headers, json=revoke | {"saveEnabled": value})
            assert malformed.status_code == 400
        snapshot = client.get("/api/v1/me", headers=headers).json()["consent"]
        assert snapshot["saveEnabled"] is True and snapshot["consentVersion"] == version + 1
        revoked = client.put(path, headers=headers, json=revoke)
        assert revoked.status_code == 200 and revoked.json()["saveEnabled"] is False
        assert revoked.json()["consentVersion"] == version + 2


def test_workout_and_session_validation_boundaries(migrated_mysql: IsolatedMySQLTarget) -> None:
    """Verify 299/300s, clock skew, type-totalSec mapping, trackId allowlist, and extra=forbid."""
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings)) as client:
        token, _, cv = _register_and_optionally_enable(client, "val_user")

        # 299s -> 422 QUALIFICATION_NOT_MET (both workouts and sessions).
        r299w = client.post(
            "/api/v1/workouts",
            headers=_auth(token),
            json=_workout_payload(seconds=299, total_sec=600, consent_version=cv),
        )
        assert r299w.status_code == 422
        assert r299w.json()["error"]["code"] == "QUALIFICATION_NOT_MET"

        r299s = client.post(
            "/api/v1/sessions",
            headers=_auth(token),
            json=_session_payload(seconds=299, total_sec=900, consent_version=cv),
        )
        assert r299s.status_code == 422
        assert r299s.json()["error"]["code"] == "QUALIFICATION_NOT_MET"

        # seconds > totalSec, inverted range, short interval, future skew > 5min -> 422.
        st = _shanghai_ms(2026, 12, 18, 12, 0, 0)
        for bad_kwargs in (
            {"seconds": 601, "total_sec": 600},
            {"start_at_ms": st, "ended_at_ms": st - 1000, "seconds": 300},
            {"start_at_ms": st, "ended_at_ms": st + 299_999, "seconds": 300},
            {
                "start_at_ms": utc_now_ms() + 600_000,
                "ended_at_ms": utc_now_ms() + 900_000,
                "seconds": 300,
            },
        ):
            resp = client.post(
                "/api/v1/workouts",
                headers=_auth(token),
                json=_workout_payload(consent_version=cv, **bad_kwargs),
            )
            assert resp.status_code == 422, resp.text
            assert resp.json()["error"]["code"] == "QUALIFICATION_NOT_MET"

        # Mismatched type <-> totalSec -> 400 VALIDATION_ERROR.
        mismatch = client.post(
            "/api/v1/workouts",
            headers=_auth(token),
            json=_workout_payload(wtype="walk", total_sec=900, seconds=300, consent_version=cv),
        )
        assert mismatch.status_code == 400
        assert mismatch.json()["error"]["code"] == "VALIDATION_ERROR"

        # Spoofed accountId rejected.
        spoof = _workout_payload(consent_version=cv)
        spoof["accountId"] = "acc_spoof"
        assert client.post("/api/v1/workouts", headers=_auth(token), json=spoof).status_code == 400

        # Unknown trackId rejected.
        bad_track = client.post(
            "/api/v1/sessions",
            headers=_auth(token),
            json=_session_payload(track_id="ocean_waves_v2", consent_version=cv),
        )
        assert bad_track.status_code == 400
        assert bad_track.json()["error"]["code"] == "VALIDATION_ERROR"

        # Non-Monday weekStart, invalid date, and malformed cursor rejected.
        assert (
            client.get("/api/v1/workouts/weekly?weekStart=2026-12-15", headers=_auth(token)).status_code
            == 400
        )
        assert (
            client.get("/api/v1/home/summary?day=2026-02-30", headers=_auth(token)).status_code
            == 400
        )
        assert (
            client.get(
                "/api/v1/records/history?category=workouts&cursor=!!!invalid!!!",
                headers=_auth(token),
            ).status_code
            == 400
        )

        # Exact 300s accepted.
        r300w = client.post(
            "/api/v1/workouts",
            headers=_auth(token),
            json=_workout_payload(seconds=300, total_sec=600, consent_version=cv),
        )
        assert r300w.status_code == 200
        assert r300w.json()["newlyGrantedTrophy"] is True


def test_t1_cross_account_isolation_and_ascii_bin_case_sensitivity(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify T1 cross-account 404 isolation and case-sensitive workout/request IDs."""
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings)) as client:
        tok_a, _, cv_a = _register_and_optionally_enable(client, "t1_user_a")
        tok_b, _, _ = _register_and_optionally_enable(client, "t1_user_b")

        w_upper = client.post(
            "/api/v1/workouts",
            headers=_auth(tok_a),
            json=_workout_payload(
                request_id="Req_Case_0123456789abcdef",
                workout_id="W_Case_1",
                consent_version=cv_a,
            ),
        )
        assert w_upper.status_code == 200

        # Distinct under ascii_bin collation.
        w_lower = client.post(
            "/api/v1/workouts",
            headers=_auth(tok_a),
            json=_workout_payload(
                request_id="req_case_0123456789abcdef",
                workout_id="w_case_1",
                consent_version=cv_a,
            ),
        )
        assert w_lower.status_code == 200
        assert w_lower.json()["newlyGrantedTrophy"] is False

        s_a = client.post(
            "/api/v1/sessions",
            headers=_auth(tok_a),
            json=_session_payload(session_id="S_Case_1", consent_version=cv_a),
        )
        assert s_a.status_code == 200

        # Account B cannot delete or view A's records.
        del_w = client.request(
            "DELETE",
            "/api/v1/workouts/W_Case_1",
            headers=_auth(tok_b),
            json={"requestId": _rid("del")},
        )
        assert del_w.status_code == 404
        assert del_w.json()["error"]["code"] == "RECORD_NOT_FOUND"

        del_s = client.request(
            "DELETE",
            "/api/v1/sessions/S_Case_1",
            headers=_auth(tok_b),
            json={"requestId": _rid("del")},
        )
        assert del_s.status_code == 404
        assert del_s.json()["error"]["code"] == "RECORD_NOT_FOUND"

        hist_b = client.get("/api/v1/records/history?category=workouts", headers=_auth(tok_b)).json()
        assert hist_b["items"] == []
        hist_a = client.get("/api/v1/records/history?category=workouts", headers=_auth(tok_a)).json()
        assert len(hist_a["items"]) == 2


def test_t2_idempotency_replay_and_conflict(migrated_mysql: IsolatedMySQLTarget) -> None:
    """Verify T2 same requestId replay vs payload conflict and new requestId matching."""
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings)) as client:
        tok, _, cv = _register_and_optionally_enable(client, "t2_user")
        rid = _rid("idem")
        payload = _workout_payload(request_id=rid, workout_id="w_idem_1", seconds=400, consent_version=cv)

        first = client.post("/api/v1/workouts", headers=_auth(tok), json=payload)
        assert first.status_code == 200
        assert first.json()["newlyGrantedTrophy"] is True

        replay = client.post("/api/v1/workouts", headers=_auth(tok), json=payload)
        assert replay.status_code == 200
        assert replay.json() == first.json()

        conflict_payload = dict(payload, seconds=500, endedAtMs=int(payload["startAtMs"]) + 500_000)
        conflict = client.post("/api/v1/workouts", headers=_auth(tok), json=conflict_payload)
        assert conflict.status_code == 409
        assert conflict.json()["error"]["code"] == "IDEMPOTENCY_CONFLICT"

        # New requestId with same core fields succeeds idempotently without re-granting trophy.
        same_core = dict(payload, requestId=_rid("idem2"))
        second = client.post("/api/v1/workouts", headers=_auth(tok), json=same_core)
        assert second.status_code == 200
        assert second.json()["newlyGrantedTrophy"] is False

        # New requestId with same workoutId but altered seconds conflicts.
        diff_core = dict(payload, requestId=_rid("idem3"), seconds=450, endedAtMs=int(payload["startAtMs"]) + 450_000)
        conflict2 = client.post("/api/v1/workouts", headers=_auth(tok), json=diff_core)
        assert conflict2.status_code == 409
        assert conflict2.json()["error"]["code"] == "IDEMPOTENCY_CONFLICT"

        # Only 1 record stored in history.
        hist = client.get("/api/v1/records/history?category=workouts", headers=_auth(tok)).json()
        assert len(hist["items"]) == 1


def test_t3_dual_connection_consent_withdraw_race(migrated_mysql: IsolatedMySQLTarget) -> None:
    """Verify T3 concurrent consent withdrawal vs workout save under InnoDB row locks."""
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings)) as client:
        tok, _, cv = _register_and_optionally_enable(client, "t3_user")
        assert cv == 2

        barrier = threading.Barrier(2)

        def _withdraw() -> int:
            with TestClient(create_app(settings)) as c:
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
            with TestClient(create_app(settings)) as c:
                barrier.wait()
                return c.post(
                    "/api/v1/workouts",
                    headers=_auth(tok),
                    json=_workout_payload(consent_version=cv),
                ).status_code

        with ThreadPoolExecutor(max_workers=2) as pool:
            f_wd = pool.submit(_withdraw)
            f_sv = pool.submit(_save)
            wd_status = f_wd.result()
            sv_status = f_sv.result()

        assert wd_status == 200
        assert sv_status in {200, 403}

        hist = client.get("/api/v1/records/history?category=workouts", headers=_auth(tok)).json()
        assert len(hist["items"]) == (1 if sv_status == 200 else 0)

        # Any subsequent upload carrying stale cv=2 must fail with 403 CONSENT_DISABLED.
        stale = client.post(
            "/api/v1/workouts",
            headers=_auth(tok),
            json=_workout_payload(consent_version=cv),
        )
        assert stale.status_code == 403
        assert stale.json()["error"]["code"] == "CONSENT_DISABLED"


def test_t4_a03_exception_bounds_and_no_session_exception(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify T4: workouts allow 1 A03 exception per session (even if deleted); sessions forbid it."""
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings)) as client:
        tok, _, cv = _register_and_optionally_enable(client, "t4_user")

        # Sessions must reject sourceEntry via extra="forbid".
        bad_session = _session_payload(consent_version=cv)
        bad_session["sourceEntry"] = "a03_result_exception"
        rs = client.post("/api/v1/sessions", headers=_auth(tok), json=bad_session)
        assert rs.status_code == 400
        assert rs.json()["error"]["code"] == "VALIDATION_ERROR"

        # Single current-result workout started before login succeeds via A03 exception.
        now = utc_now_ms()
        w_now = _workout_payload(
            workout_id="w_a03_now",
            start_at_ms=now - 610_000,
            ended_at_ms=now - 10_000,
            seconds=600,
            consent_version=cv,
            source_entry="a03_result_exception",
        )
        r1 = client.post("/api/v1/workouts", headers=_auth(tok), json=w_now)
        assert r1.status_code == 200

        # Retrying the same W_now with a new requestId still succeeds (does not hit quota).
        r1_retry = client.post(
            "/api/v1/workouts",
            headers=_auth(tok),
            json=dict(w_now, requestId=_rid("retry")),
        )
        assert r1_retry.status_code == 200
        assert r1_retry.json()["newlyGrantedTrophy"] is False

        # Second distinct workout via A03 in the same session is rejected.
        w_old = _workout_payload(
            workout_id="w_a03_old",
            start_at_ms=now - 86_400_000,
            ended_at_ms=now - 85_800_000,
            seconds=600,
            consent_version=cv,
            source_entry="a03_result_exception",
        )
        r2 = client.post("/api/v1/workouts", headers=_auth(tok), json=w_old)
        assert r2.status_code == 403
        assert r2.json()["error"]["code"] == "CONSENT_DISABLED"
        assert r2.json()["error"]["details"].get("reason") == "a03_limit_exceeded"

        # Deleting W_now must NOT reopen the A03 quota in this session.
        d = client.request(
            "DELETE",
            "/api/v1/workouts/w_a03_now",
            headers=_auth(tok),
            json={"requestId": _rid("del")},
        )
        assert d.status_code == 200
        r3 = client.post("/api/v1/workouts", headers=_auth(tok), json=w_old)
        assert r3.status_code == 403
        assert r3.json()["error"]["code"] == "CONSENT_DISABLED"


def test_t6_delete_tombstone_blocks_late_retry_and_preserves_trophy(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify T6: tombstone wins over late POST (even same requestId); delete works with saveEnabled=false."""
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings)) as client:
        tok, _, cv = _register_and_optionally_enable(client, "t6_user")

        w_rid = _rid("w6")
        w_payload = _workout_payload(
            request_id=w_rid,
            workout_id="w_t6_1",
            wtype="stretch",
            start_at_ms=_shanghai_ms(2026, 12, 19, 22, 0, 0),
            seconds=600,
            consent_version=cv,
        )
        s_rid = _rid("s6")
        s_payload = _session_payload(
            request_id=s_rid,
            session_id="s_t6_1",
            start_at_ms=_shanghai_ms(2026, 12, 19, 23, 0, 0),
            seconds=600,
            consent_version=cv,
        )
        assert client.post("/api/v1/workouts", headers=_auth(tok), json=w_payload).json()[
            "newlyGrantedTrophy"
        ] is True
        assert client.post("/api/v1/sessions", headers=_auth(tok), json=s_payload).json()[
            "newlyGrantedTrophy"
        ] is False

        # Delete workout -> tombstone recorded.
        del1 = client.request(
            "DELETE",
            "/api/v1/workouts/w_t6_1",
            headers=_auth(tok),
            json={"requestId": _rid("dw1")},
        )
        assert del1.status_code == 200
        deleted_at_ms = del1.json()["deletedAtMs"]

        # Re-delete with a new requestId returns the original deletedAtMs.
        del2 = client.request(
            "DELETE",
            "/api/v1/workouts/w_t6_1",
            headers=_auth(tok),
            json={"requestId": _rid("dw2")},
        )
        assert del2.status_code == 200
        assert del2.json()["deletedAtMs"] == deleted_at_ms

        # Late POST with SAME requestId and NEW requestId both get 409 RECORD_ALREADY_DELETED.
        late_same = client.post("/api/v1/workouts", headers=_auth(tok), json=w_payload)
        assert late_same.status_code == 409
        assert late_same.json()["error"]["code"] == "RECORD_ALREADY_DELETED"

        late_new = client.post(
            "/api/v1/workouts", headers=_auth(tok), json=dict(w_payload, requestId=_rid("w6new"))
        )
        assert late_new.status_code == 409
        assert late_new.json()["error"]["code"] == "RECORD_ALREADY_DELETED"

        # Disable saving; deleting own sleep session must still succeed.
        wd = client.put(
            "/api/v1/me/consent",
            headers=_auth(tok),
            json={
                "requestId": _rid("wd6"),
                "saveEnabled": False,
                "policyVersion": POLICY_VER,
                "expectedConsentVersion": cv,
            },
        )
        assert wd.status_code == 200
        del_s = client.request(
            "DELETE",
            "/api/v1/sessions/s_t6_1",
            headers=_auth(tok),
            json={"requestId": _rid("ds1")},
        )
        assert del_s.status_code == 200

        late_s = client.post("/api/v1/sessions", headers=_auth(tok), json=s_payload)
        assert late_s.status_code == 409
        assert late_s.json()["error"]["code"] == "RECORD_ALREADY_DELETED"

        # Summary excludes both deleted records, while star_trophy remains unlocked!
        summary = client.get("/api/v1/home/summary?day=2026-12-20", headers=_auth(tok)).json()
        assert summary["nightStretchSeconds"] == 0
        assert summary["nightSleepSeconds"] == 0
        me = client.get("/api/v1/me", headers=_auth(tok)).json()
        assert me["wardrobe"]["trophy"]["unlocked"] is True
        assert "star_trophy" in me["wardrobe"]["unlockedOutfits"]


def test_t7_dual_connection_concurrent_first_trophy_grant(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify T7: concurrent workout + sleep session grant exactly 1 star_trophy row."""
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings)) as client:
        tok, account_id, cv = _register_and_optionally_enable(client, "t7_user")

    barrier = threading.Barrier(2)

    def _post_workout() -> dict:
        with TestClient(create_app(settings)) as c:
            barrier.wait()
            resp = c.post(
                "/api/v1/workouts",
                headers=_auth(tok),
                json=_workout_payload(seconds=600, consent_version=cv),
            )
            assert resp.status_code == 200, resp.text
            return resp.json()

    def _post_session() -> dict:
        with TestClient(create_app(settings)) as c:
            barrier.wait()
            resp = c.post(
                "/api/v1/sessions",
                headers=_auth(tok),
                json=_session_payload(seconds=900, consent_version=cv),
            )
            assert resp.status_code == 200, resp.text
            return resp.json()

    with ThreadPoolExecutor(max_workers=2) as pool:
        f_w = pool.submit(_post_workout)
        f_s = pool.submit(_post_session)
        r_w = f_w.result()
        r_s = f_s.result()

    assert sorted([r_w["newlyGrantedTrophy"], r_s["newlyGrantedTrophy"]]) == [False, True]

    engine = create_db_engine(settings)
    sf = create_session_factory(engine)
    try:
        with sf() as db:
            count = db.execute(
                select(func.count(AccountReward.id)).where(
                    AccountReward.account_id == account_id,
                    AccountReward.reward_code == "star_trophy",
                )
            ).scalar_one()
            assert int(count) == 1
    finally:
        engine.dispose()


def test_summary_and_weekly_calendar_limits(migrated_mysql: IsolatedMySQLTarget) -> None:
    """Only canonical Beijing days and complete, representable weeks may be returned."""
    with TestClient(create_app(_make_settings(migrated_mysql))) as client:
        token, _, _ = _register_and_optionally_enable(client, "day_limits")
        headers = _auth(token)
        for path, params in (
            ("home/summary", {"day": "２０２６-12-21"}),
            ("workouts/weekly", {"weekStart": "2026-１２-21"}),
            ("workouts/weekly", {"weekStart": "9999-12-27"}),
        ):
            resp = client.get(f"/api/v1/{path}", params=params, headers=headers)
            assert resp.status_code == 400, resp.text
            assert resp.json()["error"]["code"] == "VALIDATION_ERROR"

        # The first valid day has a night window starting before Python's date.min.
        first = client.get("/api/v1/home/summary?day=0001-01-01", headers=headers)
        assert first.status_code == 200, first.text
        assert first.json()["day"] == "0001-01-01"
        assert first.json()["nightStretchSeconds"] == first.json()["nightSleepSeconds"] == 0
        last = client.get("/api/v1/workouts/weekly?weekStart=9999-12-20", headers=headers)
        assert last.status_code == 200, last.text
        assert last.json()["days"][-1]["day"] == "9999-12-26"


def test_home_summary_night_window_weekly_floor_and_history_pagination(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify night window [D-1 18:00, D 04:00) stretch-only filter, weekly rollover, and cursor paging."""
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings)) as client:
        tok, _, cv = _register_and_optionally_enable(client, "sum_user")

        def _post_w(wtype: str, total: int, sec: int, st: int, wid: str) -> None:
            r = client.post(
                "/api/v1/workouts",
                headers=_auth(tok),
                json=_workout_payload(
                    workout_id=wid, wtype=wtype, total_sec=total, seconds=sec, start_at_ms=st, consent_version=cv
                ),
            )
            assert r.status_code == 200, r.text

        # Night window for D=2026-12-20 is [2026-12-19 18:00:00.000, 2026-12-20 04:00:00.000).
        _post_w("stretch", 600, 300, _shanghai_ms(2026, 12, 19, 17, 59, 59, 999), "w_before")
        _post_w("stretch", 600, 359, _shanghai_ms(2026, 12, 19, 18, 0, 0, 0), "w_in_1")
        _post_w("stretch", 600, 359, _shanghai_ms(2026, 12, 20, 3, 59, 59, 999), "w_in_2")
        _post_w("stretch", 600, 300, _shanghai_ms(2026, 12, 20, 4, 0, 0, 0), "w_after")

        # All other 5 workout types inside the night window must be excluded from nightStretchSeconds.
        night_mid = _shanghai_ms(2026, 12, 19, 22, 0, 0, 0)
        _post_w("walk", 600, 300, night_mid, "w_other_walk")
        _post_w("run", 1200, 300, night_mid, "w_other_run")
        _post_w("rope", 900, 300, night_mid, "w_other_rope")
        _post_w("strength", 1200, 300, night_mid, "w_other_strength")
        _post_w("kettlebell", 600, 300, night_mid, "w_other_kettle")

        # Sleep sessions around night window boundaries (plus 1 deleted session inside window).
        for sid, st, sec in (
            ("s_before", _shanghai_ms(2026, 12, 19, 17, 59, 59, 999), 300),
            ("s_in_1", _shanghai_ms(2026, 12, 19, 18, 0, 0, 0), 420),
            ("s_in_2", _shanghai_ms(2026, 12, 20, 3, 59, 59, 999), 300),
            ("s_after", _shanghai_ms(2026, 12, 20, 4, 0, 0, 0), 300),
            ("s_del", _shanghai_ms(2026, 12, 19, 21, 0, 0, 0), 600),
        ):
            r = client.post(
                "/api/v1/sessions",
                headers=_auth(tok),
                json=_session_payload(session_id=sid, start_at_ms=st, seconds=sec, consent_version=cv),
            )
            assert r.status_code == 200, r.text
        client.request(
            "DELETE",
            "/api/v1/sessions/s_del",
            headers=_auth(tok),
            json={"requestId": _rid("dels")},
        )

        summary = client.get("/api/v1/home/summary?day=2026-12-20", headers=_auth(tok)).json()
        assert summary["nightStretchSeconds"] == 718
        assert summary["nightSleepSeconds"] == 720
        assert summary["todayWorkoutCount"] == 2  # w_in_2 + w_after (start_at_ms on 2026-12-20)
        assert summary["todayWorkoutSeconds"] == 659
        assert summary["todayJournal"] is None

        # Sunday 23:59:59.999 vs Monday 00:00:00.000 weekly rollover.
        _post_w("walk", 600, 359, _shanghai_ms(2026, 12, 13, 23, 59, 59, 999), "w_sun_1")
        _post_w("walk", 600, 359, _shanghai_ms(2026, 12, 13, 12, 0, 0, 0), "w_sun_2")
        _post_w("walk", 600, 300, _shanghai_ms(2026, 12, 14, 0, 0, 0, 0), "w_mon_1")

        wk_prev = client.get("/api/v1/workouts/weekly?weekStart=2026-12-07", headers=_auth(tok)).json()
        assert wk_prev["weekStart"] == "2026-12-07"
        assert len(wk_prev["days"]) == 7
        assert wk_prev["checkedDays"] == 1
        assert wk_prev["totalSeconds"] == 718
        assert floor_minutes(wk_prev["totalSeconds"]) == 11
        assert wk_prev["days"][6]["day"] == "2026-12-13"
        assert wk_prev["days"][6]["totalSeconds"] == 718
        assert "totalMinutes" not in wk_prev

        wk_curr = client.get("/api/v1/workouts/weekly?weekStart=2026-12-14", headers=_auth(tok)).json()
        assert wk_curr["days"][0]["day"] == "2026-12-14"
        assert wk_curr["days"][0]["totalSeconds"] == 300
        assert wk_curr["checkedDays"] == 3  # 12-14, 12-19, 12-20

        # Cursor pagination over 12 confirmed workouts (with 5 tied at night_mid).
        seen_ids: list[str] = []
        cursor: str | None = None
        while True:
            url = "/api/v1/records/history?category=workouts&limit=5"
            if cursor:
                url += f"&cursor={cursor}"
            page = client.get(url, headers=_auth(tok)).json()
            seen_ids.extend(item["workoutId"] for item in page["items"])
            if not page["hasMore"]:
                assert page["nextCursor"] is None
                break
            cursor = page["nextCursor"]
            assert cursor is not None
        assert len(seen_ids) == 12
        assert len(set(seen_ids)) == 12

        # Sessions pagination excludes s_del (4 remaining).
        sess_hist = client.get(
            "/api/v1/records/history?category=sessions&limit=20", headers=_auth(tok)
        ).json()
        assert [item["sessionId"] for item in sess_hist["items"]] == [
            "s_after",
            "s_in_2",
            "s_in_1",
            "s_before",
        ]
        assert sess_hist["hasMore"] is False

        # Journals category returns empty page prior to APP-13.
        j_hist = client.get(
            "/api/v1/records/history?category=journals", headers=_auth(tok)
        ).json()
        assert j_hist == {"category": "journals", "items": [], "nextCursor": None, "hasMore": False}


def test_wardrobe_independent_of_save_enabled_and_trophy_guard(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify G0/PRD §09: outfit equip works with saveEnabled=false; star_trophy requires unlock."""
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings)) as client:
        tok, _, cv = _register_and_optionally_enable(client, "wardrobe_user", enable_save=False)
        assert cv == 1

        # All 5 default outfits can be saved while saveEnabled=false.
        for outfit in (
            "amber_headband",
            "moon_pillow",
            "cloud_cap",
            "aurora_phones",
            "moon_collar",
        ):
            r = client.put(
                "/api/v1/me/wardrobe/equipped",
                headers=_auth(tok),
                json={"requestId": _rid("eq"), "outfitId": outfit},
            )
            assert r.status_code == 200, r.text
            assert r.json()["equippedOutfit"] == outfit

        # Attempting star_trophy before unlocking returns 403 ITEM_NOT_OWNED (not CONSENT_DISABLED).
        denied = client.put(
            "/api/v1/me/wardrobe/equipped",
            headers=_auth(tok),
            json={"requestId": _rid("eq"), "outfitId": "star_trophy"},
        )
        assert denied.status_code == 403
        assert denied.json()["error"]["code"] == "ITEM_NOT_OWNED"

        # Enable save, earn trophy, delete workout, disable save, then equip star_trophy -> 200!
        en = client.put(
            "/api/v1/me/consent",
            headers=_auth(tok),
            json={
                "requestId": _rid("en"),
                "saveEnabled": True,
                "policyVersion": POLICY_VER,
                "expectedConsentVersion": 1,
            },
        )
        assert en.status_code == 200
        w = client.post(
            "/api/v1/workouts",
            headers=_auth(tok),
            json=_workout_payload(workout_id="w_trophy_1", consent_version=2),
        )
        assert w.json()["newlyGrantedTrophy"] is True
        client.request(
            "DELETE",
            "/api/v1/workouts/w_trophy_1",
            headers=_auth(tok),
            json={"requestId": _rid("del")},
        )
        wd = client.put(
            "/api/v1/me/consent",
            headers=_auth(tok),
            json={
                "requestId": _rid("wd"),
                "saveEnabled": False,
                "policyVersion": POLICY_VER,
                "expectedConsentVersion": 2,
            },
        )
        assert wd.status_code == 200

        eq_rid = _rid("eqtr")
        ok_trophy = client.put(
            "/api/v1/me/wardrobe/equipped",
            headers=_auth(tok),
            json={"requestId": eq_rid, "outfitId": "star_trophy"},
        )
        assert ok_trophy.status_code == 200
        assert ok_trophy.json()["equippedOutfit"] == "star_trophy"
        assert ok_trophy.json()["trophy"]["unlocked"] is True

        # Idempotent replay & conflict on wardrobe equip.
        assert (
            client.put(
                "/api/v1/me/wardrobe/equipped",
                headers=_auth(tok),
                json={"requestId": eq_rid, "outfitId": "star_trophy"},
            ).status_code
            == 200
        )
        assert (
            client.put(
                "/api/v1/me/wardrobe/equipped",
                headers=_auth(tok),
                json={"requestId": eq_rid, "outfitId": "moon_collar"},
            ).status_code
            == 409
        )


def test_deadlock_retry_transient_1213_1205_and_exhaustion_503(
    isolated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify bounded retry on MySQL errno 1213/1205 and 503 SERVICE_UNAVAILABLE on exhaustion."""
    settings = _make_settings(isolated_mysql, db_deadlock_max_retries=3)
    auth_svc = AuthConsentService(
        settings,
        PasswordService(time_cost=1, memory_cost_kib=8192, parallelism=1),
        UnconfiguredEmailSender(),
        UnconfiguredWechatCodeVerifier(),
        UnconfiguredAppleIdentityTokenVerifier(),
    )
    svc = ActivityWardrobeService(settings, auth_svc)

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

    # Transient 1213 followed by success.
    attempts = {"n": 0}

    def _flaky_1213() -> str:
        attempts["n"] += 1
        if attempts["n"] == 1:
            raise _op_err(1213)
        return "recovered"

    assert svc._run_with_deadlock_retry(_FakeDB(), _flaky_1213) == "recovered"  # type: ignore[arg-type]
    assert attempts["n"] == 2

    # Persistent 1205 exhausts 3 attempts -> 503 retryable=True.
    exhaust_attempts = {"n": 0}

    def _always_1205() -> None:
        exhaust_attempts["n"] += 1
        raise _op_err(1205)

    with pytest.raises(ApiError) as exc_info:
        svc._run_with_deadlock_retry(_FakeDB(), _always_1205)  # type: ignore[arg-type]
    assert exc_info.value.status_code == 503
    assert exc_info.value.code == "SERVICE_UNAVAILABLE"
    assert exc_info.value.retryable is True
    assert exhaust_attempts["n"] == 3

    # Non-retryable OperationalError propagates immediately without retry.
    non_retry_attempts = {"n": 0}

    def _fatal_1054() -> None:
        non_retry_attempts["n"] += 1
        raise _op_err(1054)

    with pytest.raises(OperationalError):
        svc._run_with_deadlock_retry(_FakeDB(), _fatal_1054)  # type: ignore[arg-type]
    assert non_retry_attempts["n"] == 1


def test_t8_deleting_account_blocks_activity_and_wardrobe(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify T8: after deletion request, old tokens are rejected across all APP-11 endpoints."""
    settings = _make_settings(migrated_mysql)
    with TestClient(create_app(settings)) as client:
        tok, _, cv = _register_and_optionally_enable(client, "t8_act_user")
        assert (
            client.post(
                "/api/v1/workouts",
                headers=_auth(tok),
                json=_workout_payload(workout_id="w_t8_1", consent_version=cv),
            ).status_code
            == 200
        )
        del_acc = client.post(
            "/api/v1/account/deletion-requests",
            headers=_auth(tok),
            json={"requestId": _rid("dacc"), "confirmText": "DELETE", "policyVersion": POLICY_VER},
        )
        assert del_acc.status_code == 202

        assert (
            client.post(
                "/api/v1/workouts",
                headers=_auth(tok),
                json=_workout_payload(consent_version=cv),
            ).status_code
            == 401
        )
        assert (
            client.request(
                "DELETE",
                "/api/v1/workouts/w_t8_1",
                headers=_auth(tok),
                json={"requestId": _rid("del")},
            ).status_code
            == 401
        )
        assert (
            client.post(
                "/api/v1/sessions",
                headers=_auth(tok),
                json=_session_payload(consent_version=cv),
            ).status_code
            == 401
        )
        assert client.get("/api/v1/home/summary?day=2026-12-20", headers=_auth(tok)).status_code == 401
        assert (
            client.put(
                "/api/v1/me/wardrobe/equipped",
                headers=_auth(tok),
                json={"requestId": _rid("eq"), "outfitId": "cloud_cap"},
            ).status_code
            == 401
        )
