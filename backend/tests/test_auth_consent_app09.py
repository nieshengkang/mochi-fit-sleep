"""Integration & concurrency tests for APP-09 auth, consent, and deletion against MySQL 8.4."""

from __future__ import annotations

import logging
import os
import subprocess
import sys
import uuid
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path
from typing import Iterator

import pytest
from fastapi.testclient import TestClient

from app.config import Settings
from app.db import create_db_engine, create_session_factory
from app.deletion_worker import process_deletion
from app.logging_utils import redact_text
from app.main import create_app
from app.models import AccountDeletionRequest, WechatLoginChallenge
from app.ports import VerifiedAppleIdentity, VerifiedWechatIdentity
from app.time_utils import SHANGHAI_TZ, add_business_days_ms, utc_now_ms
from sqlalchemy import update
from tests.conftest import IsolatedMySQLTarget

BACKEND_ROOT = Path(__file__).resolve().parents[1]
POLICY_VER = "draft-v0.1-isolated"


def _rid(prefix: str = "req") -> str:
    return f"{prefix}_{uuid.uuid4().hex}"


def _hex64(seed: str) -> str:
    import hashlib

    return hashlib.sha256(seed.encode("utf-8")).hexdigest()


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
        "current_policy_version": POLICY_VER,
        "argon2_time_cost": 1,
        "argon2_memory_cost_kib": 8192,
        "argon2_parallelism": 1,
    }
    params.update(overrides)
    return Settings(**params)


class InMemoryEmailSender:
    def __init__(self) -> None:
        self.verifications: list[tuple[str, str, int]] = []
        self.resets: list[tuple[str, str, int]] = []

    def send_email_verification(self, to_email: str, token: str, expires_at_ms: int) -> None:
        self.verifications.append((to_email, token, expires_at_ms))

    def send_password_reset(self, to_email: str, token: str, expires_at_ms: int) -> None:
        self.resets.append((to_email, token, expires_at_ms))


class StubWechatVerifier:
    def __init__(self, mapping: dict[str, VerifiedWechatIdentity]) -> None:
        self._mapping = mapping

    def verify_code(self, wechat_code: str) -> VerifiedWechatIdentity:
        if wechat_code not in self._mapping:
            raise ValueError("Invalid code")
        return self._mapping[wechat_code]


class StubAppleVerifier:
    def __init__(self, mapping: dict[tuple[str, str], VerifiedAppleIdentity]) -> None:
        self._mapping = mapping

    def verify_identity_token(self, identity_token: str, nonce: str) -> VerifiedAppleIdentity:
        key = (identity_token, nonce)
        if key not in self._mapping:
            raise ValueError("Invalid apple token")
        return self._mapping[key]


@pytest.fixture()
def migrated_mysql(isolated_mysql: IsolatedMySQLTarget) -> Iterator[IsolatedMySQLTarget]:
    """Run fresh upgrade -> downgrade base -> upgrade head once per test module fixture."""
    _run_alembic(isolated_mysql, "upgrade", "head")
    yield isolated_mysql
    _run_alembic(isolated_mysql, "downgrade", "base")


