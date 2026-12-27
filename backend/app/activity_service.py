"""Domain service for APP-11: workouts, sleep sessions, summaries, history, and wardrobe."""

from __future__ import annotations

import base64
import json
import logging
import random
import re
import time
from datetime import date, timedelta
from typing import Any, Callable, TypeVar

from sqlalchemy import and_, func, or_, select
from sqlalchemy.dialects.mysql import insert as mysql_insert
from sqlalchemy.exc import OperationalError
from sqlalchemy.orm import Session

from app.auth_service import AuthConsentService
from app.config import Settings
from app.errors import ApiError
from app.journal_service import serialize_journal
from app.models import AccountReward, AccountWardrobe, Journal, SleepSession, Workout
from app.schemas import UINT64_MAX
from app.security import canonical_payload_sha256
from app.time_utils import (
    beijing_day_from_ms,
    beijing_night_window_ms,
    is_monday,
    parse_beijing_day,
    utc_now_ms,
)

logger = logging.getLogger("mochi.activity")

T = TypeVar("T")

MIN_QUALIFIED_SECONDS = 300
RETRYABLE_MYSQL_ERRNOS = frozenset({1205, 1213})
_RECORD_ID_RE = re.compile(r"^[A-Za-z0-9._:-]{1,64}$")

# PRD §03.1 strict workout type -> planned totalSec mapping.
WORKOUT_PLANNED_SECONDS: dict[str, int] = {
    "walk": 600,
    "stretch": 600,
    "run": 1200,
    "rope": 900,
    "strength": 1200,
    "kettlebell": 600,
}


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


def _encode_history_cursor(start_at_ms: int, row_id: int) -> str:
    payload = json.dumps({"s": start_at_ms, "i": row_id}, separators=(",", ":")).encode("utf-8")
    return base64.urlsafe_b64encode(payload).rstrip(b"=").decode("ascii")


def _decode_history_cursor(raw: str) -> tuple[int, int]:
    try:
        padded = raw + "=" * (-len(raw) % 4)
        decoded = base64.b64decode(padded, altchars=b"-_", validate=True)
        obj = json.loads(decoded.decode("utf-8"))
    except Exception:
        raise ApiError(400, "VALIDATION_ERROR", "Malformed pagination cursor.") from None
    if not isinstance(obj, dict) or set(obj.keys()) != {"s", "i"}:
        raise ApiError(400, "VALIDATION_ERROR", "Malformed pagination cursor.")
    start_at_ms = obj["s"]
    row_id = obj["i"]
    if (
        type(start_at_ms) is not int
        or type(row_id) is not int
        or start_at_ms < 0
        or row_id < 0
        or start_at_ms > UINT64_MAX
        or row_id > UINT64_MAX
    ):
        raise ApiError(400, "VALIDATION_ERROR", "Malformed pagination cursor.")
    return start_at_ms, row_id


def _encode_journal_history_cursor(wake_day: str, row_id: int) -> str:
    payload = json.dumps({"d": wake_day, "i": row_id}, separators=(",", ":")).encode("utf-8")
    return base64.urlsafe_b64encode(payload).rstrip(b"=").decode("ascii")


def _decode_journal_history_cursor(raw: str) -> tuple[str, int]:
    try:
        padded = raw + "=" * (-len(raw) % 4)
        decoded = base64.b64decode(padded, altchars=b"-_", validate=True)
        obj = json.loads(decoded.decode("utf-8"))
    except Exception:
        raise ApiError(400, "VALIDATION_ERROR", "Malformed pagination cursor.") from None
    if not isinstance(obj, dict) or set(obj.keys()) != {"d", "i"}:
        raise ApiError(400, "VALIDATION_ERROR", "Malformed pagination cursor.")
    wake_day = obj["d"]
    row_id = obj["i"]
    if (
        type(wake_day) is not str
        or type(row_id) is not int
        or row_id < 0
        or row_id > UINT64_MAX
    ):
        raise ApiError(400, "VALIDATION_ERROR", "Malformed pagination cursor.")
    try:
        parse_beijing_day(wake_day)
    except ValueError:
        raise ApiError(400, "VALIDATION_ERROR", "Malformed pagination cursor.") from None
    return wake_day, row_id


