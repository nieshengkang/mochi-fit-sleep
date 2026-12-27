"""Domain service for APP-09: auth, sessions, consent, wardrobe read, and deletion."""

from __future__ import annotations

import logging
import re
from typing import Any

from sqlalchemy import select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.config import Settings
from app.errors import ApiError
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
    OneTimeAuthToken,
    WechatLoginChallenge,
)
from app.ports import (
    AppleIdentityTokenVerifier,
    EmailSender,
    ProviderUnavailable,
    WechatCodeVerifier,
)
from app.security import (
    PasswordService,
    canonical_payload_sha256,
    constant_time_equal,
    generate_opaque_token,
    new_public_id,
    sha256_hex,
)
from app.time_utils import add_business_days_ms, utc_now_ms

logger = logging.getLogger("mochi.auth")

DEFAULT_UNLOCKED_OUTFITS = (
    "moon_collar",
    "amber_headband",
    "moon_pillow",
    "cloud_cap",
    "aurora_phones",
)
_EMAIL_RE = re.compile(r"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,63}$")


def normalize_email(raw: str) -> str:
    value = raw.strip().lower()
    if len(value) > 254 or not _EMAIL_RE.fullmatch(value):
        raise ApiError(400, "VALIDATION_ERROR", "Invalid email format.")
    return value


def extract_bearer_token(authorization_header: str | None) -> str:
    if not authorization_header:
        raise ApiError(401, "SESSION_INVALID", "Missing Authorization bearer token.")
    parts = authorization_header.strip().split(" ", 1)
    if len(parts) != 2 or parts[0].lower() != "bearer" or not parts[1].strip():
        raise ApiError(401, "SESSION_INVALID", "Malformed Authorization header.")
    return parts[1].strip()


