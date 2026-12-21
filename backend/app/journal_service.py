"""Domain service for APP-13: morning journals with 7-day window, optimistic lock, and atomic move."""

from __future__ import annotations

import logging
import random
import re
import time
from typing import Any, Callable, TypeVar

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError, OperationalError
from sqlalchemy.orm import Session

from app.auth_service import AuthConsentService
from app.config import Settings
from app.errors import ApiError
from app.models import Journal
from app.security import canonical_payload_sha256, new_public_id
from app.time_utils import (
    bed_duration_minutes,
    beijing_day_from_ms,
    is_within_recent_7_days,
    parse_beijing_day,
    utc_now_ms,
)

logger = logging.getLogger("mochi.journal")

T = TypeVar("T")

RETRYABLE_MYSQL_ERRNOS = frozenset({1205, 1213})
_RECORD_ID_RE = re.compile(r"^[A-Za-z0-9._:-]{1,64}$")


def _mysql_errno(exc: BaseException) -> int | None:
    orig = getattr(exc, "orig", None)
    args = getattr(orig, "args", None)
    if isinstance(args, tuple) and args and isinstance(args[0], int):
        return args[0]
    return None


def _validate_record_id(value: str, field_name: str) -> str:
    if not _RECORD_ID_RE.fullmatch(value):
        raise ApiError(400, "VALIDATION_ERROR", f"Invalid {field_name} format.")
    return value


def serialize_journal(row: Journal) -> dict[str, Any]:
    """Serialize a Journal ORM row strictly per OpenAPI JournalRecord schema."""
    bed_at_ms = int(row.bed_at_ms) if row.bed_at_ms is not None else None
    wake_at_ms = int(row.wake_at_ms) if row.wake_at_ms is not None else None
    return {
        "journalId": str(row.journal_id),
        "wakeDay": str(row.wake_day),
        "mood": str(row.mood),
        "bedAtMs": bed_at_ms,
        "wakeAtMs": wake_at_ms,
        "bedDurationMin": bed_duration_minutes(bed_at_ms, wake_at_ms),
        "version": int(row.version),
        "updatedAtMs": int(row.updated_at_ms),
    }