class ActivityWardrobeService:
    """Synchronous MySQL-backed service enforcing fixed InnoDB lock order and retries."""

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

    # ------------------------------------------------------------------
    # Transaction & validation helpers
    # ------------------------------------------------------------------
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
                    "Retrying transaction after MySQL errno=%s (attempt %d/%d)",
                    errno,
                    attempt,
                    max_retries,
                )
                time.sleep(delay_s)
        raise ApiError(503, "SERVICE_UNAVAILABLE", "Database transaction retry exhausted.", retryable=True)

    def _validate_activity_qualification(
        self,
        *,
        start_at_ms: int,
        ended_at_ms: int,
        total_sec: int,
        seconds: int,
        now_ms: int,
    ) -> None:
        if seconds < MIN_QUALIFIED_SECONDS or seconds > total_sec:
            raise ApiError(
                422,
                "QUALIFICATION_NOT_MET",
                "Activity seconds must satisfy 300 <= seconds <= totalSec.",
                details={"seconds": seconds, "totalSec": total_sec},
            )
        if ended_at_ms < start_at_ms:
            raise ApiError(
                422,
                "QUALIFICATION_NOT_MET",
                "endedAtMs must be greater than or equal to startAtMs.",
            )
        if ended_at_ms - start_at_ms < seconds * 1000:
            raise ApiError(
                422,
                "QUALIFICATION_NOT_MET",
                "Elapsed wall interval must be at least seconds * 1000 ms.",
            )
        if ended_at_ms > now_ms + self._settings.max_future_clock_skew_ms:
            raise ApiError(
                422,
                "QUALIFICATION_NOT_MET",
                "endedAtMs exceeds allowed future clock skew.",
                details={"maxFutureSkewMs": self._settings.max_future_clock_skew_ms},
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

    def _try_grant_star_trophy(
        self, db: Session, *, account_id: str, source_kind: str, source_record_id: str, now_ms: int
    ) -> bool:
        # Fixed lock order: account_rewards is always touched LAST inside the same transaction.
        stmt = (
            mysql_insert(AccountReward)
            .prefix_with("IGNORE")
            .values(
                account_id=account_id,
                reward_code="star_trophy",
                source_kind=source_kind,
                source_record_id=source_record_id,
                granted_at_ms=now_ms,
            )
        )
        result = db.execute(stmt)
        return result.rowcount == 1

    # ------------------------------------------------------------------
    # Workouts
    # ------------------------------------------------------------------
    def create_workout(
        self,
        db: Session,
        raw_token: str,
        *,
        request_id: str,
        workout_id: str,
        workout_type: str,
        start_at_ms: int,
        ended_at_ms: int,
        total_sec: int,
        seconds: int,
        end_reason: str,
        consent_version: int,
        source_entry: str,
    ) -> tuple[int, dict[str, Any]]:
        expected_total = WORKOUT_PLANNED_SECONDS.get(workout_type)
        if expected_total is None or total_sec != expected_total:
            raise ApiError(
                400,
                "VALIDATION_ERROR",
                "totalSec does not match the planned duration for this workout type.",
                details={"type": workout_type, "expectedTotalSec": expected_total},
            )
        self._validate_activity_qualification(
            start_at_ms=start_at_ms,
            ended_at_ms=ended_at_ms,
            total_sec=total_sec,
            seconds=seconds,
            now_ms=utc_now_ms(),
        )
        activity_day = beijing_day_from_ms(start_at_ms)
        payload_hash = canonical_payload_sha256(
            {
                "workoutId": workout_id,
                "type": workout_type,
                "startAtMs": start_at_ms,
                "endedAtMs": ended_at_ms,
                "totalSec": total_sec,
                "seconds": seconds,
                "endReason": end_reason,
                "consentVersion": consent_version,
                "sourceEntry": source_entry,
            }
        )

        def _tx() -> tuple[int, dict[str, Any]]:
            # Fixed lock order: account_consents -> accounts -> account_sessions -> workouts -> idempotency -> account_rewards.
            consent, account, fresh_session = self._auth.lock_session_consent_account(db, raw_token)
            account_id = str(account.account_id)

            existing = db.execute(
                select(Workout)
                .where(Workout.account_id == account_id, Workout.workout_id == workout_id)
                .with_for_update()
            ).scalar_one_or_none()

            # Tombstone wins over idempotency replay (T6 > T2).
            if existing is not None and existing.deleted_at_ms is not None:
                raise ApiError(
                    409,
                    "RECORD_ALREADY_DELETED",
                    "This workout was already deleted and cannot be restored.",
                )

            replay = self._auth.check_idempotency(
                db, account_id, "workout.create", request_id, payload_hash
            )
            if replay is not None:
                return replay

            self._require_matching_consent(
                int(consent.save_enabled), int(consent.consent_version), consent_version
            )

            # New requestId targeting an existing live workoutId: replay if canonical fields match.
            if existing is not None:
                same_record = (
                    str(existing.type) == workout_type
                    and int(existing.start_at_ms) == start_at_ms
                    and int(existing.ended_at_ms) == ended_at_ms
                    and int(existing.total_sec) == total_sec
                    and int(existing.seconds) == seconds
                    and str(existing.end_reason) == end_reason
                    and str(existing.source_entry) == source_entry
                )
                if not same_record:
                    raise ApiError(
                        409,
                        "IDEMPOTENCY_CONFLICT",
                        "workoutId already exists with different record fields.",
                    )
                body = {
                    "recordId": str(existing.workout_id),
                    "activityDay": str(existing.activity_day),
                    "seconds": int(existing.seconds),
                    "confirmedAtMs": int(existing.confirmed_at_ms),
                    "newlyGrantedTrophy": False,
                    "status": "confirmed",
                }
                self._auth.save_idempotency(
                    db,
                    account_id,
                    "workout.create",
                    request_id,
                    payload_hash,
                    200,
                    body,
                    utc_now_ms(),
                )
                return 200, body

            # A03 guard (zero DDL): at most 1 distinct workoutId per login session.
            # Do not filter deleted_at_ms IS NULL so deleting the first A03 item cannot reopen the quota.
            if source_entry == "a03_result_exception":
                a03_count = db.execute(
                    select(func.count(func.distinct(Workout.workout_id))).where(
                        Workout.account_id == account_id,
                        Workout.source_entry == "a03_result_exception",
                        Workout.confirmed_at_ms >= int(fresh_session.created_at_ms),
                    )
                ).scalar_one()
                if int(a03_count) >= 1:
                    raise ApiError(
                        403,
                        "CONSENT_DISABLED",
                        "Only one current-result workout may be saved via A03 exception per login session.",
                        details={"reason": "a03_limit_exceeded"},
                    )

            now_ms = utc_now_ms()
            row = Workout(
                account_id=account_id,
                workout_id=workout_id,
                type=workout_type,
                start_at_ms=start_at_ms,
                ended_at_ms=ended_at_ms,
                activity_day=activity_day,
                total_sec=total_sec,
                seconds=seconds,
                end_reason=end_reason,
                source_entry=source_entry,
                consent_version=consent_version,
                confirmed_at_ms=now_ms,
                deleted_at_ms=None,
            )
            db.add(row)
            db.flush()

            newly_granted = self._try_grant_star_trophy(
                db,
                account_id=account_id,
                source_kind="workout",
                source_record_id=workout_id,
                now_ms=now_ms,
            )
            body = {
                "recordId": workout_id,
                "activityDay": activity_day,
                "seconds": seconds,
                "confirmedAtMs": now_ms,
                "newlyGrantedTrophy": newly_granted,
                "status": "confirmed",
            }
            self._auth.save_idempotency(
                db, account_id, "workout.create", request_id, payload_hash, 200, body, now_ms
            )
            return 200, body

        return self._run_with_deadlock_retry(db, _tx)

    def delete_workout(
        self,
        db: Session,
        raw_token: str,
        *,
        workout_id: str,
        request_id: str,
    ) -> tuple[int, dict[str, Any]]:
        _validate_record_id(workout_id, "workoutId")
        payload_hash = canonical_payload_sha256({"workoutId": workout_id})

        def _tx() -> tuple[int, dict[str, Any]]:
            # Delete is independent of saveEnabled; users can always delete their own data.
            _, account, _ = self._auth.lock_session_consent_account(db, raw_token)
            account_id = str(account.account_id)

            row = db.execute(
                select(Workout)
                .where(Workout.account_id == account_id, Workout.workout_id == workout_id)
                .with_for_update()
            ).scalar_one_or_none()

            replay = self._auth.check_idempotency(
                db, account_id, "workout.delete", request_id, payload_hash
            )
            if replay is not None:
                return replay

            if row is None:
                raise ApiError(404, "RECORD_NOT_FOUND", "Workout record not found.")

            now_ms = utc_now_ms()
            if row.deleted_at_ms is None:
                row.deleted_at_ms = now_ms
                db.flush()
                deleted_at_ms = now_ms
            else:
                deleted_at_ms = int(row.deleted_at_ms)

            # Never revoke star_trophy on deletion.
            body = {"recordId": workout_id, "deleted": True, "deletedAtMs": deleted_at_ms}
            self._auth.save_idempotency(
                db, account_id, "workout.delete", request_id, payload_hash, 200, body, now_ms
            )
            return 200, body

        return self._run_with_deadlock_retry(db, _tx)

    # ------------------------------------------------------------------
    # Sleep sessions (no A03 exception)
    # ------------------------------------------------------------------
    def create_sleep_session(
        self,
        db: Session,
        raw_token: str,
        *,
        request_id: str,
        session_id: str,
        track_id: str,
        start_at_ms: int,
        ended_at_ms: int,
        total_sec: int,
        seconds: int,
        interrupted: bool,
        end_reason: str,
        consent_version: int,
    ) -> tuple[int, dict[str, Any]]:
        if track_id not in self._settings.allowed_sleep_track_ids:
            raise ApiError(
                400,
                "VALIDATION_ERROR",
                "Unsupported sleep trackId.",
                details={"allowedTrackIds": list(self._settings.allowed_sleep_track_ids)},
            )
        self._validate_activity_qualification(
            start_at_ms=start_at_ms,
            ended_at_ms=ended_at_ms,
            total_sec=total_sec,
            seconds=seconds,
            now_ms=utc_now_ms(),
        )
        activity_day = beijing_day_from_ms(start_at_ms)
        payload_hash = canonical_payload_sha256(
            {
                "sessionId": session_id,
                "trackId": track_id,
                "startAtMs": start_at_ms,
                "endedAtMs": ended_at_ms,
                "totalSec": total_sec,
                "seconds": seconds,
                "interrupted": interrupted,
                "endReason": end_reason,
                "consentVersion": consent_version,
            }
        )

        def _tx() -> tuple[int, dict[str, Any]]:
            # Fixed lock order: account_consents -> accounts -> account_sessions -> sleep_sessions -> idempotency -> account_rewards.
            consent, account, _ = self._auth.lock_session_consent_account(db, raw_token)
            account_id = str(account.account_id)

            existing = db.execute(
                select(SleepSession)
                .where(
                    SleepSession.account_id == account_id,
                    SleepSession.session_id == session_id,
                )
                .with_for_update()
            ).scalar_one_or_none()

            # Tombstone wins over idempotency replay (T6 > T2).
            if existing is not None and existing.deleted_at_ms is not None:
                raise ApiError(
                    409,
                    "RECORD_ALREADY_DELETED",
                    "This sleep session was already deleted and cannot be restored.",
                )

            replay = self._auth.check_idempotency(
                db, account_id, "sleep_session.create", request_id, payload_hash
            )
            if replay is not None:
                return replay

            self._require_matching_consent(
                int(consent.save_enabled), int(consent.consent_version), consent_version
            )

            if existing is not None:
                same_record = (
                    str(existing.track_id) == track_id
                    and int(existing.start_at_ms) == start_at_ms
                    and int(existing.ended_at_ms) == ended_at_ms
                    and int(existing.total_sec) == total_sec
                    and int(existing.seconds) == seconds
                    and bool(existing.interrupted) == interrupted
                    and str(existing.end_reason) == end_reason
                )
                if not same_record:
                    raise ApiError(
                        409,
                        "IDEMPOTENCY_CONFLICT",
                        "sessionId already exists with different record fields.",
                    )
                body = {
                    "recordId": str(existing.session_id),
                    "activityDay": str(existing.activity_day),
                    "seconds": int(existing.seconds),
                    "confirmedAtMs": int(existing.confirmed_at_ms),
                    "newlyGrantedTrophy": False,
                    "status": "confirmed",
                }
                self._auth.save_idempotency(
                    db,
                    account_id,
                    "sleep_session.create",
                    request_id,
                    payload_hash,
                    200,
                    body,
                    utc_now_ms(),
                )
                return 200, body

            now_ms = utc_now_ms()
            row = SleepSession(
                account_id=account_id,
                session_id=session_id,
                track_id=track_id,
                start_at_ms=start_at_ms,
                ended_at_ms=ended_at_ms,
                activity_day=activity_day,
                total_sec=total_sec,
                seconds=seconds,
                interrupted=1 if interrupted else 0,
                end_reason=end_reason,
                consent_version=consent_version,
                confirmed_at_ms=now_ms,
                deleted_at_ms=None,
            )
            db.add(row)
            db.flush()

            newly_granted = self._try_grant_star_trophy(
                db,
                account_id=account_id,
                source_kind="sleep_session",
                source_record_id=session_id,
                now_ms=now_ms,
            )
            body = {
                "recordId": session_id,
                "activityDay": activity_day,
                "seconds": seconds,
                "confirmedAtMs": now_ms,
                "newlyGrantedTrophy": newly_granted,
                "status": "confirmed",
            }
            self._auth.save_idempotency(
                db,
                account_id,
                "sleep_session.create",
                request_id,
                payload_hash,
                200,
                body,
                now_ms,
            )
            return 200, body

        return self._run_with_deadlock_retry(db, _tx)

    def delete_sleep_session(
        self,
        db: Session,
        raw_token: str,
        *,
        session_id: str,
        request_id: str,
    ) -> tuple[int, dict[str, Any]]:
        _validate_record_id(session_id, "sessionId")
        payload_hash = canonical_payload_sha256({"sessionId": session_id})

        def _tx() -> tuple[int, dict[str, Any]]:
            _, account, _ = self._auth.lock_session_consent_account(db, raw_token)
            account_id = str(account.account_id)

            row = db.execute(
                select(SleepSession)
                .where(
                    SleepSession.account_id == account_id,
                    SleepSession.session_id == session_id,
                )
                .with_for_update()
            ).scalar_one_or_none()

            replay = self._auth.check_idempotency(
                db, account_id, "sleep_session.delete", request_id, payload_hash
            )
            if replay is not None:
                return replay

            if row is None:
                raise ApiError(404, "RECORD_NOT_FOUND", "Sleep session record not found.")

            now_ms = utc_now_ms()
            if row.deleted_at_ms is None:
                row.deleted_at_ms = now_ms
                db.flush()
                deleted_at_ms = now_ms
            else:
                deleted_at_ms = int(row.deleted_at_ms)

            # Never revoke star_trophy on deletion.
            body = {"recordId": session_id, "deleted": True, "deletedAtMs": deleted_at_ms}
            self._auth.save_idempotency(
                db,
                account_id,
                "sleep_session.delete",
                request_id,
                payload_hash,
                200,
                body,
                now_ms,
            )
            return 200, body

        return self._run_with_deadlock_retry(db, _tx)

    # ------------------------------------------------------------------
    # Summaries & cursor-paginated history (strictly confirmed & non-deleted)
    # ------------------------------------------------------------------
    def get_home_summary(self, db: Session, raw_token: str, *, day: str) -> dict[str, Any]:
        try:
            target_day = parse_beijing_day(day)
        except ValueError:
            raise ApiError(400, "VALIDATION_ERROR", "day must be a valid YYYY-MM-DD date.") from None

        account_id = self._auth.resolve_active_account_id(db, raw_token)
        night_start_ms, night_end_ms = beijing_night_window_ms(target_day)

        night_stretch_seconds = db.execute(
            select(func.coalesce(func.sum(Workout.seconds), 0)).where(
                Workout.account_id == account_id,
                Workout.type == "stretch",
                Workout.deleted_at_ms.is_(None),
                Workout.start_at_ms >= night_start_ms,
                Workout.start_at_ms < night_end_ms,
            )
        ).scalar_one()

        night_sleep_seconds = db.execute(
            select(func.coalesce(func.sum(SleepSession.seconds), 0)).where(
                SleepSession.account_id == account_id,
                SleepSession.deleted_at_ms.is_(None),
                SleepSession.start_at_ms >= night_start_ms,
                SleepSession.start_at_ms < night_end_ms,
            )
        ).scalar_one()

        today_count, today_seconds = db.execute(
            select(
                func.count(Workout.id),
                func.coalesce(func.sum(Workout.seconds), 0),
            ).where(
                Workout.account_id == account_id,
                Workout.deleted_at_ms.is_(None),
                Workout.activity_day == day,
            )
        ).one()

        today_journal_row = db.execute(
            select(Journal).where(
                Journal.account_id == account_id,
                Journal.active_wake_day == day,
                Journal.deleted_at_ms.is_(None),
            )
        ).scalar_one_or_none()

        return {
            "day": day,
            "nightStretchSeconds": int(night_stretch_seconds),
            "nightSleepSeconds": int(night_sleep_seconds),
            "todayWorkoutCount": int(today_count),
            "todayWorkoutSeconds": int(today_seconds),
            "todayJournal": (
                serialize_journal(today_journal_row) if today_journal_row is not None else None
            ),
        }

    def get_weekly_workouts(
        self, db: Session, raw_token: str, *, week_start: str
    ) -> dict[str, Any]:
        try:
            start_date = parse_beijing_day(week_start)
        except ValueError:
            raise ApiError(
                400, "VALIDATION_ERROR", "weekStart must be a valid YYYY-MM-DD date."
            ) from None
        if not is_monday(start_date):
            raise ApiError(
                400,
                "VALIDATION_ERROR",
                "weekStart must be a Monday in Asia/Shanghai time.",
            )
        if (date.max - start_date).days < 6:
            raise ApiError(
                400,
                "VALIDATION_ERROR",
                "Every day of the requested week must fit YYYY-MM-DD.",
            )

        account_id = self._auth.resolve_active_account_id(db, raw_token)
        day_keys = [(start_date + timedelta(days=offset)).isoformat() for offset in range(7)]
        end_day_key = day_keys[-1]

        rows = (
            db.execute(
                select(Workout)
                .where(
                    Workout.account_id == account_id,
                    Workout.deleted_at_ms.is_(None),
                    Workout.activity_day >= week_start,
                    Workout.activity_day <= end_day_key,
                )
                .order_by(Workout.start_at_ms.asc(), Workout.id.asc())
            )
            .scalars()
            .all()
        )

        grouped: dict[str, list[dict[str, Any]]] = {k: [] for k in day_keys}
        for row in rows:
            day_key = str(row.activity_day)
            if day_key in grouped:
                grouped[day_key].append(
                    {
                        "workoutId": str(row.workout_id),
                        "type": str(row.type),
                        "startAtMs": int(row.start_at_ms),
                        "totalSec": int(row.total_sec),
                        "seconds": int(row.seconds),
                        "endReason": str(row.end_reason),
                    }
                )

        days_payload: list[dict[str, Any]] = []
        total_seconds = 0
        checked_days = 0
        for day_key in day_keys:
            items = grouped[day_key]
            day_seconds = sum(item["seconds"] for item in items)
            total_seconds += day_seconds
            if items:
                checked_days += 1
            days_payload.append(
                {
                    "day": day_key,
                    "totalSeconds": day_seconds,
                    "items": items,
                }
            )

        return {
            "weekStart": week_start,
            "totalSeconds": total_seconds,
            "checkedDays": checked_days,
            "days": days_payload,
        }

    def list_record_history(
        self,
        db: Session,
        raw_token: str,
        *,
        category: str,
        cursor: str | None,
        limit: int,
    ) -> dict[str, Any]:
        if category == "journals":
            journal_cursor_pos = _decode_journal_history_cursor(cursor) if cursor else None
            account_id = self._auth.resolve_active_account_id(db, raw_token)
            stmt = select(Journal).where(
                Journal.account_id == account_id,
                Journal.deleted_at_ms.is_(None),
            )
            if journal_cursor_pos is not None:
                c_day, c_id = journal_cursor_pos
                stmt = stmt.where(
                    or_(
                        Journal.wake_day < c_day,
                        and_(Journal.wake_day == c_day, Journal.id < c_id),
                    )
                )
            rows = (
                db.execute(
                    stmt.order_by(Journal.wake_day.desc(), Journal.id.desc()).limit(limit + 1)
                )
                .scalars()
                .all()
            )
            has_more = len(rows) > limit
            page = rows[:limit]
            items = [
                {
                    **serialize_journal(r),
                    "recordId": str(r.journal_id),
                }
                for r in page
            ]
            next_cursor = (
                _encode_journal_history_cursor(str(page[-1].wake_day), int(page[-1].id))
                if has_more
                else None
            )
            return {
                "category": "journals",
                "items": items,
                "nextCursor": next_cursor,
                "hasMore": has_more,
            }

        cursor_pos = _decode_history_cursor(cursor) if cursor else None
        account_id = self._auth.resolve_active_account_id(db, raw_token)

        if category == "workouts":
            stmt = select(Workout).where(
                Workout.account_id == account_id,
                Workout.deleted_at_ms.is_(None),
            )
            if cursor_pos is not None:
                c_start, c_id = cursor_pos
                stmt = stmt.where(
                    or_(
                        Workout.start_at_ms < c_start,
                        and_(Workout.start_at_ms == c_start, Workout.id < c_id),
                    )
                )
            rows = (
                db.execute(
                    stmt.order_by(Workout.start_at_ms.desc(), Workout.id.desc()).limit(limit + 1)
                )
                .scalars()
                .all()
            )
            has_more = len(rows) > limit
            page = rows[:limit]
            items = [
                {
                    "workoutId": str(r.workout_id),
                    "recordId": str(r.workout_id),
                    "type": str(r.type),
                    "activityDay": str(r.activity_day),
                    "startAtMs": int(r.start_at_ms),
                    "endedAtMs": int(r.ended_at_ms),
                    "totalSec": int(r.total_sec),
                    "seconds": int(r.seconds),
                    "endReason": str(r.end_reason),
                    "sourceEntry": str(r.source_entry),
                    "confirmedAtMs": int(r.confirmed_at_ms),
                }
                for r in page
            ]
            next_cursor = (
                _encode_history_cursor(int(page[-1].start_at_ms), int(page[-1].id))
                if has_more
                else None
            )
            return {
                "category": "workouts",
                "items": items,
                "nextCursor": next_cursor,
                "hasMore": has_more,
            }

        if category == "sessions":
            stmt = select(SleepSession).where(
                SleepSession.account_id == account_id,
                SleepSession.deleted_at_ms.is_(None),
            )
            if cursor_pos is not None:
                c_start, c_id = cursor_pos
                stmt = stmt.where(
                    or_(
                        SleepSession.start_at_ms < c_start,
                        and_(SleepSession.start_at_ms == c_start, SleepSession.id < c_id),
                    )
                )
            rows = (
                db.execute(
                    stmt.order_by(SleepSession.start_at_ms.desc(), SleepSession.id.desc()).limit(
                        limit + 1
                    )
                )
                .scalars()
                .all()
            )
            has_more = len(rows) > limit
            page = rows[:limit]
            items = [
                {
                    "sessionId": str(r.session_id),
                    "recordId": str(r.session_id),
                    "trackId": str(r.track_id),
                    "activityDay": str(r.activity_day),
                    "startAtMs": int(r.start_at_ms),
                    "endedAtMs": int(r.ended_at_ms),
                    "totalSec": int(r.total_sec),
                    "seconds": int(r.seconds),
                    "interrupted": bool(r.interrupted),
                    "endReason": str(r.end_reason),
                    "confirmedAtMs": int(r.confirmed_at_ms),
                }
                for r in page
            ]
            next_cursor = (
                _encode_history_cursor(int(page[-1].start_at_ms), int(page[-1].id))
                if has_more
                else None
            )
            return {
                "category": "sessions",
                "items": items,
                "nextCursor": next_cursor,
                "hasMore": has_more,
            }

        raise ApiError(400, "VALIDATION_ERROR", "Unsupported history category.")

    # ------------------------------------------------------------------
    # Wardrobe (independent of saveEnabled per G0 / PRD §09)
    # ------------------------------------------------------------------
    def equip_outfit(
        self,
        db: Session,
        raw_token: str,
        *,
        request_id: str,
        outfit_id: str,
    ) -> tuple[int, dict[str, Any]]:
        payload_hash = canonical_payload_sha256({"outfitId": outfit_id})

        def _tx() -> tuple[int, dict[str, Any]]:
            # Fixed lock order: account_consents -> accounts -> account_sessions -> account_wardrobes -> idempotency -> account_rewards.
            _, account, _ = self._auth.lock_session_consent_account(db, raw_token)
            account_id = str(account.account_id)

            wardrobe = db.execute(
                select(AccountWardrobe)
                .where(AccountWardrobe.account_id == account_id)
                .with_for_update()
            ).scalar_one_or_none()

            replay = self._auth.check_idempotency(
                db, account_id, "wardrobe.equip", request_id, payload_hash
            )
            if replay is not None:
                return replay

            if outfit_id == "star_trophy":
                trophy = db.execute(
                    select(AccountReward.id)
                    .where(
                        AccountReward.account_id == account_id,
                        AccountReward.reward_code == "star_trophy",
                    )
                    .with_for_update()
                ).scalar_one_or_none()
                if trophy is None:
                    raise ApiError(
                        403,
                        "ITEM_NOT_OWNED",
                        "star_trophy has not been unlocked for this account yet.",
                    )

            now_ms = utc_now_ms()
            if wardrobe is None:
                db.add(
                    AccountWardrobe(
                        account_id=account_id,
                        equipped_outfit=outfit_id,
                        updated_at_ms=now_ms,
                    )
                )
            else:
                wardrobe.equipped_outfit = outfit_id
                wardrobe.updated_at_ms = now_ms
            db.flush()

            body = self._auth.build_wardrobe_summary(db, account_id)
            self._auth.save_idempotency(
                db, account_id, "wardrobe.equip", request_id, payload_hash, 200, body, now_ms
            )
            return 200, body

        return self._run_with_deadlock_retry(db, _tx)