class AuthConsentService:
    """Synchronous MySQL-backed service with fixed InnoDB lock ordering."""

    def __init__(
        self,
        settings: Settings,
        password_service: PasswordService,
        email_sender: EmailSender,
        wechat_verifier: WechatCodeVerifier,
        apple_verifier: AppleIdentityTokenVerifier,
    ) -> None:
        self._settings = settings
        self._passwords = password_service
        self._email_sender = email_sender
        self._wechat = wechat_verifier
        self._apple = apple_verifier

    # ------------------------------------------------------------------
    # Channel guards (fail-closed)
    # ------------------------------------------------------------------
    def _require_password_enabled(self) -> None:
        if not self._settings.auth_password_enabled:
            raise ApiError(503, "AUTH_CHANNEL_DISABLED", "Password auth channel is disabled.")

    def _require_email_enabled(self) -> None:
        if not self._settings.email_delivery_enabled:
            raise ApiError(503, "AUTH_CHANNEL_DISABLED", "Email delivery channel is disabled.")

    def _require_wechat_enabled(self) -> None:
        if not self._settings.auth_wechat_enabled:
            raise ApiError(503, "AUTH_CHANNEL_DISABLED", "WeChat auth channel is disabled.")

    def _require_apple_enabled(self) -> None:
        if not self._settings.auth_apple_enabled:
            raise ApiError(503, "AUTH_CHANNEL_DISABLED", "Apple auth channel is disabled.")

    def _require_policy_version(self, policy_version: str) -> str:
        normalized = policy_version.strip()
        if normalized != self._settings.current_policy_version:
            raise ApiError(
                409,
                "POLICY_VERSION_MISMATCH",
                "Submitted policyVersion does not match current policy.",
                details={"currentPolicyVersion": self._settings.current_policy_version},
            )
        return normalized

    # ------------------------------------------------------------------
    # Internal helpers (never trust client-supplied accountId)
    # ------------------------------------------------------------------
    def _build_consent_snapshot(self, consent: AccountConsent) -> dict[str, Any]:
        return {
            "saveEnabled": bool(consent.save_enabled),
            "consentVersion": int(consent.consent_version),
            "policyVersion": str(consent.policy_version),
            "updatedAtMs": int(consent.updated_at_ms),
        }

    def _build_wardrobe_summary(self, db: Session, account_id: str) -> dict[str, Any]:
        wardrobe = db.execute(
            select(AccountWardrobe).where(AccountWardrobe.account_id == account_id)
        ).scalar_one_or_none()
        equipped = str(wardrobe.equipped_outfit) if wardrobe else "moon_collar"
        trophy = db.execute(
            select(AccountReward).where(
                AccountReward.account_id == account_id,
                AccountReward.reward_code == "star_trophy",
            )
        ).scalar_one_or_none()
        unlocked = list(DEFAULT_UNLOCKED_OUTFITS)
        if trophy is not None:
            unlocked.append("star_trophy")
            trophy_dict: dict[str, Any] = {
                "unlocked": True,
                "rewardCode": "star_trophy",
                "grantedAtMs": int(trophy.granted_at_ms),
                "sourceKind": str(trophy.source_kind),
                "sourceRecordId": str(trophy.source_record_id),
            }
        else:
            trophy_dict = {
                "unlocked": False,
                "rewardCode": "star_trophy",
                "grantedAtMs": None,
                "sourceKind": None,
                "sourceRecordId": None,
            }
        return {
            "equippedOutfit": equipped,
            "unlockedOutfits": unlocked,
            "trophy": trophy_dict,
        }

    def _init_new_account(self, db: Session, policy_version: str, now_ms: int) -> Account:
        account_id = new_public_id("acc")
        account = Account(
            account_id=account_id,
            status="active",
            created_at_ms=now_ms,
            updated_at_ms=now_ms,
            deleted_at_ms=None,
        )
        consent = AccountConsent(
            account_id=account_id,
            save_enabled=0,  # SSOT/G0: new accounts MUST default to saveEnabled=false.
            consent_version=1,
            policy_version=policy_version,
            updated_at_ms=now_ms,
        )
        wardrobe = AccountWardrobe(
            account_id=account_id,
            equipped_outfit="moon_collar",
            updated_at_ms=now_ms,
        )
        db.add_all([account, consent, wardrobe])
        db.flush()
        return account

    def _issue_session(self, db: Session, account_id: str, now_ms: int) -> tuple[AccountSession, str]:
        raw_token = generate_opaque_token(32)
        session_row = AccountSession(
            session_id=new_public_id("ses"),
            account_id=account_id,
            token_hash=sha256_hex(raw_token),
            expires_at_ms=now_ms + self._settings.session_ttl_seconds * 1000,
            revoked_at_ms=None,
            created_at_ms=now_ms,
        )
        db.add(session_row)
        db.flush()
        return session_row, raw_token

    def _build_auth_session_response(
        self,
        db: Session,
        account: Account,
        session_row: AccountSession,
        raw_token: str,
        *,
        is_new_account: bool,
    ) -> dict[str, Any]:
        consent = db.execute(
            select(AccountConsent).where(AccountConsent.account_id == account.account_id)
        ).scalar_one()
        return {
            "sessionId": str(session_row.session_id),
            "sessionToken": raw_token,
            "expiresAtMs": int(session_row.expires_at_ms),
            "accountId": str(account.account_id),
            "accountStatus": str(account.status),
            "consent": self._build_consent_snapshot(consent),
            "wardrobe": self._build_wardrobe_summary(db, str(account.account_id)),
            "isNewAccount": is_new_account,
        }

    def _revoke_all_sessions(self, db: Session, account_id: str, now_ms: int) -> None:
        db.execute(
            update(AccountSession)
            .where(
                AccountSession.account_id == account_id,
                AccountSession.revoked_at_ms.is_(None),
            )
            .values(revoked_at_ms=now_ms)
        )

    def _revoke_one_time_tokens(
        self, db: Session, account_id: str, now_ms: int, purpose: str | None = None
    ) -> None:
        stmt = update(OneTimeAuthToken).where(
            OneTimeAuthToken.account_id == account_id,
            OneTimeAuthToken.used_at_ms.is_(None),
            OneTimeAuthToken.revoked_at_ms.is_(None),
        )
        if purpose is not None:
            stmt = stmt.where(OneTimeAuthToken.purpose == purpose)
        db.execute(stmt.values(revoked_at_ms=now_ms))

    def _check_idempotency(
        self, db: Session, account_id: str, operation_type: str, request_id: str, payload_hash: str
    ) -> tuple[int, dict[str, Any]] | None:
        row = db.execute(
            select(IdempotencyRecord).where(
                IdempotencyRecord.account_id == account_id,
                IdempotencyRecord.operation_type == operation_type,
                IdempotencyRecord.request_id == request_id,
            )
        ).scalar_one_or_none()
        if row is None:
            return None
        if not constant_time_equal(str(row.payload_sha256), payload_hash):
            raise ApiError(
                409,
                "IDEMPOTENCY_CONFLICT",
                "requestId was already used with a different payload.",
            )
        return int(row.response_status), dict(row.response_body_json)

    def _save_idempotency(
        self,
        db: Session,
        account_id: str,
        operation_type: str,
        request_id: str,
        payload_hash: str,
        status_code: int,
        response_body: dict[str, Any],
        now_ms: int,
    ) -> None:
        db.add(
            IdempotencyRecord(
                account_id=account_id,
                operation_type=operation_type,
                request_id=request_id,
                payload_sha256=payload_hash,
                response_status=status_code,
                response_body_json=response_body,
                created_at_ms=now_ms,
            )
        )

    def _lock_consent_and_account(
        self, db: Session, account_id: str, *, for_password_login: bool = False
    ) -> tuple[AccountConsent, Account]:
        # Fixed lock order per Schema §1.4: account_consents -> accounts / business rows.
        consent = db.execute(
            select(AccountConsent)
            .where(AccountConsent.account_id == account_id)
            .with_for_update()
        ).scalar_one_or_none()
        account = db.execute(
            select(Account).where(Account.account_id == account_id).with_for_update()
        ).scalar_one_or_none()
        if consent is None or account is None:
            if for_password_login:
                raise ApiError(401, "AUTH_INVALID_CREDENTIALS", "Invalid username or password.")
            raise ApiError(401, "SESSION_INVALID", "Account session is no longer valid.")
        return consent, account

    def _resolve_session_row(
        self, db: Session, raw_token: str, *, allow_revoked: bool = False
    ) -> AccountSession:
        token_hash = sha256_hex(raw_token)
        session_row = db.execute(
            select(AccountSession).where(AccountSession.token_hash == token_hash)
        ).scalar_one_or_none()
        if session_row is None:
            raise ApiError(401, "SESSION_INVALID", "Session token is invalid.")
        now_ms = utc_now_ms()
        if int(session_row.expires_at_ms) <= now_ms:
            raise ApiError(401, "SESSION_INVALID", "Session token has expired.")
        if not allow_revoked and session_row.revoked_at_ms is not None:
            raise ApiError(401, "SESSION_INVALID", "Session token has been revoked.")
        return session_row

    def _resolve_active_account(self, db: Session, raw_token: str) -> tuple[AccountSession, Account]:
        session_row = self._resolve_session_row(db, raw_token)
        account = db.execute(
            select(Account).where(Account.account_id == session_row.account_id)
        ).scalar_one_or_none()
        if account is None:
            raise ApiError(401, "SESSION_INVALID", "Account no longer exists.")
        if str(account.status) != "active":
            raise ApiError(409, "ACCOUNT_DELETING", "Account is deleting or deleted.")
        return session_row, account

    # ------------------------------------------------------------------
    # Shared cross-domain helpers (used by APP-11 activity/wardrobe service)
    # ------------------------------------------------------------------
    def resolve_active_account_id(self, db: Session, raw_token: str) -> str:
        """Resolve an active authenticated accountId from a bearer token."""
        _, account = self._resolve_active_account(db, raw_token)
        return str(account.account_id)

    def lock_session_consent_account(
        self, db: Session, raw_token: str, *, for_logout: bool = False
    ) -> tuple[AccountConsent, Account, AccountSession]:
        """Lock rows in fixed order: account_consents -> accounts -> account_sessions."""
        # This must be the first DB access in the write transaction. A repeatable-read
        # snapshot from the token lookup could hide a replay committed during the
        # consent lock wait. Serialize account writes on consent as before, and let
        # subsequent reads see the winner without gap-locking absent request IDs.
        db.connection(execution_options={"isolation_level": "READ COMMITTED"})
        session_row = self._resolve_session_row(db, raw_token, allow_revoked=for_logout)
        account_id = str(session_row.account_id)
        consent, account = self._lock_consent_and_account(db, account_id)
        fresh_session = self._lock_session(db, str(session_row.session_id), allow_revoked=for_logout)
        if not for_logout and str(account.status) != "active":
            raise ApiError(409, "ACCOUNT_DELETING", "Account is deleting or deleted.")
        return consent, account, fresh_session

    def _lock_session(
        self, db: Session, session_id: str, *, allow_revoked: bool = False
    ) -> AccountSession:
        fresh_session = db.execute(
            select(AccountSession)
            .where(AccountSession.session_id == session_id)
            .with_for_update()
            # A locking read alone does not refresh an already loaded ORM object.
            .execution_options(populate_existing=True)
        ).scalar_one_or_none()
        if (
            fresh_session is None
            or (not allow_revoked and fresh_session.revoked_at_ms is not None)
            or int(fresh_session.expires_at_ms) <= utc_now_ms()
        ):
            raise ApiError(401, "SESSION_INVALID", "Session token has been revoked or expired.")
        return fresh_session

    def check_idempotency(
        self, db: Session, account_id: str, operation_type: str, request_id: str, payload_hash: str
    ) -> tuple[int, dict[str, Any]] | None:
        return self._check_idempotency(db, account_id, operation_type, request_id, payload_hash)

    def save_idempotency(
        self,
        db: Session,
        account_id: str,
        operation_type: str,
        request_id: str,
        payload_hash: str,
        status_code: int,
        response_body: dict[str, Any],
        now_ms: int,
    ) -> None:
        self._save_idempotency(
            db, account_id, operation_type, request_id, payload_hash, status_code, response_body, now_ms
        )

    def build_wardrobe_summary(self, db: Session, account_id: str) -> dict[str, Any]:
        return self._build_wardrobe_summary(db, account_id)

    # ------------------------------------------------------------------
    # GC Core Session, Consent & Deletion operations
    # ------------------------------------------------------------------
    def get_me(self, db: Session, raw_token: str) -> dict[str, Any]:
        session_row = self._resolve_session_row(db, raw_token)
        account = db.execute(
            select(Account).where(Account.account_id == session_row.account_id)
        ).scalar_one_or_none()
        if account is None:
            raise ApiError(401, "SESSION_INVALID", "Account not found.")
        consent = db.execute(
            select(AccountConsent).where(AccountConsent.account_id == account.account_id)
        ).scalar_one()
        return {
            "accountId": str(account.account_id),
            "accountStatus": str(account.status),
            "consent": self._build_consent_snapshot(consent),
            "wardrobe": self._build_wardrobe_summary(db, str(account.account_id)),
            "serverTimeMs": utc_now_ms(),
        }

    def logout(self, db: Session, raw_token: str, request_id: str) -> tuple[int, dict[str, Any]]:
        with db.begin():
            _, _, session_row = self.lock_session_consent_account(db, raw_token, for_logout=True)
            account_id = str(session_row.account_id)
            payload_hash = canonical_payload_sha256({"sessionId": str(session_row.session_id)})
            replay = self._check_idempotency(db, account_id, "auth.logout", request_id, payload_hash)
            if replay is not None:
                return replay
            if session_row.revoked_at_ms is not None:
                raise ApiError(401, "SESSION_INVALID", "Session token has been revoked.")
            now_ms = utc_now_ms()
            db.execute(
                update(AccountSession)
                .where(
                    AccountSession.session_id == session_row.session_id,
                    AccountSession.revoked_at_ms.is_(None),
                )
                .values(revoked_at_ms=now_ms)
            )
            body = {"loggedOut": True}
            self._save_idempotency(
                db, account_id, "auth.logout", request_id, payload_hash, 200, body, now_ms
            )
            return 200, body

    def update_consent(
        self,
        db: Session,
        raw_token: str,
        *,
        request_id: str,
        save_enabled: bool,
        policy_version: str,
        expected_consent_version: int | None,
    ) -> tuple[int, dict[str, Any]]:
        normalized_policy = self._require_policy_version(policy_version)
        payload_hash = canonical_payload_sha256(
            {
                "saveEnabled": save_enabled,
                "policyVersion": normalized_policy,
                "expectedConsentVersion": expected_consent_version,
            }
        )
        with db.begin():
            consent, account, _ = self.lock_session_consent_account(db, raw_token)
            account_id = str(account.account_id)

            replay = self._check_idempotency(
                db, account_id, "consent.update", request_id, payload_hash
            )
            if replay is not None:
                return replay

            if (
                expected_consent_version is not None
                and int(consent.consent_version) != expected_consent_version
            ):
                raise ApiError(
                    409,
                    "VERSION_CONFLICT",
                    "Consent version is stale.",
                    details={"current": self._build_consent_snapshot(consent)},
                )

            now_ms = utc_now_ms()
            consent.save_enabled = 1 if save_enabled else 0
            consent.consent_version = int(consent.consent_version) + 1
            consent.policy_version = normalized_policy
            consent.updated_at_ms = now_ms
            db.flush()

            body = self._build_consent_snapshot(consent)
            self._save_idempotency(
                db, account_id, "consent.update", request_id, payload_hash, 200, body, now_ms
            )
            return 200, body

    def create_deletion_request(
        self,
        db: Session,
        raw_token: str,
        *,
        request_id: str,
        confirm_text: str,
        policy_version: str,
    ) -> tuple[int, dict[str, Any]]:
        normalized_policy = self._require_policy_version(policy_version)
        if confirm_text.strip() != "DELETE":
            raise ApiError(
                400,
                "VALIDATION_ERROR",
                "confirmText must equal 'DELETE' to confirm account deletion.",
            )
        payload_hash = canonical_payload_sha256(
            {"confirmText": "DELETE", "policyVersion": normalized_policy}
        )
        with db.begin():
            _, account, _ = self.lock_session_consent_account(db, raw_token)
            account_id = str(account.account_id)

            now_ms = utc_now_ms()
            sla_deadline_ms = add_business_days_ms(
                now_ms, self._settings.deletion_sla_business_days
            )
            status_token = generate_opaque_token(32)
            status_token_expires_ms = now_ms + self._settings.deletion_status_token_ttl_seconds * 1000
            deletion_request_id = new_public_id("del")

            account.status = "deleting"
            account.updated_at_ms = now_ms
            self._revoke_all_sessions(db, account_id, now_ms)
            self._revoke_one_time_tokens(db, account_id, now_ms)

            req = AccountDeletionRequest(
                deletion_request_id=deletion_request_id,
                account_id=account_id,
                policy_version=normalized_policy,
                status="pending",
                requested_at_ms=now_ms,
                sla_deadline_at_ms=sla_deadline_ms,
                completed_at_ms=None,
                status_token_hash=sha256_hex(status_token),
                status_token_expires_at_ms=status_token_expires_ms,
            )
            db.add(req)
            # Never persist plaintext statusToken in idempotency_records.
            self._save_idempotency(
                db,
                account_id,
                "account.deletion.create",
                request_id,
                payload_hash,
                202,
                {"deletionRequestId": deletion_request_id, "accepted": True},
                now_ms,
            )
            db.flush()
            return 202, {
                "deletionRequestId": deletion_request_id,
                "status": "pending",
                "requestedAtMs": now_ms,
                "slaDeadlineAtMs": sla_deadline_ms,
                "completedAtMs": None,
                "statusToken": status_token,
                "statusTokenExpiresAtMs": status_token_expires_ms,
            }

    def get_deletion_request_status(
        self, db: Session, deletion_request_id: str, raw_status_token: str
    ) -> dict[str, Any]:
        req = db.execute(
            select(AccountDeletionRequest).where(
                AccountDeletionRequest.deletion_request_id == deletion_request_id
            )
        ).scalar_one_or_none()
        if req is None or not req.status_token_hash:
            raise ApiError(401, "SESSION_INVALID", "Invalid deletion status token.")
        token_hash = sha256_hex(raw_status_token)
        if not constant_time_equal(str(req.status_token_hash), token_hash):
            raise ApiError(401, "SESSION_INVALID", "Invalid deletion status token.")
        if (
            req.status_token_expires_at_ms is None
            or int(req.status_token_expires_at_ms) <= utc_now_ms()
            or str(req.status) == "completed"
        ):
            raise ApiError(401, "SESSION_INVALID", "Deletion status token has expired.")
        return {
            "deletionRequestId": str(req.deletion_request_id),
            "status": str(req.status),
            "requestedAtMs": int(req.requested_at_ms),
            "slaDeadlineAtMs": int(req.sla_deadline_at_ms),
            "completedAtMs": int(req.completed_at_ms) if req.completed_at_ms is not None else None,
        }

    # ------------------------------------------------------------------
    # Password registration, login, change & email-based recovery
    # ------------------------------------------------------------------
    def register_password(
        self,
        db: Session,
        *,
        request_id: str,
        username: str,
        password: str,
        accepted_policy_version: str,
    ) -> dict[str, Any]:
        self._require_password_enabled()
        policy_version = self._require_policy_version(accepted_policy_version)
        username_norm = username.strip().lower()
        username_display = username.strip()
        password_hash = self._passwords.hash_password(password)
        now_ms = utc_now_ms()
        try:
            with db.begin():
                existing = db.execute(
                    select(AccountCredential.account_id).where(
                        AccountCredential.username_norm == username_norm
                    )
                ).scalar_one_or_none()
                if existing is not None:
                    raise ApiError(409, "USERNAME_TAKEN", "Username is already registered.")
                account = self._init_new_account(db, policy_version, now_ms)
                cred = AccountCredential(
                    account_id=str(account.account_id),
                    username_norm=username_norm,
                    username_display=username_display,
                    password_hash=password_hash,
                    email_norm=None,
                    email_verified_at_ms=None,
                    failed_login_count=0,
                    locked_until_ms=None,
                    password_updated_at_ms=now_ms,
                    created_at_ms=now_ms,
                    updated_at_ms=now_ms,
                )
                db.add(cred)
                session_row, raw_token = self._issue_session(db, str(account.account_id), now_ms)
                db.flush()
                return self._build_auth_session_response(
                    db, account, session_row, raw_token, is_new_account=True
                )
        except IntegrityError:
            raise ApiError(409, "USERNAME_TAKEN", "Username is already registered.") from None

    def login_password(self, db: Session, *, username: str, password: str) -> dict[str, Any]:
        self._require_password_enabled()
        username_norm = username.strip().lower()
        now_ms = utc_now_ms()

        cred = db.execute(
            select(AccountCredential).where(AccountCredential.username_norm == username_norm)
        ).scalar_one_or_none()
        if cred is None:
            db.rollback()
            self._passwords.burn_verify_cost(password)
            raise ApiError(401, "AUTH_INVALID_CREDENTIALS", "Invalid username or password.")

        cred_account_id = str(cred.account_id)
        cred_password_hash = str(cred.password_hash)
        cred_locked_until = int(cred.locked_until_ms) if cred.locked_until_ms is not None else None
        # Release read snapshot before running Argon2id CPU work (no ORM access after rollback).
        db.rollback()

        if cred_locked_until is not None and cred_locked_until > now_ms:
            raise ApiError(
                429,
                "AUTH_ACCOUNT_LOCKED",
                "Account is temporarily locked after too many failed attempts.",
                retryable=True,
                details={"lockedUntilMs": cred_locked_until},
            )

        password_ok = self._passwords.verify_password(cred_password_hash, password)
        need_rehash = password_ok and self._passwords.needs_rehash(cred_password_hash)
        new_hash = self._passwords.hash_password(password) if need_rehash else None

        deferred_error: ApiError | None = None
        response_body: dict[str, Any] | None = None
        with db.begin():
            _, account = self._lock_consent_and_account(db, cred_account_id, for_password_login=True)
            locked_cred = db.execute(
                select(AccountCredential)
                .where(AccountCredential.account_id == cred_account_id)
                .with_for_update()
                .execution_options(populate_existing=True)
            ).scalar_one_or_none()
            if (
                locked_cred is None
                or not constant_time_equal(str(locked_cred.password_hash), cred_password_hash)
            ):
                # Argon2 ran outside this transaction. Never apply its result to
                # a removed or superseded credential, including failed attempts.
                raise ApiError(401, "AUTH_INVALID_CREDENTIALS", "Invalid username or password.")

            now_ms = utc_now_ms()
            if locked_cred.locked_until_ms is not None and int(locked_cred.locked_until_ms) > now_ms:
                raise ApiError(
                    429,
                    "AUTH_ACCOUNT_LOCKED",
                    "Account is temporarily locked after too many failed attempts.",
                    retryable=True,
                    details={"lockedUntilMs": int(locked_cred.locked_until_ms)},
                )

            if not password_ok:
                failures = int(locked_cred.failed_login_count) + 1
                locked_cred.failed_login_count = failures
                locked_cred.updated_at_ms = now_ms
                if failures >= self._settings.login_max_failures:
                    locked_until = now_ms + self._settings.login_lockout_seconds * 1000
                    locked_cred.locked_until_ms = locked_until
                    locked_cred.failed_login_count = 0
                    deferred_error = ApiError(
                        429,
                        "AUTH_ACCOUNT_LOCKED",
                        "Account is temporarily locked after too many failed attempts.",
                        retryable=True,
                        details={"lockedUntilMs": locked_until},
                    )
                else:
                    deferred_error = ApiError(
                        401, "AUTH_INVALID_CREDENTIALS", "Invalid username or password."
                    )
                db.flush()
            elif str(account.status) != "active":
                raise ApiError(409, "ACCOUNT_DELETING", "Account is deleting or deleted.")
            else:
                locked_cred.failed_login_count = 0
                locked_cred.locked_until_ms = None
                if new_hash is not None:
                    locked_cred.password_hash = new_hash
                locked_cred.updated_at_ms = now_ms
                session_row, raw_token = self._issue_session(db, str(account.account_id), now_ms)
                db.flush()
                response_body = self._build_auth_session_response(
                    db, account, session_row, raw_token, is_new_account=False
                )
        if deferred_error is not None:
            raise deferred_error
        assert response_body is not None
        return response_body

    def change_password(
        self,
        db: Session,
        raw_token: str,
        *,
        request_id: str,
        current_password: str,
        new_password: str,
    ) -> tuple[int, dict[str, Any]]:
        self._require_password_enabled()
        session_row, account = self._resolve_active_account(db, raw_token)
        account_id = str(account.account_id)
        cred_read = db.execute(
            select(AccountCredential).where(AccountCredential.account_id == account_id)
        ).scalar_one_or_none()
        session_id = str(session_row.session_id)
        cred_password_hash = str(cred_read.password_hash) if cred_read is not None else None
        db.rollback()
        if cred_password_hash is None:
            raise ApiError(401, "AUTH_INVALID_CREDENTIALS", "Password login is not bound to this account.")
        if not self._passwords.verify_password(cred_password_hash, current_password):
            raise ApiError(401, "AUTH_INVALID_CREDENTIALS", "Current password is incorrect.")

        new_hash = self._passwords.hash_password(new_password)
        payload_hash = canonical_payload_sha256(
            {"op": "password.change", "newPasswordSha256": sha256_hex(new_password)}
        )
        with db.begin():
            _, locked_account = self._lock_consent_and_account(db, account_id)
            self._lock_session(db, session_id)
            if str(locked_account.status) != "active":
                raise ApiError(409, "ACCOUNT_DELETING", "Account is deleting or deleted.")

            replay = self._check_idempotency(
                db, account_id, "auth.password.change", request_id, payload_hash
            )
            if replay is not None:
                return replay

            cred = db.execute(
                select(AccountCredential)
                .where(AccountCredential.account_id == account_id)
                .with_for_update()
            ).scalar_one()
            now_ms = utc_now_ms()
            cred.password_hash = new_hash
            cred.password_updated_at_ms = now_ms
            cred.failed_login_count = 0
            cred.locked_until_ms = None
            cred.updated_at_ms = now_ms
            self._revoke_all_sessions(db, account_id, now_ms)
            self._revoke_one_time_tokens(db, account_id, now_ms, purpose="password_reset")
            body = {"ok": True}
            self._save_idempotency(
                db, account_id, "auth.password.change", request_id, payload_hash, 200, body, now_ms
            )
            return 200, body

    def request_email_bind(
        self,
        db: Session,
        raw_token: str,
        *,
        request_id: str,
        email: str,
    ) -> tuple[int, dict[str, Any]]:
        self._require_password_enabled()
        self._require_email_enabled()
        session_row, account = self._resolve_active_account(db, raw_token)
        session_id = str(session_row.session_id)
        account_id = str(account.account_id)
        db.rollback()
        email_norm = normalize_email(email)
        payload_hash = canonical_payload_sha256({"email": email_norm})

        with db.begin():
            _, locked_account = self._lock_consent_and_account(db, account_id)
            self._lock_session(db, session_id)
            if str(locked_account.status) != "active":
                raise ApiError(409, "ACCOUNT_DELETING", "Account is deleting or deleted.")

            replay = self._check_idempotency(
                db, account_id, "me.email.bind", request_id, payload_hash
            )
            if replay is not None:
                return replay

            cred = db.execute(
                select(AccountCredential).where(AccountCredential.account_id == account_id)
            ).scalar_one_or_none()
            if cred is None:
                raise ApiError(400, "VALIDATION_ERROR", "Account has no password credential.")

            existing_owner = db.execute(
                select(AccountCredential.account_id).where(
                    AccountCredential.active_verified_email == email_norm,
                    AccountCredential.account_id != account_id,
                )
            ).scalar_one_or_none()
            if existing_owner is not None:
                raise ApiError(409, "VERSION_CONFLICT", "Email is already verified by another account.")

            now_ms = utc_now_ms()
            expires_at_ms = now_ms + self._settings.email_verify_token_ttl_seconds * 1000
            self._revoke_one_time_tokens(db, account_id, now_ms, purpose="email_verify")
            raw_verify_token = generate_opaque_token(32)
            db.add(
                OneTimeAuthToken(
                    account_id=account_id,
                    purpose="email_verify",
                    target_email_norm=email_norm,
                    token_hash=sha256_hex(raw_verify_token),
                    expires_at_ms=expires_at_ms,
                    used_at_ms=None,
                    revoked_at_ms=None,
                    created_at_ms=now_ms,
                )
            )
            body = {"accepted": True}
            self._save_idempotency(
                db, account_id, "me.email.bind", request_id, payload_hash, 202, body, now_ms
            )
            # Flush first so a failed constraint cannot send an unusable token.
            # Only publish the replayable 202 after the sender accepts the message.
            db.flush()
            try:
                self._email_sender.send_email_verification(email_norm, raw_verify_token, expires_at_ms)
            except Exception:
                # Roll back the token, old-token revocation and idempotency record together.
                raise ApiError(
                    503, "SERVICE_UNAVAILABLE", "Mail delivery unavailable.", retryable=True
                ) from None
        return 202, {"accepted": True}

    def _lock_mail_owner(self, db: Session, account_id: str) -> AccountCredential | None:
        # Current reads, in the same order as deletion. Never re-create personal
        # data if a cleanup committed between the initial lookup and these locks.
        consent = db.scalar(select(AccountConsent.account_id).where(
            AccountConsent.account_id == account_id
        ).with_for_update())
        state = db.scalar(select(Account.status).where(
            Account.account_id == account_id
        ).with_for_update())
        if consent is None or state != "active":
            return None
        return db.scalar(select(AccountCredential).where(
            AccountCredential.account_id == account_id
        ).with_for_update())

    def _lock_mail_token(
        self, db: Session, token_hash: str, purpose: str
    ) -> tuple[OneTimeAuthToken, AccountCredential]:
        match = (OneTimeAuthToken.token_hash == token_hash, OneTimeAuthToken.purpose == purpose)
        owner = db.scalar(select(OneTimeAuthToken.account_id).where(*match))
        cred = self._lock_mail_owner(db, owner) if owner is not None else None
        token = db.scalar(
            select(OneTimeAuthToken).where(*match).with_for_update()
        ) if cred is not None else None
        if (
            token is None or cred is None or token.account_id != owner
            or token.used_at_ms is not None or token.revoked_at_ms is not None
            or int(token.expires_at_ms) <= utc_now_ms()
            or (purpose == "password_reset" and token.target_email_norm != cred.active_verified_email)
        ):
            raise ApiError(400, "TOKEN_INVALID_OR_EXPIRED", "Token is invalid or expired.")
        return token, cred

    def verify_email_token(self, db: Session, *, verify_token: str) -> dict[str, Any]:
        self._require_password_enabled()
        token_hash = sha256_hex(verify_token)
        try:
            with db.begin():
                token_row, cred = self._lock_mail_token(db, token_hash, "email_verify")
                now_ms = utc_now_ms()
                if cred.active_verified_email != token_row.target_email_norm:
                    self._revoke_one_time_tokens(
                        db, str(cred.account_id), now_ms, purpose="password_reset"
                    )
                cred.email_norm = str(token_row.target_email_norm)
                cred.email_verified_at_ms = now_ms
                cred.updated_at_ms = now_ms
                token_row.used_at_ms = now_ms
                db.flush()
                return {"ok": True}
        except IntegrityError:
            raise ApiError(409, "VERSION_CONFLICT", "Email is already verified by another account.") from None

    def request_password_reset(self, db: Session, *, email: str) -> dict[str, Any]:
        self._require_password_enabled()
        self._require_email_enabled()
        email_norm = normalize_email(email)

        with db.begin():
            owner = db.scalar(select(AccountCredential.account_id).where(
                AccountCredential.active_verified_email == email_norm
            ))
            cred = self._lock_mail_owner(db, owner) if owner is not None else None
            if cred is not None and cred.active_verified_email == email_norm:
                now_ms = utc_now_ms()
                expires_at_ms = now_ms + self._settings.reset_token_ttl_seconds * 1000
                self._revoke_one_time_tokens(db, str(cred.account_id), now_ms, purpose="password_reset")
                raw_reset_token = generate_opaque_token(32)
                db.add(
                    OneTimeAuthToken(
                        account_id=str(cred.account_id),
                        purpose="password_reset",
                        target_email_norm=email_norm,
                        token_hash=sha256_hex(raw_reset_token),
                        expires_at_ms=expires_at_ms,
                        used_at_ms=None,
                        revoked_at_ms=None,
                        created_at_ms=now_ms,
                    )
                )
                db.flush()
                try:
                    self._email_sender.send_password_reset(email_norm, raw_reset_token, expires_at_ms)
                except Exception:
                    # Don't invalidate an earlier working token or disclose account existence.
                    db.rollback()
                    logger.warning("Password reset email unavailable")
        # Always non-enumerating 202.
        return {"accepted": True}

    def confirm_password_reset(
        self,
        db: Session,
        *,
        request_id: str,
        reset_token: str,
        new_password: str,
    ) -> dict[str, Any]:
        self._require_password_enabled()
        token_hash = sha256_hex(reset_token)
        new_hash = self._passwords.hash_password(new_password)
        with db.begin():
            token_row, cred = self._lock_mail_token(db, token_hash, "password_reset")
            now_ms = utc_now_ms()
            account_id = str(cred.account_id)
            cred.password_hash = new_hash
            cred.password_updated_at_ms = now_ms
            cred.failed_login_count = 0
            cred.locked_until_ms = None
            cred.updated_at_ms = now_ms
            token_row.used_at_ms = now_ms
            self._revoke_all_sessions(db, account_id, now_ms)
            self._revoke_one_time_tokens(db, account_id, now_ms, purpose="password_reset")
            db.flush()
            return {"ok": True}

    # ------------------------------------------------------------------
    # WeChat miniapp one-time challenge login (default fail-closed)
    # ------------------------------------------------------------------
    def create_wechat_challenge(
        self, db: Session, *, request_id: str, device_binding_hash: str
    ) -> dict[str, Any]:
        self._require_wechat_enabled()
        now_ms = utc_now_ms()
        challenge_id = new_public_id("wxc")
        challenge_secret = generate_opaque_token(32)
        expires_at_ms = now_ms + self._settings.challenge_ttl_seconds * 1000
        with db.begin():
            db.add(
                WechatLoginChallenge(
                    challenge_id=challenge_id,
                    challenge_secret_hash=sha256_hex(challenge_secret),
                    device_binding_hash=device_binding_hash.lower(),
                    status="pending",
                    expires_at_ms=expires_at_ms,
                    created_at_ms=now_ms,
                    updated_at_ms=now_ms,
                )
            )
            db.flush()
        return {
            "challengeId": challenge_id,
            "challengeSecret": challenge_secret,
            "status": "pending",
            "expiresAtMs": expires_at_ms,
        }

    def confirm_wechat_challenge(
        self, db: Session, *, challenge_id: str, wechat_code: str
    ) -> dict[str, Any]:
        self._require_wechat_enabled()
        # Verify external code BEFORE acquiring InnoDB row lock.
        try:
            identity = self._wechat.verify_code(wechat_code)
        except ProviderUnavailable:
            raise ApiError(503, "SERVICE_UNAVAILABLE", "WeChat unavailable.", retryable=True) from None
        except Exception:
            raise ApiError(
                401, "AUTH_INVALID_CREDENTIALS", "WeChat login code verification failed."
            ) from None
        expired_error = False
        result: dict[str, Any] | None = None
        with db.begin():
            now_ms = utc_now_ms()
            row = db.execute(
                select(WechatLoginChallenge)
                .where(WechatLoginChallenge.challenge_id == challenge_id)
                .with_for_update()
            ).scalar_one_or_none()
            if row is None:
                raise ApiError(409, "CHALLENGE_INVALID", "Login challenge not found.")
            if int(row.expires_at_ms) <= now_ms:
                row.status = "expired"
                row.updated_at_ms = now_ms
                db.flush()
                expired_error = True
            elif str(row.status) != "pending":
                raise ApiError(409, "CHALLENGE_INVALID", "Login challenge is no longer pending.")
            else:
                row.status = "confirmed"
                row.confirmed_open_id = identity.open_id
                row.confirmed_union_id = identity.union_id
                row.confirmed_at_ms = now_ms
                row.updated_at_ms = now_ms
                db.flush()
                result = {
                    "challengeId": str(row.challenge_id),
                    "status": "confirmed",
                    "expiresAtMs": int(row.expires_at_ms),
                }
        if expired_error:
            raise ApiError(409, "CHALLENGE_INVALID", "Login challenge has expired.")
        assert result is not None
        return result

    def cancel_wechat_challenge(
        self,
        db: Session,
        *,
        challenge_id: str,
        challenge_secret: str,
        device_binding_hash: str,
    ) -> dict[str, Any]:
        self._require_wechat_enabled()
        with db.begin():
            now_ms = utc_now_ms()
            row = db.execute(
                select(WechatLoginChallenge)
                .where(WechatLoginChallenge.challenge_id == challenge_id)
                .with_for_update()
            ).scalar_one_or_none()
            if (
                row is None
                or not constant_time_equal(str(row.challenge_secret_hash), sha256_hex(challenge_secret))
                or not constant_time_equal(str(row.device_binding_hash), device_binding_hash.lower())
                or str(row.status) not in {"pending", "confirmed"}
            ):
                raise ApiError(409, "CHALLENGE_INVALID", "Login challenge cannot be cancelled.")
            row.status = "cancelled"
            row.updated_at_ms = now_ms
            db.flush()
            return {
                "challengeId": str(row.challenge_id),
                "status": "cancelled",
                "expiresAtMs": int(row.expires_at_ms),
            }

    def exchange_wechat_challenge(
        self,
        db: Session,
        *,
        challenge_id: str,
        challenge_secret: str,
        device_binding_hash: str,
        accepted_policy_version: str,
    ) -> dict[str, Any]:
        self._require_wechat_enabled()
        policy_version = self._require_policy_version(accepted_policy_version)
        expired_error = False
        result: dict[str, Any] | None = None
        with db.begin():
            now_ms = utc_now_ms()
            row = db.execute(
                select(WechatLoginChallenge)
                .where(WechatLoginChallenge.challenge_id == challenge_id)
                .with_for_update()
            ).scalar_one_or_none()
            if row is None:
                raise ApiError(409, "CHALLENGE_INVALID", "Login challenge is invalid.")
            if not constant_time_equal(str(row.challenge_secret_hash), sha256_hex(challenge_secret)):
                raise ApiError(409, "CHALLENGE_INVALID", "Login challenge secret mismatch.")
            if not constant_time_equal(str(row.device_binding_hash), device_binding_hash.lower()):
                raise ApiError(409, "CHALLENGE_INVALID", "Login challenge device binding mismatch.")
            if int(row.expires_at_ms) <= now_ms:
                row.status = "expired"
                row.updated_at_ms = now_ms
                db.flush()
                expired_error = True
            elif str(row.status) != "confirmed" or not row.confirmed_open_id:
                raise ApiError(409, "CHALLENGE_INVALID", "Login challenge is not ready to exchange.")
            else:
                account, is_new = self._find_or_create_external_account(
                    db,
                    provider="wechat_miniapp",
                    provider_subject=str(row.confirmed_open_id),
                    union_id=str(row.confirmed_union_id) if row.confirmed_union_id else None,
                    policy_version=policy_version,
                    now_ms=now_ms,
                )
                row.status = "consumed"
                row.consumed_account_id = str(account.account_id)
                row.consumed_at_ms = now_ms
                row.updated_at_ms = now_ms
                session_row, raw_token = self._issue_session(db, str(account.account_id), now_ms)
                db.flush()
                result = self._build_auth_session_response(
                    db, account, session_row, raw_token, is_new_account=is_new
                )
        if expired_error:
            raise ApiError(409, "CHALLENGE_INVALID", "Login challenge has expired.")
        assert result is not None
        return result

    # ------------------------------------------------------------------
    # iOS Apple Identity Token exchange (default fail-closed)
    # ------------------------------------------------------------------
    def exchange_apple_identity(
        self,
        db: Session,
        *,
        identity_token: str,
        nonce: str,
        accepted_policy_version: str,
    ) -> dict[str, Any]:
        self._require_apple_enabled()
        policy_version = self._require_policy_version(accepted_policy_version)
        try:
            verified = self._apple.verify_identity_token(identity_token, nonce)
        except ProviderUnavailable:
            raise ApiError(503, "SERVICE_UNAVAILABLE", "Apple unavailable.", retryable=True) from None
        except Exception:
            raise ApiError(401, "AUTH_INVALID_CREDENTIALS", "Apple identity token verification failed.") from None
        with db.begin():
            now_ms = utc_now_ms()
            account, is_new = self._find_or_create_external_account(
                db,
                provider="apple",
                provider_subject=verified.sub,
                union_id=None,
                policy_version=policy_version,
                now_ms=now_ms,
            )
            session_row, raw_token = self._issue_session(db, str(account.account_id), now_ms)
            db.flush()
            return self._build_auth_session_response(
                db, account, session_row, raw_token, is_new_account=is_new
            )

    def _find_or_create_external_account(
        self,
        db: Session,
        *,
        provider: str,
        provider_subject: str,
        union_id: str | None,
        policy_version: str,
        now_ms: int,
    ) -> tuple[Account, bool]:
        # D4: NEVER merge by nickname, unverified email, or union_id.
        ext = db.execute(
            select(ExternalIdentity).where(
                ExternalIdentity.provider == provider,
                ExternalIdentity.provider_subject == provider_subject,
            )
        ).scalar_one_or_none()
        if ext is not None:
            account = db.execute(
                select(Account).where(Account.account_id == ext.account_id).with_for_update()
            ).scalar_one()
            if str(account.status) != "active":
                raise ApiError(409, "ACCOUNT_DELETING", "Account is deleting or deleted.")
            return account, False

        account = self._init_new_account(db, policy_version, now_ms)
        db.add(
            ExternalIdentity(
                account_id=str(account.account_id),
                provider=provider,
                provider_subject=provider_subject,
                union_id=union_id,
                created_at_ms=now_ms,
            )
        )
        try:
            db.flush()
        except IntegrityError as exc:
            # Another first sign-in can commit this provider/subject after lookup.
            # Roll back the entire provisional account (and any challenge changes).
            # A fresh verified attempt will resolve the winning identity normally.
            if exc.orig.args[:1] != (1062,) or "uq_ext_provider_subject" not in str(exc.orig):
                raise
            raise ApiError(
                503, "SERVICE_UNAVAILABLE", "Concurrent external login. Please retry.", retryable=True
            ) from None
        return account, True
