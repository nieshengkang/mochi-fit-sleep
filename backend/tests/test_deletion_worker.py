"""Rehearse real accepted requests against disposable MySQL. No external identity service."""

from concurrent.futures import ThreadPoolExecutor
from threading import Barrier

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import event, func, select, update
from sqlalchemy.exc import OperationalError

from app import deletion_worker as worker
from app.db import create_db_engine, create_session_factory
from app.main import create_app
from app.models import (
    Account, AccountDeletionRequest, AccountReward, Base, ExternalIdentity,
    IdempotencyRecord, Journal, OneTimeAuthToken, SleepSession, WechatLoginChallenge, Workout,
)
from app.time_utils import utc_now_ms
from tests.test_auth_consent_app09 import (
    POLICY_VER, _auth, _hex64, _make_settings, _rid, migrated_mysql,
)


def _register(client, username):
    res = client.post(
        "/api/v1/auth/password/register",
        json={
            "requestId": _rid(),
            "username": username,
            "password": "CleanupFixture#123",
            "acceptedPolicyVersion": POLICY_VER,
        },
    )
    assert res.status_code in (200, 201)
    return res.json()


def _seed(db, owner):
    # Reuse activity IDs and union IDs across owners to catch cross-account deletion.
    now = utc_now_ms()
    common = dict(
        account_id=owner, start_at_ms=now - 300000, ended_at_ms=now,
        activity_day="2026-12-26", seconds=300, end_reason="manual",
        consent_version=1, confirmed_at_ms=now,
    )
    db.add_all([
        Workout(**common, workout_id="same", type="walk", total_sec=600),
        SleepSession(**common, session_id="same", track_id="rain", total_sec=900),
        Journal(
            account_id=owner, journal_id="same", wake_day="2026-12-26",
            mood="fine", consent_version=1, created_at_ms=now, updated_at_ms=now,
            deleted_at_ms=now,
        ),
        AccountReward(
            account_id=owner, reward_code="star_trophy", source_kind="workout",
            source_record_id="same", granted_at_ms=now,
        ),
        ExternalIdentity(
            account_id=owner, provider="wechat_miniapp", provider_subject=owner,
            union_id="same", created_at_ms=now,
        ),
        OneTimeAuthToken(
            account_id=owner, purpose="email_verify", target_email_norm="x@example.invalid",
            token_hash=_hex64(owner), expires_at_ms=now + 60000, created_at_ms=now,
        ),
        IdempotencyRecord(
            account_id=owner, operation_type="workout", request_id="same",
            payload_sha256=_hex64(owner), response_status=200,
            response_body_json={"private": owner}, created_at_ms=now,
        ),
    ])
    for consumed in (False, True):
        db.add(WechatLoginChallenge(
            challenge_id=_rid(), challenge_secret_hash=_hex64(_rid()),
            device_binding_hash=_hex64(_rid()), status="consumed" if consumed else "confirmed",
            confirmed_open_id=owner, confirmed_union_id="same",
            consumed_account_id=owner if consumed else None,
            created_at_ms=now, updated_at_ms=now, expires_at_ms=now + 60000,
        ))


@pytest.fixture()
def setup_request(migrated_mysql):
    settings = _make_settings(migrated_mysql, auth_password_enabled=True)
    engine = create_db_engine(settings)
    sessions = create_session_factory(engine)
    try:
        with TestClient(create_app(settings)) as client:
            a = _register(client, "purge_a")
            b = _register(client, "purge_b")
            with sessions.begin() as db:
                for user in (a, b):
                    _seed(db, user["accountId"])
            res = client.post(
                "/api/v1/account/deletion-requests",
                headers=_auth(a["sessionToken"]),
                json={"requestId": _rid(), "confirmText": "DELETE", "policyVersion": POLICY_VER},
            )
            assert res.status_code == 202
            yield settings, sessions, client, a, b, res.json()
    finally:
        engine.dispose()


def _counts(db, owner):
    counts = {}
    for table in Base.metadata.tables.values():
        if table.name in {"accounts", "account_deletion_requests"}:
            continue
        key = (table.c.confirmed_open_id if table.name == "wechat_login_challenges"
               else table.c.account_id)
        counts[table.name] = db.scalar(select(func.count()).select_from(table).where(key == owner))
    return counts


