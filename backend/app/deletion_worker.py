"""Internal deletion rehearsal. No HTTP endpoint, scheduler or production activation."""

from __future__ import annotations

from sqlalchemy import and_, delete, func, or_, select
from sqlalchemy.exc import OperationalError, SQLAlchemyError
from sqlalchemy.orm import Session, sessionmaker

from app.config import Settings
from app.models import (
    Account,
    AccountConsent,
    AccountCredential,
    AccountDeletionRequest,
    AccountReward,
    AccountSession,
    AccountWardrobe,
    ExternalIdentity,
    IdempotencyRecord,
    Journal,
    OneTimeAuthToken,
    SleepSession,
    WechatLoginChallenge,
    Workout,
)
from app.time_utils import utc_now_ms

# This list is explicit so a new data category requires a retention review.
_ACCOUNT_DATA = (
    AccountSession,
    OneTimeAuthToken,
    AccountCredential,
    ExternalIdentity,
    IdempotencyRecord,
    AccountReward,
    AccountWardrobe,
    Journal,
    SleepSession,
    Workout,
    AccountConsent,
)


class DeletionError(RuntimeError):
    """Safe to report without request, account, SQL or token data."""


def _purge(db: Session, account_id: str) -> None:
    # WeChat challenges have no account FK. Include outstanding confirmations
    # for the exact provider subject, never correlate by union_id or nickname.
    open_ids = select(ExternalIdentity.provider_subject).where(
        ExternalIdentity.account_id == account_id,
        ExternalIdentity.provider == "wechat_miniapp",
    )
    db.execute(
        delete(WechatLoginChallenge.__table__).where(
            or_(
                WechatLoginChallenge.consumed_account_id == account_id,
                and_(
                    WechatLoginChallenge.consumed_account_id.is_(None),
                    WechatLoginChallenge.confirmed_open_id.in_(open_ids),
                ),
            )
        )
    )
    for model in _ACCOUNT_DATA:
        db.execute(delete(model.__table__).where(model.account_id == account_id))


def _advance(db: Session, settings: Settings, request_id: str, *, finalize: bool) -> bool:
    # Check the actual bind rather than trusting the supplied settings alone.
    url = db.get_bind().url
    if (url.host, url.port, url.database, url.username) != (
        settings.db_host, settings.db_port, settings.db_name, settings.db_user
    ):
        raise DeletionError("Mismatched isolated database")
    if db.scalar(select(func.database())) != "mochi_test_isolated":
        raise DeletionError("Expected the isolated test database")

    # Only resolve ownership from a previously accepted deletion request.
    owner = db.scalar(
        select(AccountDeletionRequest.account_id).where(
            AccountDeletionRequest.deletion_request_id == request_id
        )
    )
    if owner is None:
        raise DeletionError("Unknown deletion request")

    # Same lock order as the business writers. Use current locking reads as
    # another worker may have completed the request since ownership lookup.
    consent = db.scalar(
        select(AccountConsent.account_id).where(AccountConsent.account_id == owner).with_for_update()
    )
    account = db.scalar(select(Account).where(Account.account_id == owner).with_for_update())
    requests = db.scalars(
        select(AccountDeletionRequest)
        .where(AccountDeletionRequest.account_id == owner)
        .with_for_update()
    ).all()
    if account is None or len(requests) != 1 or requests[0].deletion_request_id != request_id:
        raise DeletionError("Inconsistent deletion ownership")
    request = requests[0]
    if request.status == "completed" and account.status == "deleted":
        return False
    if (
        account.status != "deleting"
        or consent is None
        or account.deleted_at_ms is not None
        or request.completed_at_ms is not None
        or request.status not in ("pending", "processing")
        or request.policy_version != "draft-v0.1-isolated"
    ):
        raise DeletionError("Ineligible deletion request")
    if not finalize:
        request.status = "processing"
        return True
    if request.status != "processing":
        raise DeletionError("Deletion request not claimed")

    _purge(db, owner)
    now = utc_now_ms()
    account.status = "deleted"
    account.updated_at_ms = account.deleted_at_ms = now
    request.status = "completed"
    request.completed_at_ms = now
    request.status_token_hash = None
    request.status_token_expires_at_ms = None
    return True


def process_deletion(
    sessions: sessionmaker[Session],
    settings: Settings,
    request_id: str,
    *,
    enable_isolated_rehearsal: bool = False,
) -> bool:
    """Return True only for the worker that committed cleanup.

    The claim is visible independently. A failed cleanup leaves processing
    resumable with the same request ID. Production retention awaits Q02.
    """
    if (
        enable_isolated_rehearsal is not True
        or settings.env not in {"test", "ci"}
        or settings.db_name != "mochi_test_isolated"
        or settings.database_url is not None
        or settings.current_policy_version != "draft-v0.1-isolated"
    ):
        raise DeletionError("Deletion rehearsal disabled")

    for finalize in (False, True):
        for attempt in range(settings.db_deadlock_max_retries + 1):
            try:
                with sessions.begin() as db:
                    if not _advance(db, settings, request_id, finalize=finalize):
                        return False
                break
            except OperationalError as exc:
                if (
                    exc.orig.args[:1] not in ((1205,), (1213,))
                    or attempt >= settings.db_deadlock_max_retries
                ):
                    raise DeletionError("Database unavailable during deletion") from None
            except SQLAlchemyError:
                raise DeletionError("Deletion transaction failed") from None
    return True