class JournalService:
    """Synchronous MySQL-backed journal service with fixed InnoDB lock ordering."""

    def __init__(
        self,
        settings: Settings,
        auth_service: AuthConsentService,
        *,
        now_fn: Callable[[], int] = utc_now_ms,
    ) -> None:
        self._settings = settings
        self._auth = auth_service
        self._now_fn = now_fn

    def _run_with_deadlock_retry(self, db: Session, action: Callable[[], T]) -> T:
        max_retries = self._settings.db_deadlock_max_retries
        for attempt in range(1, max_retries + 1):
            try:
                with db.begin():
                    return action()
            except OperationalError as exc:
                errno = _mysql_errno(exc)
                if errno not in RETRYABLE_MYSQL_ERRNOS:
                    raise
                if attempt >= max_retries:
                    logger.warning(
                        "MySQL transient lock error errno=%s persisted after %d attempts",
                        errno,
                        attempt,
                    )
                    raise ApiError(
                        503,
                        "SERVICE_UNAVAILABLE",
                        "Database transaction conflicted transiently; please retry.",
                        retryable=True,
                    ) from None
                delay_s = min(0.2, 0.02 * (2 ** (attempt - 1))) + random.uniform(0.0, 0.015)
                logger.warning(
                    "Retrying journal transaction after MySQL errno=%s (attempt %d/%d)",
                    errno,
                    attempt,
                    max_retries,
                )
                time.sleep(delay_s)
        raise ApiError(
            503,
            "SERVICE_UNAVAILABLE",
            "Database transaction retry exhausted.",
            retryable=True,
        )

    def _require_matching_consent(
        self, consent_save_enabled: int, consent_version: int, submitted_version: int
    ) -> None:
        if int(consent_save_enabled) != 1:
            raise ApiError(
                403,
                "CONSENT_DISABLED",
                "Record saving is disabled for this account.",
            )
        if int(consent_version) != submitted_version:
            raise ApiError(
                403,
                "CONSENT_DISABLED",
                "Submitted consentVersion is stale or revoked.",
                details={"currentConsentVersion": int(consent_version)},
            )

    def _resolve_times(
        self,
        *,
        target_wake_day: str,
        bed_at_ms: int | None,
        wake_at_ms: int | None,
        clear_times: bool,
        existing_bed_at_ms: int | None,
        existing_wake_at_ms: int | None,
        now_ms: int,
    ) -> tuple[int | None, int | None]:
        if clear_times:
            if bed_at_ms is not None or wake_at_ms is not None:
                raise ApiError(
                    400,
                    "VALIDATION_ERROR",
                    "bedAtMs and wakeAtMs must be omitted or null when clearTimes is true.",
                )
            return None, None

        if bed_at_ms is None and wake_at_ms is None:
            final_bed, final_wake = existing_bed_at_ms, existing_wake_at_ms
        elif bed_at_ms is None or wake_at_ms is None:
            raise ApiError(
                400,
                "VALIDATION_ERROR",
                "bedAtMs and wakeAtMs must be provided together as a pair.",
            )
        else:
            final_bed, final_wake = bed_at_ms, wake_at_ms

        if final_bed is not None and final_wake is not None:
            if final_wake <= final_bed:
                raise ApiError(
                    400,
                    "VALIDATION_ERROR",
                    "wakeAtMs must be strictly later than bedAtMs.",
                )
            if final_wake > now_ms + self._settings.max_future_clock_skew_ms:
                raise ApiError(
                    400,
                    "VALIDATION_ERROR",
                    "wakeAtMs exceeds allowed future clock skew.",
                    details={"maxFutureSkewMs": self._settings.max_future_clock_skew_ms},
                )
            if beijing_day_from_ms(final_wake) != target_wake_day:
                raise ApiError(
                    400,
                    "VALIDATION_ERROR",
                    "wakeAtMs date in Asia/Shanghai must match wakeDay.",
                    details={"wakeDay": target_wake_day},
                )

        # Q04: no upper cap on bed duration (wakeAtMs - bedAtMs).
        return final_bed, final_wake

    def _is_replayed_journal_deleted(
        self, db: Session, account_id: str, response_body: dict[str, Any]
    ) -> bool:
        replayed_id = response_body.get("journalId")
        if not isinstance(replayed_id, str) or not replayed_id:
            return False
        deleted_at_ms = db.execute(
            select(Journal.deleted_at_ms).where(
                Journal.account_id == account_id,
                Journal.journal_id == replayed_id,
            )
        ).scalar_one_or_none()
        return deleted_at_ms is not None

    # ------------------------------------------------------------------
    # PUT /api/v1/journals/{wakeDay}
    # ------------------------------------------------------------------
    def upsert_journal(
        self,
        db: Session,
        raw_token: str,
        *,
        request_id: str,
        wake_day: str,
        mood: str,
        bed_at_ms: int | None,
        wake_at_ms: int | None,
        clear_times: bool,
        expected_version: int,
        consent_version: int,
    ) -> tuple[int, dict[str, Any]]:
        try:
            target_date = parse_beijing_day(wake_day)
        except ValueError:
            raise ApiError(
                400, "VALIDATION_ERROR", "wakeDay must be a valid YYYY-MM-DD date."
            ) from None

        payload_hash = canonical_payload_sha256(
            {
                "wakeDay": wake_day,
                "mood": mood,
                "bedAtMs": bed_at_ms,
                "wakeAtMs": wake_at_ms,
                "clearTimes": clear_times,
                "expectedVersion": expected_version,
                "consentVersion": consent_version,
            }
        )

        def _tx() -> tuple[int, dict[str, Any]]:
            # Fixed lock order: account_consents -> accounts -> account_sessions -> active journal row.
            consent, account, _ = self._auth.lock_session_consent_account(db, raw_token)
            account_id = str(account.account_id)
            now_ms = self._now_fn()

            existing = db.execute(
                select(Journal)
                .where(
                    Journal.account_id == account_id,
                    Journal.active_wake_day == wake_day,
                )
                .with_for_update()
            ).scalar_one_or_none()

            replay = self._auth.check_idempotency(
                db, account_id, "journal.upsert", request_id, payload_hash
            )
            if replay is not None:
                if self._is_replayed_journal_deleted(db, account_id, replay[1]):
                    raise ApiError(
                        409,
                        "RECORD_ALREADY_DELETED",
                        "This journal was already deleted and cannot be restored.",
                    )
                return replay

            if not is_within_recent_7_days(target_date, now_ms):
                raise ApiError(
                    400,
                    "VALIDATION_ERROR",
                    "wakeDay must be within the recent 7 Beijing calendar days.",
                )

            self._require_matching_consent(
                int(consent.save_enabled), int(consent.consent_version), consent_version
            )

            if existing is None:
                if expected_version != 0:
                    deleted_row = db.execute(
                        select(Journal.id)
                        .where(
                            Journal.account_id == account_id,
                            Journal.wake_day == wake_day,
                            Journal.deleted_at_ms.is_not(None),
                        )
                        .limit(1)
                    ).scalar_one_or_none()
                    if deleted_row is not None:
                        raise ApiError(
                            409,
                            "RECORD_ALREADY_DELETED",
                            "This journal was already deleted and cannot be updated.",
                        )
                    raise ApiError(
                        409,
                        "VERSION_CONFLICT",
                        "No active journal exists for this wakeDay.",
                        details={"current": None},
                    )

                final_bed, final_wake = self._resolve_times(
                    target_wake_day=wake_day,
                    bed_at_ms=bed_at_ms,
                    wake_at_ms=wake_at_ms,
                    clear_times=clear_times,
                    existing_bed_at_ms=None,
                    existing_wake_at_ms=None,
                    now_ms=now_ms,
                )
                row = Journal(
                    account_id=account_id,
                    journal_id=new_public_id("jrn"),
                    wake_day=wake_day,
                    mood=mood,
                    bed_at_ms=final_bed,
                    wake_at_ms=final_wake,
                    version=1,
                    consent_version=consent_version,
                    created_at_ms=now_ms,
                    updated_at_ms=now_ms,
                    deleted_at_ms=None,
                )
                db.add(row)
                try:
                    db.flush()
                except IntegrityError:
                    raise ApiError(
                        409,
                        "VERSION_CONFLICT",
                        "Another journal was created for this wakeDay concurrently.",
                    ) from None
            else:
                if expected_version == 0 or int(existing.version) != expected_version:
                    raise ApiError(
                        409,
                        "VERSION_CONFLICT",
                        "Journal version is stale.",
                        details={"current": serialize_journal(existing)},
                    )

                existing_bed = int(existing.bed_at_ms) if existing.bed_at_ms is not None else None
                existing_wake = (
                    int(existing.wake_at_ms) if existing.wake_at_ms is not None else None
                )
                final_bed, final_wake = self._resolve_times(
                    target_wake_day=wake_day,
                    bed_at_ms=bed_at_ms,
                    wake_at_ms=wake_at_ms,
                    clear_times=clear_times,
                    existing_bed_at_ms=existing_bed,
                    existing_wake_at_ms=existing_wake,
                    now_ms=now_ms,
                )
                existing.mood = mood
                existing.bed_at_ms = final_bed
                existing.wake_at_ms = final_wake
                existing.version = int(existing.version) + 1
                existing.consent_version = consent_version
                existing.updated_at_ms = now_ms
                db.flush()
                row = existing

            # Journals never grant star_trophy.
            body = serialize_journal(row)
            self._auth.save_idempotency(
                db, account_id, "journal.upsert", request_id, payload_hash, 200, body, now_ms
            )
            return 200, body

        return self._run_with_deadlock_retry(db, _tx)

    # ------------------------------------------------------------------
    # POST /api/v1/journals/{journalId}/move
    # ------------------------------------------------------------------
    def move_journal(
        self,
        db: Session,
        raw_token: str,
        *,
        request_id: str,
        journal_id: str,
        from_wake_day: str,
        to_wake_day: str,
        expected_version: int,
        mood: str | None,
        bed_at_ms: int | None,
        wake_at_ms: int | None,
        clear_times: bool,
        consent_version: int,
    ) -> tuple[int, dict[str, Any]]:
        _validate_record_id(journal_id, "journalId")
        try:
            from_date = parse_beijing_day(from_wake_day)
            to_date = parse_beijing_day(to_wake_day)
        except ValueError:
            raise ApiError(
                400, "VALIDATION_ERROR", "fromWakeDay and toWakeDay must be valid YYYY-MM-DD dates."
            ) from None
        if from_wake_day == to_wake_day:
            raise ApiError(
                400, "VALIDATION_ERROR", "fromWakeDay and toWakeDay must be different."
            )

        payload_hash = canonical_payload_sha256(
            {
                "journalId": journal_id,
                "fromWakeDay": from_wake_day,
                "toWakeDay": to_wake_day,
                "expectedVersion": expected_version,
                "mood": mood,
                "bedAtMs": bed_at_ms,
                "wakeAtMs": wake_at_ms,
                "clearTimes": clear_times,
                "consentVersion": consent_version,
            }
        )

        low_day, high_day = (
            (from_wake_day, to_wake_day)
            if from_wake_day < to_wake_day
            else (to_wake_day, from_wake_day)
        )

        def _tx() -> tuple[int, dict[str, Any]]:
            # Fixed lock order per Schema §1.4:
            # account_consents -> accounts -> account_sessions -> min(from,to) -> max(from,to) -> journal_id.
            consent, account, _ = self._auth.lock_session_consent_account(db, raw_token)
            account_id = str(account.account_id)
            now_ms = self._now_fn()

            active_by_day: dict[str, Journal | None] = {}
            for day_key in (low_day, high_day):
                active_by_day[day_key] = db.execute(
                    select(Journal)
                    .where(
                        Journal.account_id == account_id,
                        Journal.active_wake_day == day_key,
                    )
                    .with_for_update()
                ).scalar_one_or_none()

            j_row = db.execute(
                select(Journal)
                .where(
                    Journal.account_id == account_id,
                    Journal.journal_id == journal_id,
                )
                .with_for_update()
            ).scalar_one_or_none()

            replay = self._auth.check_idempotency(
                db, account_id, "journal.move", request_id, payload_hash
            )
            if replay is not None:
                if j_row is not None and j_row.deleted_at_ms is not None:
                    raise ApiError(
                        409,
                        "RECORD_ALREADY_DELETED",
                        "This journal was already deleted and cannot be restored.",
                    )
                return replay

            if j_row is None:
                raise ApiError(404, "RECORD_NOT_FOUND", "Journal record not found.")

            if j_row.deleted_at_ms is not None:
                raise ApiError(
                    409,
                    "RECORD_ALREADY_DELETED",
                    "This journal was already deleted and cannot be moved.",
                )

            if not is_within_recent_7_days(from_date, now_ms) or not is_within_recent_7_days(
                to_date, now_ms
            ):
                raise ApiError(
                    400,
                    "VALIDATION_ERROR",
                    "fromWakeDay and toWakeDay must both be within the recent 7 Beijing calendar days.",
                )

            self._require_matching_consent(
                int(consent.save_enabled), int(consent.consent_version), consent_version
            )

            if str(j_row.wake_day) != from_wake_day or int(j_row.version) != expected_version:
                raise ApiError(
                    409,
                    "VERSION_CONFLICT",
                    "Journal day or version does not match current server state.",
                    details={"current": serialize_journal(j_row)},
                )

            to_row = active_by_day[to_wake_day]
            if to_row is not None:
                raise ApiError(
                    409,
                    "TARGET_DAY_OCCUPIED",
                    "Target wakeDay already has an active journal record.",
                    details={"target": serialize_journal(to_row)},
                )

            existing_bed = int(j_row.bed_at_ms) if j_row.bed_at_ms is not None else None
            existing_wake = int(j_row.wake_at_ms) if j_row.wake_at_ms is not None else None
            final_bed, final_wake = self._resolve_times(
                target_wake_day=to_wake_day,
                bed_at_ms=bed_at_ms,
                wake_at_ms=wake_at_ms,
                clear_times=clear_times,
                existing_bed_at_ms=existing_bed,
                existing_wake_at_ms=existing_wake,
                now_ms=now_ms,
            )
            final_mood = mood if mood is not None else str(j_row.mood)

            j_row.wake_day = to_wake_day
            j_row.mood = final_mood
            j_row.bed_at_ms = final_bed
            j_row.wake_at_ms = final_wake
            j_row.version = int(j_row.version) + 1
            j_row.consent_version = consent_version
            j_row.updated_at_ms = now_ms
            try:
                db.flush()
            except IntegrityError:
                raise ApiError(
                    409,
                    "TARGET_DAY_OCCUPIED",
                    "Target wakeDay was occupied concurrently.",
                ) from None

            body = serialize_journal(j_row)
            self._auth.save_idempotency(
                db, account_id, "journal.move", request_id, payload_hash, 200, body, now_ms
            )
            return 200, body

        return self._run_with_deadlock_retry(db, _tx)

    # ------------------------------------------------------------------
    # DELETE /api/v1/journals/{journalId}
    # ------------------------------------------------------------------
    def delete_journal(
        self,
        db: Session,
        raw_token: str,
        *,
        journal_id: str,
        request_id: str,
        expected_version: int,
    ) -> tuple[int, dict[str, Any]]:
        _validate_record_id(journal_id, "journalId")
        payload_hash = canonical_payload_sha256(
            {"journalId": journal_id, "expectedVersion": expected_version}
        )

        def _tx() -> tuple[int, dict[str, Any]]:
            # Independent of saveEnabled and 7-day window per PRD §10.1 & Decision #2/#4.
            _, account, _ = self._auth.lock_session_consent_account(db, raw_token)
            account_id = str(account.account_id)

            row = db.execute(
                select(Journal)
                .where(
                    Journal.account_id == account_id,
                    Journal.journal_id == journal_id,
                )
                .with_for_update()
            ).scalar_one_or_none()

            replay = self._auth.check_idempotency(
                db, account_id, "journal.delete", request_id, payload_hash
            )
            if replay is not None:
                return replay

            if row is None:
                raise ApiError(404, "RECORD_NOT_FOUND", "Journal record not found.")

            now_ms = self._now_fn()
            if row.deleted_at_ms is None:
                if int(row.version) != expected_version:
                    raise ApiError(
                        409,
                        "VERSION_CONFLICT",
                        "Journal version is stale.",
                        details={"current": serialize_journal(row)},
                    )
                row.deleted_at_ms = now_ms
                row.updated_at_ms = now_ms
                db.flush()
                deleted_at_ms = now_ms
            else:
                deleted_at_ms = int(row.deleted_at_ms)

            body = {"recordId": journal_id, "deleted": True, "deletedAtMs": deleted_at_ms}
            self._auth.save_idempotency(
                db, account_id, "journal.delete", request_id, payload_hash, 200, body, now_ms
            )
            return 200, body

        return self._run_with_deadlock_retry(db, _tx)