def _auth(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def test_alembic_roundtrip_and_ascii_bin_case_sensitivity(
    isolated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify 0001 upgrade -> downgrade base -> upgrade 0001 and ascii_bin collations."""
    _run_alembic(isolated_mysql, "upgrade", "0001_auth_consent_core")
    with isolated_mysql.app_connect() as conn:
        with conn.cursor() as cur:
            cur.execute("SHOW TABLES")
            tables = {row[0] for row in cur.fetchall()}
            expected = {
                "alembic_version",
                "accounts",
                "account_sessions",
                "account_consents",
                "account_wardrobes",
                "account_rewards",
                "idempotency_records",
                "account_deletion_requests",
                "account_credentials",
                "external_identities",
                "wechat_login_challenges",
                "one_time_auth_tokens",
            }
            assert tables == expected
            cur.execute(
                """
                SELECT TABLE_NAME, COLUMN_NAME, COLLATION_NAME
                FROM information_schema.COLUMNS
                WHERE TABLE_SCHEMA = %s
                  AND (TABLE_NAME, COLUMN_NAME) IN (
                    ('accounts', 'account_id'),
                    ('idempotency_records', 'request_id'),
                    ('external_identities', 'provider_subject'),
                    ('account_deletion_requests', 'status_token_hash')
                  )
                """,
                (isolated_mysql.app_db,),
            )
            collations = {(r[0], r[1]): r[2] for r in cur.fetchall()}
            assert collations == {
                ("accounts", "account_id"): "ascii_bin",
                ("idempotency_records", "request_id"): "ascii_bin",
                ("external_identities", "provider_subject"): "ascii_bin",
                ("account_deletion_requests", "status_token_hash"): "ascii_bin",
            }

    _run_alembic(isolated_mysql, "downgrade", "base")
    with isolated_mysql.app_connect() as conn:
        with conn.cursor() as cur:
            cur.execute("SHOW TABLES")
            remaining = {row[0] for row in cur.fetchall()}
            assert remaining <= {"alembic_version"}

    _run_alembic(isolated_mysql, "upgrade", "0001_auth_consent_core")
    _run_alembic(isolated_mysql, "downgrade", "base")


def test_all_auth_channels_fail_closed_by_default(migrated_mysql: IsolatedMySQLTarget) -> None:
    """With default Settings flags (all false), every auth & delivery channel returns 503."""
    settings = _make_settings(migrated_mysql)
    assert settings.auth_password_enabled is False
    assert settings.auth_wechat_enabled is False
    assert settings.auth_apple_enabled is False
    assert settings.email_delivery_enabled is False

    with TestClient(create_app(settings)) as client:
        calls = [
            (
                "/api/v1/auth/password/register",
                {
                    "requestId": _rid(),
                    "username": "user_closed",
                    "password": "StrongPassword!1",
                    "acceptedPolicyVersion": POLICY_VER,
                },
            ),
            (
                "/api/v1/auth/password/login",
                {"username": "user_closed", "password": "StrongPassword!1"},
            ),
            ("/api/v1/auth/password/reset/request", {"email": "a@example.com"}),
            (
                "/api/v1/auth/wechat/challenges",
                {"requestId": _rid(), "deviceBindingHash": _hex64("dev-1")},
            ),
            (
                "/api/v1/auth/apple/exchange",
                {
                    "identityToken": "x" * 24,
                    "nonce": "n" * 24,
                    "acceptedPolicyVersion": POLICY_VER,
                },
            ),
        ]
        for path, body in calls:
            resp = client.post(path, json=body)
            assert resp.status_code == 503, path
            assert resp.json()["error"]["code"] == "AUTH_CHANNEL_DISABLED"


def test_password_register_login_lockout_change_and_anti_enumeration(
    migrated_mysql: IsolatedMySQLTarget,
    caplog: pytest.LogCaptureFixture,
) -> None:
    """Verify Argon2id signup (saveEnabled=false), anti-enum, lockout, and session revocation."""
    secret_pw = "MochiStrongPass#2026"
    new_pw = "MochiNewStrongPass#99"
    settings = _make_settings(
        migrated_mysql,
        auth_password_enabled=True,
        login_max_failures=3,
        login_lockout_seconds=120,
    )
    with caplog.at_level(logging.INFO, logger="mochi"):
        with TestClient(create_app(settings)) as client:
            # Spoofed accountId must be rejected by strict schema validation.
            bad = client.post(
                "/api/v1/auth/password/register",
                json={
                    "requestId": _rid(),
                    "username": "mochi_alpha",
                    "password": secret_pw,
                    "acceptedPolicyVersion": POLICY_VER,
                    "accountId": "acc_spoofed",
                },
            )
            assert bad.status_code == 400
            assert bad.json()["error"]["code"] == "VALIDATION_ERROR"

            # Policy version mismatch fails closed.
            mismatch = client.post(
                "/api/v1/auth/password/register",
                json={
                    "requestId": _rid(),
                    "username": "mochi_alpha",
                    "password": secret_pw,
                    "acceptedPolicyVersion": "old-v0",
                },
            )
            assert mismatch.status_code == 409
            assert mismatch.json()["error"]["code"] == "POLICY_VERSION_MISMATCH"

            # Successful signup defaults to saveEnabled=false, consentVersion=1, moon_collar only.
            reg = client.post(
                "/api/v1/auth/password/register",
                json={
                    "requestId": _rid(),
                    "username": "Mochi_Alpha",
                    "password": secret_pw,
                    "acceptedPolicyVersion": POLICY_VER,
                },
            )
            assert reg.status_code == 201
            reg_body = reg.json()
            token1 = reg_body["sessionToken"]
            assert reg_body["isNewAccount"] is True
            assert reg_body["consent"]["saveEnabled"] is False
            assert reg_body["consent"]["consentVersion"] == 1
            assert reg_body["wardrobe"]["equippedOutfit"] == "moon_collar"
            assert "star_trophy" not in reg_body["wardrobe"]["unlockedOutfits"]

            # Duplicate username (case-insensitive username_norm) rejected.
            dup = client.post(
                "/api/v1/auth/password/register",
                json={
                    "requestId": _rid(),
                    "username": "mochi_alpha",
                    "password": secret_pw,
                    "acceptedPolicyVersion": POLICY_VER,
                },
            )
            assert dup.status_code == 409
            assert dup.json()["error"]["code"] == "USERNAME_TAKEN"

            # Unknown user vs wrong password produce identical status & message (anti-enumeration).
            r_unknown = client.post(
                "/api/v1/auth/password/login",
                json={"username": "no_such_user", "password": "WrongPassword!"},
            )
            r_wrong = client.post(
                "/api/v1/auth/password/login",
                json={"username": "mochi_alpha", "password": "WrongPassword!"},
            )
            assert r_unknown.status_code == r_wrong.status_code == 401
            assert r_unknown.json()["error"] == r_wrong.json()["error"]

            # Two more wrong attempts trigger 429 lockout (max=3).
            r2 = client.post(
                "/api/v1/auth/password/login",
                json={"username": "mochi_alpha", "password": "WrongPassword!"},
            )
            assert r2.status_code == 401
            r3 = client.post(
                "/api/v1/auth/password/login",
                json={"username": "mochi_alpha", "password": "WrongPassword!"},
            )
            assert r3.status_code == 429
            assert r3.json()["error"]["code"] == "AUTH_ACCOUNT_LOCKED"

            # Even correct password is blocked while locked.
            r_locked = client.post(
                "/api/v1/auth/password/login",
                json={"username": "mochi_alpha", "password": secret_pw},
            )
            assert r_locked.status_code == 429

            # Password change from valid session clears lockout and revokes ALL sessions.
            chg_rid = _rid("chg")
            chg = client.post(
                "/api/v1/auth/password/change",
                headers=_auth(token1),
                json={
                    "requestId": chg_rid,
                    "currentPassword": secret_pw,
                    "newPassword": new_pw,
                },
            )
            assert chg.status_code == 200
            assert client.get("/api/v1/me", headers=_auth(token1)).status_code == 401

            # Old password rejected; new password succeeds immediately.
            assert (
                client.post(
                    "/api/v1/auth/password/login",
                    json={"username": "mochi_alpha", "password": secret_pw},
                ).status_code
                == 401
            )
            login_ok = client.post(
                "/api/v1/auth/password/login",
                json={"username": "mochi_alpha", "password": new_pw},
            )
            assert login_ok.status_code == 200
            token2 = login_ok.json()["sessionToken"]

            # Logout idempotency: same requestId replays 200; altered requestId returns 401.
            out_rid = _rid("out")
            assert (
                client.post("/api/v1/auth/logout", headers=_auth(token2), json={"requestId": out_rid}).status_code
                == 200
            )
            assert (
                client.post("/api/v1/auth/logout", headers=_auth(token2), json={"requestId": out_rid}).status_code
                == 200
            )
            assert (
                client.post("/api/v1/auth/logout", headers=_auth(token2), json={"requestId": _rid("out")}).status_code
                == 401
            )

    assert secret_pw not in caplog.text
    assert new_pw not in caplog.text
    assert token1 not in caplog.text
    assert token2 not in caplog.text
    assert "$argon2id$" not in caplog.text


@pytest.mark.parametrize("operation", ["change_password", "cleanup"])
def test_login_rechecks_credential_after_password_verification(
    migrated_mysql: IsolatedMySQLTarget, monkeypatch: pytest.MonkeyPatch, operation: str
) -> None:
    """D5: superseded credentials cannot issue a session or overwrite the new hash."""
    settings = _make_settings(migrated_mysql, auth_password_enabled=True)
    with TestClient(create_app(settings)) as api, TestClient(create_app(settings)) as other:
        login = {"username": "login_interleaved", "password": "PreviousPass#123"}
        account = api.post("/api/v1/auth/password/register", json={
            "requestId": _rid(), "acceptedPolicyVersion": POLICY_VER, **login,
        }).json()
        headers = _auth(account["sessionToken"])
        passwords = api.app.state.auth_service._passwords
        verify = passwords.verify_password

        def commit_between_reads(encoded: str, raw: str) -> bool:
            assert verify(encoded, raw)
            if operation == "change_password":
                assert other.post("/api/v1/auth/password/change", headers=headers, json={
                    "requestId": _rid(), "currentPassword": raw, "newPassword": "NewPass#456",
                }).status_code == 200
            else:
                response = other.post("/api/v1/account/deletion-requests", headers=headers, json={
                    "requestId": _rid(), "confirmText": "DELETE", "policyVersion": POLICY_VER,
                })
                assert response.status_code == 202
                assert process_deletion(
                    other.app.state.session_factory, settings, response.json()["deletionRequestId"],
                    enable_isolated_rehearsal=True,
                )
            return True

        monkeypatch.setattr(passwords, "verify_password", commit_between_reads)
        monkeypatch.setattr(passwords, "needs_rehash", lambda encoded: True)
        stale = api.post("/api/v1/auth/password/login", json=login)
        assert stale.status_code == 401
        assert stale.json()["error"]["code"] == "AUTH_INVALID_CREDENTIALS"
        assert other.get("/api/v1/me", headers=headers).status_code == 401
        assert other.post("/api/v1/auth/password/login", json=login).status_code == 401
        if operation == "change_password":
            assert other.post("/api/v1/auth/password/login", json={
                **login, "password": "NewPass#456",
            }).status_code == 200


@pytest.mark.parametrize("operation", ["logout", "same_request"])
def test_consent_write_observes_commit_during_account_lock_wait(
    migrated_mysql: IsolatedMySQLTarget, monkeypatch: pytest.MonkeyPatch, operation: str
) -> None:
    """A second connection commits after token lookup but before the writer gets the lock."""
    settings = _make_settings(migrated_mysql, auth_password_enabled=True)
    with TestClient(create_app(settings)) as api, TestClient(create_app(settings)) as other:
        login = {"username": "consent_interleaved", "password": "ConsentPass#123"}
        reg = api.post("/api/v1/auth/password/register", json={
            "requestId": _rid(), "acceptedPolicyVersion": POLICY_VER, **login,
        }).json()
        headers = _auth(reg["sessionToken"])
        data = {
            "requestId": _rid(), "saveEnabled": True, "expectedConsentVersion": 1,
            "policyVersion": POLICY_VER,
        }
        service = api.app.state.auth_service
        lock = service._lock_consent_and_account
        committed = []

        def commit_before_lock(db, account_id):
            if operation == "logout":
                first = other.post("/api/v1/auth/logout", headers=headers, json={"requestId": _rid()})
            else:
                first = other.put("/api/v1/me/consent", headers=headers, json=data)
            assert first.status_code == 200
            committed.append(first.json())
            return lock(db, account_id)

        monkeypatch.setattr(service, "_lock_consent_and_account", commit_before_lock)
        result = api.put("/api/v1/me/consent", headers=headers, json=data)
        assert len(committed) == 1
        if operation == "logout":
            assert result.status_code == 401
            assert result.json()["error"]["code"] == "SESSION_INVALID"
        else:
            assert result.status_code == 200
            assert result.json() == committed[0]
        current = other.post("/api/v1/auth/password/login", json=login).json()["consent"]
        assert current["consentVersion"] == (1 if operation == "logout" else 2)


def test_email_bind_verify_and_password_reset_single_use(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify email ownership, uniqueness, non-enumerating reset, replay denial, and revocation."""
    email_sender = InMemoryEmailSender()
    settings = _make_settings(
        migrated_mysql,
        auth_password_enabled=True,
        email_delivery_enabled=True,
    )
    with TestClient(create_app(settings, email_sender=email_sender)) as client:
        a = client.post(
            "/api/v1/auth/password/register",
            json={
                "requestId": _rid(),
                "username": "email_user_a",
                "password": "PasswordA#123",
                "acceptedPolicyVersion": POLICY_VER,
            },
        ).json()
        b = client.post(
            "/api/v1/auth/password/register",
            json={
                "requestId": _rid(),
                "username": "email_user_b",
                "password": "PasswordB#123",
                "acceptedPolicyVersion": POLICY_VER,
            },
        ).json()

        bind_a = client.post(
            "/api/v1/me/email/bind-request",
            headers=_auth(a["sessionToken"]),
            json={"requestId": _rid(), "email": "OwnerA@Example.com"},
        )
        assert bind_a.status_code == 202
        assert "token" not in bind_a.text.lower()
        assert len(email_sender.verifications) == 1
        verify_token = email_sender.verifications[0][1]

        # Verify succeeds once; replay fails.
        assert (
            client.post("/api/v1/me/email/verify", json={"verifyToken": verify_token}).status_code
            == 200
        )
        assert (
            client.post("/api/v1/me/email/verify", json={"verifyToken": verify_token}).status_code
            == 400
        )

        # Account B cannot bind A's verified email.
        hijack = client.post(
            "/api/v1/me/email/bind-request",
            headers=_auth(b["sessionToken"]),
            json={"requestId": _rid(), "email": "ownera@example.com"},
        )
        assert hijack.status_code == 409

        # Unknown email reset returns identical 202 without sending email.
        unknown_reset = client.post(
            "/api/v1/auth/password/reset/request",
            json={"email": "nobody@example.com"},
        )
        assert unknown_reset.status_code == 202
        assert len(email_sender.resets) == 0

        # Verified email reset sends exactly one token (never in HTTP body).
        known_reset = client.post(
            "/api/v1/auth/password/reset/request",
            json={"email": "ownera@example.com"},
        )
        assert known_reset.status_code == 202
        assert known_reset.json() == unknown_reset.json()
        assert len(email_sender.resets) == 1
        reset_token = email_sender.resets[0][1]

        confirm = client.post(
            "/api/v1/auth/password/reset/confirm",
            json={
                "requestId": _rid(),
                "resetToken": reset_token,
                "newPassword": "ResetPasswordA#456",
            },
        )
        assert confirm.status_code == 200
        # Replay denied and old session revoked.
        assert (
            client.post(
                "/api/v1/auth/password/reset/confirm",
                json={
                    "requestId": _rid(),
                    "resetToken": reset_token,
                    "newPassword": "ResetPasswordA#789",
                },
            ).status_code
            == 400
        )
        assert client.get("/api/v1/me", headers=_auth(a["sessionToken"])).status_code == 401
        # B's session remains untouched.
        assert client.get("/api/v1/me", headers=_auth(b["sessionToken"])).status_code == 200


def test_consent_idempotency_case_sensitivity_and_concurrent_t3(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify requestId replay/conflict, ascii_bin case sensitivity, and concurrent consent lock."""
    settings = _make_settings(migrated_mysql, auth_password_enabled=True)
    with TestClient(create_app(settings)) as client:
        reg = client.post(
            "/api/v1/auth/password/register",
            json={
                "requestId": _rid(),
                "username": "consent_user",
                "password": "ConsentPass#123",
                "acceptedPolicyVersion": POLICY_VER,
            },
        ).json()
        token = reg["sessionToken"]

        # Same requestId different case must NOT collide under ascii_bin.
        rid_lower = "case_req_0123456789abcdef"
        rid_upper = "CASE_REQ_0123456789ABCDEF"
        r1 = client.put(
            "/api/v1/me/consent",
            headers=_auth(token),
            json={
                "requestId": rid_lower,
                "saveEnabled": True,
                "policyVersion": POLICY_VER,
                "expectedConsentVersion": 1,
            },
        )
        assert r1.status_code == 200
        assert r1.json()["saveEnabled"] is True
        assert r1.json()["consentVersion"] == 2

        # Replay identical payload returns same snapshot without incrementing version.
        r1_replay = client.put(
            "/api/v1/me/consent",
            headers=_auth(token),
            json={
                "requestId": rid_lower,
                "saveEnabled": True,
                "policyVersion": POLICY_VER,
                "expectedConsentVersion": 1,
            },
        )
        assert r1_replay.status_code == 200
        assert r1_replay.json()["consentVersion"] == 2

        # Same requestId with different payload returns 409 IDEMPOTENCY_CONFLICT.
        r1_conflict = client.put(
            "/api/v1/me/consent",
            headers=_auth(token),
            json={
                "requestId": rid_lower,
                "saveEnabled": False,
                "policyVersion": POLICY_VER,
                "expectedConsentVersion": 1,
            },
        )
        assert r1_conflict.status_code == 409
        assert r1_conflict.json()["error"]["code"] == "IDEMPOTENCY_CONFLICT"

        # Upper-case requestId executes as a distinct operation and withdraws consent.
        r2 = client.put(
            "/api/v1/me/consent",
            headers=_auth(token),
            json={
                "requestId": rid_upper,
                "saveEnabled": False,
                "policyVersion": POLICY_VER,
                "expectedConsentVersion": 2,
            },
        )
        assert r2.status_code == 200
        assert r2.json()["saveEnabled"] is False
        assert r2.json()["consentVersion"] == 3

        # Concurrent dual-connection update expecting version 3: exactly one wins, one gets 409.
        def _attempt(enable: bool) -> int:
            with TestClient(create_app(settings)) as c:
                return c.put(
                    "/api/v1/me/consent",
                    headers=_auth(token),
                    json={
                        "requestId": _rid("race"),
                        "saveEnabled": enable,
                        "policyVersion": POLICY_VER,
                        "expectedConsentVersion": 3,
                    },
                ).status_code

        with ThreadPoolExecutor(max_workers=2) as pool:
            statuses = sorted(pool.map(_attempt, [True, False]))
        assert statuses == [200, 409]

        # Re-enabling without expectedConsentVersion is never locked out.
        reopen = client.put(
            "/api/v1/me/consent",
            headers=_auth(token),
            json={
                "requestId": _rid("open"),
                "saveEnabled": True,
                "policyVersion": POLICY_VER,
            },
        )
        assert reopen.status_code == 200
        assert reopen.json()["saveEnabled"] is True
        assert reopen.json()["consentVersion"] == 5


def test_deletion_revokes_all_sessions_and_scopes_status_token_t8(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify T8 deletion SLA, session revocation, and single-purpose statusToken isolation."""
    # Verify 15 Asia/Shanghai business days skips weekends deterministically (2026-12-18 Fri -> 2027-01-08 Fri).
    fri = int(datetime(2026, 12, 18, 10, 0, tzinfo=SHANGHAI_TZ).astimezone(timezone.utc).timestamp() * 1000)
    due = datetime.fromtimestamp(add_business_days_ms(fri, 15) / 1000.0, tz=timezone.utc).astimezone(SHANGHAI_TZ)
    assert due.strftime("%Y-%m-%d") == "2027-01-08"

    settings = _make_settings(migrated_mysql, auth_password_enabled=True)
    with TestClient(create_app(settings)) as client:
        a = client.post(
            "/api/v1/auth/password/register",
            json={
                "requestId": _rid(),
                "username": "del_user_a",
                "password": "DeletePassA#123",
                "acceptedPolicyVersion": POLICY_VER,
            },
        ).json()
        b = client.post(
            "/api/v1/auth/password/register",
            json={
                "requestId": _rid(),
                "username": "del_user_b",
                "password": "DeletePassB#123",
                "acceptedPolicyVersion": POLICY_VER,
            },
        ).json()
        tok_a = a["sessionToken"]
        tok_b = b["sessionToken"]

        # Second session for A must also be revoked by deletion.
        tok_a2 = client.post(
            "/api/v1/auth/password/login",
            json={"username": "del_user_a", "password": "DeletePassA#123"},
        ).json()["sessionToken"]

        # Concurrent deletion calls with A's two sessions: exactly one succeeds (202).
        def _del(tok: str) -> tuple[int, dict]:
            with TestClient(create_app(settings)) as c:
                resp = c.post(
                    "/api/v1/account/deletion-requests",
                    headers=_auth(tok),
                    json={
                        "requestId": _rid("del"),
                        "confirmText": "DELETE",
                        "policyVersion": POLICY_VER,
                    },
                )
                return resp.status_code, resp.json()

        with ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(_del, [tok_a, tok_a2]))
        codes = sorted(r[0] for r in results)
        assert codes[0] == 202
        assert codes[1] in {401, 409}
        win = next(r[1] for r in results if r[0] == 202)
        del_id = win["deletionRequestId"]
        status_token = win["statusToken"]

        # Both old session tokens are invalid; login is blocked with 409 ACCOUNT_DELETING.
        assert client.get("/api/v1/me", headers=_auth(tok_a)).status_code == 401
        assert client.get("/api/v1/me", headers=_auth(tok_a2)).status_code == 401
        assert (
            client.post(
                "/api/v1/auth/password/login",
                json={"username": "del_user_a", "password": "DeletePassA#123"},
            ).status_code
            == 409
        )

        # statusToken works ONLY on GET /deletion-requests/{del_id}; rejected on /me & B's ID.
        assert (
            client.get(
                f"/api/v1/account/deletion-requests/{del_id}",
                headers=_auth(status_token),
            ).status_code
            == 200
        )
        assert client.get("/api/v1/me", headers=_auth(status_token)).status_code == 401
        assert (
            client.get(
                f"/api/v1/account/deletion-requests/{del_id}",
                headers=_auth(tok_b),
            ).status_code
            == 401
        )
        assert client.get("/api/v1/me", headers=_auth(tok_b)).status_code == 200

        # Once completed, statusToken is rejected.
        engine = create_db_engine(settings)
        sf = create_session_factory(engine)
        try:
            with sf() as db:
                with db.begin():
                    db.execute(
                        update(AccountDeletionRequest)
                        .where(AccountDeletionRequest.deletion_request_id == del_id)
                        .values(status="completed", completed_at_ms=utc_now_ms())
                    )
        finally:
            engine.dispose()
        assert (
            client.get(
                f"/api/v1/account/deletion-requests/{del_id}",
                headers=_auth(status_token),
            ).status_code
            == 401
        )


def test_wechat_challenge_concurrency_device_binding_and_no_auto_merge(
    migrated_mysql: IsolatedMySQLTarget,
) -> None:
    """Verify WeChat challenge lifecycle, dual-connection single consume, and Apple isolation."""
    wx_verifier = StubWechatVerifier(
        {
            "code_u1": VerifiedWechatIdentity(open_id="oID_Case_A", union_id="shared_union"),
            "code_u2": VerifiedWechatIdentity(open_id="oID_Case_a", union_id="shared_union"),
        }
    )
    apple_verifier = StubAppleVerifier(
        {("apple.tok.1234567890", "nonce_0123456789abcdef"): VerifiedAppleIdentity(sub="apple_sub_1")}
    )
    settings = _make_settings(
        migrated_mysql,
        auth_wechat_enabled=True,
        auth_apple_enabled=True,
    )
    dev1 = _hex64("device-1")
    dev2 = _hex64("device-2")

    with TestClient(create_app(settings, wechat_verifier=wx_verifier, apple_verifier=apple_verifier)) as client:
        c1 = client.post(
            "/api/v1/auth/wechat/challenges",
            json={"requestId": _rid(), "deviceBindingHash": dev1},
        ).json()
        assert (
            client.post(
                f"/api/v1/auth/wechat/challenges/{c1['challengeId']}/confirm",
                json={"wechatCode": "code_u1"},
            ).status_code
            == 200
        )

        # Wrong device binding hash rejected.
        wrong_dev = client.post(
            "/api/v1/auth/wechat/exchange",
            json={
                "challengeId": c1["challengeId"],
                "challengeSecret": c1["challengeSecret"],
                "deviceBindingHash": dev2,
                "acceptedPolicyVersion": POLICY_VER,
            },
        )
        assert wrong_dev.status_code == 409

        # Dual-connection concurrent exchange: exactly 1 succeeds, 1 gets 409.
        def _ex(_: int) -> tuple[int, dict]:
            with TestClient(create_app(settings, wechat_verifier=wx_verifier)) as c:
                r = c.post(
                    "/api/v1/auth/wechat/exchange",
                    json={
                        "challengeId": c1["challengeId"],
                        "challengeSecret": c1["challengeSecret"],
                        "deviceBindingHash": dev1,
                        "acceptedPolicyVersion": POLICY_VER,
                    },
                )
                return r.status_code, r.json()

        with ThreadPoolExecutor(max_workers=2) as pool:
            ex_results = list(pool.map(_ex, [1, 2]))
        assert sorted(r[0] for r in ex_results) == [200, 409]
        acc_u1 = next(r[1]["accountId"] for r in ex_results if r[0] == 200)

        # Second open_id differing only in case, with SAME union_id, must create a SEPARATE account (D4).
        c2 = client.post(
            "/api/v1/auth/wechat/challenges",
            json={"requestId": _rid(), "deviceBindingHash": dev1},
        ).json()
        client.post(
            f"/api/v1/auth/wechat/challenges/{c2['challengeId']}/confirm",
            json={"wechatCode": "code_u2"},
        )
        u2_resp = client.post(
            "/api/v1/auth/wechat/exchange",
            json={
                "challengeId": c2["challengeId"],
                "challengeSecret": c2["challengeSecret"],
                "deviceBindingHash": dev1,
                "acceptedPolicyVersion": POLICY_VER,
            },
        )
        assert u2_resp.status_code == 200
        assert u2_resp.json()["accountId"] != acc_u1

        # Cancelled challenge cannot be exchanged.
        c3 = client.post(
            "/api/v1/auth/wechat/challenges",
            json={"requestId": _rid(), "deviceBindingHash": dev1},
        ).json()
        assert (
            client.post(
                f"/api/v1/auth/wechat/challenges/{c3['challengeId']}/cancel",
                json={"challengeSecret": c3["challengeSecret"], "deviceBindingHash": dev1},
            ).status_code
            == 200
        )
        assert (
            client.post(
                f"/api/v1/auth/wechat/exchange",
                json={
                    "challengeId": c3["challengeId"],
                    "challengeSecret": c3["challengeSecret"],
                    "deviceBindingHash": dev1,
                    "acceptedPolicyVersion": POLICY_VER,
                },
            ).status_code
            == 409
        )

        # Expired challenge cannot be confirmed.
        c4 = client.post(
            "/api/v1/auth/wechat/challenges",
            json={"requestId": _rid(), "deviceBindingHash": dev1},
        ).json()
        engine = create_db_engine(settings)
        sf = create_session_factory(engine)
        try:
            with sf() as db:
                with db.begin():
                    db.execute(
                        update(WechatLoginChallenge)
                        .where(WechatLoginChallenge.challenge_id == c4["challengeId"])
                        .values(expires_at_ms=utc_now_ms() - 1000)
                    )
        finally:
            engine.dispose()
        assert (
            client.post(
                f"/api/v1/auth/wechat/challenges/{c4['challengeId']}/confirm",
                json={"wechatCode": "code_u1"},
            ).status_code
            == 409
        )

        # Apple identity exchange creates an isolated account; bad token returns 401.
        bad_apple = client.post(
            "/api/v1/auth/apple/exchange",
            json={
                "identityToken": "invalid.token.here",
                "nonce": "nonce_0123456789abcdef",
                "acceptedPolicyVersion": POLICY_VER,
            },
        )
        assert bad_apple.status_code == 401
        ok_apple = client.post(
            "/api/v1/auth/apple/exchange",
            json={
                "identityToken": "apple.tok.1234567890",
                "nonce": "nonce_0123456789abcdef",
                "acceptedPolicyVersion": POLICY_VER,
            },
        )
        assert ok_apple.status_code == 200
        assert ok_apple.json()["accountId"] not in {acc_u1, u2_resp.json()["accountId"]}
        assert ok_apple.json()["consent"]["saveEnabled"] is False


def test_first_external_login_race_rolls_back_and_allows_retry(
    migrated_mysql: IsolatedMySQLTarget, monkeypatch: pytest.MonkeyPatch
) -> None:
    """D4: separate verified sign-ins can race for the same provider subject."""
    settings = _make_settings(migrated_mysql, auth_apple_enabled=True)
    inputs = [
        {
            "identityToken": f"apple.login.{n}.0123456789",
            "nonce": f"nonce_{n}_0123456789abcdef",
            "acceptedPolicyVersion": POLICY_VER,
        }
        for n in range(3)
    ]
    verifier = StubAppleVerifier({
        (data["identityToken"], data["nonce"]): VerifiedAppleIdentity(sub="shared_subject")
        for data in inputs
    })
    endpoint = "/api/v1/auth/apple/exchange"
    with (
        TestClient(create_app(settings, apple_verifier=verifier), raise_server_exceptions=False) as api,
        TestClient(create_app(settings, apple_verifier=verifier)) as other,
    ):
        service = api.app.state.auth_service
        create_account = service._init_new_account
        winners = []

        def commit_after_lookup(db, policy_version, now_ms):
            winner = other.post(endpoint, json=inputs[1])
            assert winner.status_code == 200
            winners.append(winner.json()["accountId"])
            return create_account(db, policy_version, now_ms)

        with monkeypatch.context() as patch:
            patch.setattr(service, "_init_new_account", commit_after_lookup)
            result = api.post(endpoint, json=inputs[0])
        assert len(winners) == 1
        assert result.status_code == 503
        error = result.json()["error"]
        assert error["code"] == "SERVICE_UNAVAILABLE" and error["retryable"]
        assert "shared_subject" not in result.text
        retry = api.post(endpoint, json=inputs[2])
        assert retry.status_code == 200
        assert retry.json()["accountId"] == winners[0] and not retry.json()["isNewAccount"]
        with api.app.state.engine.connect() as conn:
            assert conn.exec_driver_sql("SELECT COUNT(*) FROM accounts").scalar_one() == 1
            assert conn.exec_driver_sql("SELECT COUNT(*) FROM external_identities").scalar_one() == 1


def test_extended_auth_secret_redaction() -> None:
    raw = (
        "newPassword=abc statusToken=def resetToken=ghi "
        "challengeSecret=jkl identityToken=mno Authorization: Bearer secret.jwt.sig"
    )
    masked = redact_text(raw)
    for leaked in ("abc", "def", "ghi", "jkl", "mno", "secret.jwt.sig"):
        assert leaked not in masked