def test_worker_fail_closed(setup_request):
    settings, sessions, _, a, _, request = setup_request
    rid = request["deletionRequestId"]
    with pytest.raises(worker.DeletionError, match="disabled"):
        worker.process_deletion(sessions, settings, rid)
    for overrides in ({"env": "local"}, {"db_name": "other"}, {"current_policy_version": "future"}):
        with pytest.raises(worker.DeletionError, match="disabled"):
            worker.process_deletion(
                sessions, settings.model_copy(update=overrides), rid, enable_isolated_rehearsal=True
            )
    with pytest.raises(worker.DeletionError, match="Unknown"):
        worker.process_deletion(sessions, settings, _rid(), enable_isolated_rehearsal=True)
    with pytest.raises(worker.DeletionError, match="Mismatched"):
        worker.process_deletion(
            sessions, settings.model_copy(update={"db_user": "other"}), rid,
            enable_isolated_rehearsal=True,
        )
    with sessions.begin() as db:
        db.execute(update(Account).where(Account.account_id == a["accountId"]).values(status="active"))
    with pytest.raises(worker.DeletionError, match="Ineligible"):
        worker.process_deletion(sessions, settings, rid, enable_isolated_rehearsal=True)
    with sessions() as db:
        assert db.scalar(select(AccountDeletionRequest.status)) == "pending"
        assert all(_counts(db, a["accountId"]).values())


def test_atomic_recovery_and_concurrent_replay(setup_request):
    settings, sessions, client, a, b, request = setup_request
    rid = request["deletionRequestId"]
    status_url = f"/api/v1/account/deletion-requests/{rid}"
    status_headers = _auth(request["statusToken"])
    with sessions() as db:
        before = [_counts(db, u["accountId"]) for u in (a, b)]
        assert all(all(c.values()) and len(c) == 12 for c in before)
        engine = db.get_bind()

    def run():
        return worker.process_deletion(sessions, settings, rid, enable_isolated_rehearsal=True)

    # Interrupt the final DELETE after the earlier tables have been touched.
    def interrupt(conn, cursor, statement, params, context, many):
        if statement.startswith("DELETE FROM account_consents"):
            raise OperationalError(statement, params, RuntimeError(2006, "private-fixture-data"))

    event.listen(engine, "before_cursor_execute", interrupt)
    try:
        with pytest.raises(worker.DeletionError) as error:
            run()
        assert "private-fixture-data" not in str(error.value)
    finally:
        event.remove(engine, "before_cursor_execute", interrupt)
    with sessions() as db:
        assert before == [_counts(db, u["accountId"]) for u in (a, b)]
    assert client.get(status_url, headers=status_headers).json()["status"] == "processing"
    assert client.get("/api/v1/me", headers=_auth(a["sessionToken"])).status_code == 401

    barrier = Barrier(2, timeout=10)

    def retry(_):
        barrier.wait()
        return run()

    with ThreadPoolExecutor(max_workers=2) as pool:
        assert sorted(pool.map(retry, range(2))) == [False, True]
    assert run() is False
    with sessions() as db:
        account = db.scalar(select(Account).where(Account.account_id == a["accountId"]))
        row = db.scalar(select(AccountDeletionRequest))
        assert account.status == "deleted" and row.status == "completed"
        assert account.deleted_at_ms == row.completed_at_ms >= row.requested_at_ms
        assert row.status_token_hash is None and row.status_token_expires_at_ms is None
        assert not any(_counts(db, a["accountId"]).values())
        assert _counts(db, b["accountId"]) == before[1]
    assert client.get(status_url, headers=status_headers).status_code == 401
    assert client.get("/api/v1/me", headers=_auth(a["sessionToken"])).status_code == 401
    assert client.get("/api/v1/me", headers=_auth(b["sessionToken"])).status_code == 200
    assert client.post(
        "/api/v1/auth/password/login",
        json={"username": "purge_a", "password": "CleanupFixture#123"},
    ).status_code == 401


def test_deadlock_retries_fresh_transaction(setup_request):
    settings, sessions, _, _, _, request = setup_request
    attempts = 0

    def deadlock(conn, cursor, statement, params, context, many):
        nonlocal attempts
        if statement.startswith("DELETE FROM journals"):
            attempts += 1
            if attempts <= 2:
                raise OperationalError(statement, params, RuntimeError(1205, "simulated timeout"))
            if attempts == 3:
                raise OperationalError(statement, params, RuntimeError(1213, "simulated deadlock"))

    with sessions() as db:
        engine = db.get_bind()
    event.listen(engine, "before_cursor_execute", deadlock)
    try:
        with pytest.raises(worker.DeletionError, match="unavailable"):
            worker.process_deletion(
                sessions, settings.model_copy(update={"db_deadlock_max_retries": 1}),
                request["deletionRequestId"], enable_isolated_rehearsal=True,
            )
        assert attempts == 2
        assert worker.process_deletion(
            sessions, settings, request["deletionRequestId"], enable_isolated_rehearsal=True
        )
        assert attempts == 4
    finally:
        event.remove(engine, "before_cursor_execute", deadlock)
