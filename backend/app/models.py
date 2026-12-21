"""SQLAlchemy 2 declarative models for APP-09 (core/auth), APP-11 (activity), and APP-13 (journals)."""

from __future__ import annotations

from sqlalchemy import (
    CheckConstraint,
    Column,
    Computed,
    Enum,
    ForeignKey,
    Index,
    JSON,
    UniqueConstraint,
)
from sqlalchemy.dialects.mysql import BIGINT, CHAR, INTEGER, SMALLINT, TINYINT, VARCHAR
from sqlalchemy.orm import DeclarativeBase


class Base(DeclarativeBase):
    """Declarative base for linear Alembic metadata."""


def _ascii_bin(length: int) -> VARCHAR:
    return VARCHAR(length, charset="ascii", collation="ascii_bin")


def _ascii_char_bin(length: int) -> CHAR:
    return CHAR(length, charset="ascii", collation="ascii_bin")


class Account(Base):
    __tablename__ = "accounts"
    __table_args__ = {"mysql_charset": "utf8mb4", "mysql_collate": "utf8mb4_0900_ai_ci"}

    id = Column(BIGINT(unsigned=True), primary_key=True, autoincrement=True)
    account_id = Column(_ascii_bin(64), nullable=False, unique=True)
    status = Column(
        Enum("active", "deleting", "deleted", name="account_status_enum"),
        nullable=False,
        server_default="active",
    )
    created_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    updated_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    deleted_at_ms = Column(BIGINT(unsigned=True), nullable=True)


class AccountSession(Base):
    __tablename__ = "account_sessions"
    __table_args__ = (
        Index("idx_sessions_account_active", "account_id", "revoked_at_ms", "expires_at_ms"),
        {"mysql_charset": "utf8mb4", "mysql_collate": "utf8mb4_0900_ai_ci"},
    )

    id = Column(BIGINT(unsigned=True), primary_key=True, autoincrement=True)
    session_id = Column(_ascii_bin(64), nullable=False, unique=True)
    account_id = Column(
        _ascii_bin(64),
        ForeignKey("accounts.account_id", name="fk_sessions_account"),
        nullable=False,
    )
    token_hash = Column(_ascii_char_bin(64), nullable=False, unique=True)
    expires_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    revoked_at_ms = Column(BIGINT(unsigned=True), nullable=True)
    created_at_ms = Column(BIGINT(unsigned=True), nullable=False)


class AccountConsent(Base):
    __tablename__ = "account_consents"
    __table_args__ = {"mysql_charset": "utf8mb4", "mysql_collate": "utf8mb4_0900_ai_ci"}

    account_id = Column(
        _ascii_bin(64),
        ForeignKey("accounts.account_id", name="fk_consents_account"),
        primary_key=True,
    )
    save_enabled = Column(TINYINT(1), nullable=False, server_default="0")
    consent_version = Column(INTEGER(unsigned=True), nullable=False, server_default="1")
    policy_version = Column(_ascii_bin(32), nullable=False)
    updated_at_ms = Column(BIGINT(unsigned=True), nullable=False)


class AccountWardrobe(Base):
    __tablename__ = "account_wardrobes"
    __table_args__ = {"mysql_charset": "utf8mb4", "mysql_collate": "utf8mb4_0900_ai_ci"}

    account_id = Column(
        _ascii_bin(64),
        ForeignKey("accounts.account_id", name="fk_wardrobes_account"),
        primary_key=True,
    )
    equipped_outfit = Column(
        Enum(
            "moon_collar",
            "amber_headband",
            "moon_pillow",
            "cloud_cap",
            "aurora_phones",
            "star_trophy",
            name="outfit_id_enum",
        ),
        nullable=False,
        server_default="moon_collar",
    )
    updated_at_ms = Column(BIGINT(unsigned=True), nullable=False)


class AccountReward(Base):
    __tablename__ = "account_rewards"
    __table_args__ = (
        UniqueConstraint("account_id", "reward_code", name="uq_rewards_account_code"),
        {"mysql_charset": "utf8mb4", "mysql_collate": "utf8mb4_0900_ai_ci"},
    )

    id = Column(BIGINT(unsigned=True), primary_key=True, autoincrement=True)
    account_id = Column(
        _ascii_bin(64),
        ForeignKey("accounts.account_id", name="fk_rewards_account"),
        nullable=False,
    )
    reward_code = Column(_ascii_bin(32), nullable=False)
    source_kind = Column(
        Enum("workout", "sleep_session", name="reward_source_kind_enum"),
        nullable=False,
    )
    source_record_id = Column(_ascii_bin(64), nullable=False)
    granted_at_ms = Column(BIGINT(unsigned=True), nullable=False)


class IdempotencyRecord(Base):
    __tablename__ = "idempotency_records"
    __table_args__ = (
        UniqueConstraint("account_id", "operation_type", "request_id", name="uq_idem_key"),
        {"mysql_charset": "utf8mb4", "mysql_collate": "utf8mb4_0900_ai_ci"},
    )

    id = Column(BIGINT(unsigned=True), primary_key=True, autoincrement=True)
    account_id = Column(
        _ascii_bin(64),
        ForeignKey("accounts.account_id", name="fk_idem_account"),
        nullable=False,
    )
    operation_type = Column(_ascii_bin(48), nullable=False)
    request_id = Column(_ascii_bin(64), nullable=False)
    payload_sha256 = Column(_ascii_char_bin(64), nullable=False)
    response_status = Column(SMALLINT(unsigned=True), nullable=False)
    response_body_json = Column(JSON, nullable=False)
    created_at_ms = Column(BIGINT(unsigned=True), nullable=False)


class AccountDeletionRequest(Base):
    __tablename__ = "account_deletion_requests"
    __table_args__ = (
        Index("idx_del_account", "account_id", "requested_at_ms"),
        UniqueConstraint("status_token_hash", name="uq_del_status_token_hash"),
        {"mysql_charset": "utf8mb4", "mysql_collate": "utf8mb4_0900_ai_ci"},
    )

    id = Column(BIGINT(unsigned=True), primary_key=True, autoincrement=True)
    deletion_request_id = Column(_ascii_bin(64), nullable=False, unique=True)
    account_id = Column(
        _ascii_bin(64),
        ForeignKey("accounts.account_id", name="fk_del_account"),
        nullable=False,
    )
    policy_version = Column(_ascii_bin(32), nullable=False)
    status = Column(
        Enum("pending", "processing", "completed", name="deletion_status_enum"),
        nullable=False,
        server_default="pending",
    )
    requested_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    sla_deadline_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    completed_at_ms = Column(BIGINT(unsigned=True), nullable=True)
    status_token_hash = Column(_ascii_char_bin(64), nullable=True)
    status_token_expires_at_ms = Column(BIGINT(unsigned=True), nullable=True)


class AccountCredential(Base):
    __tablename__ = "account_credentials"
    __table_args__ = (
        UniqueConstraint("username_norm", name="uq_cred_username_norm"),
        UniqueConstraint("active_verified_email", name="uq_cred_verified_email"),
        {"mysql_charset": "utf8mb4", "mysql_collate": "utf8mb4_0900_ai_ci"},
    )

    account_id = Column(
        _ascii_bin(64),
        ForeignKey("accounts.account_id", name="fk_cred_account"),
        primary_key=True,
    )
    username_norm = Column(_ascii_bin(64), nullable=False)
    username_display = Column(
        VARCHAR(64, charset="utf8mb4", collation="utf8mb4_bin"), nullable=False
    )
    password_hash = Column(_ascii_bin(255), nullable=False)
    email_norm = Column(_ascii_bin(254), nullable=True)
    email_verified_at_ms = Column(BIGINT(unsigned=True), nullable=True)
    active_verified_email = Column(
        _ascii_bin(254),
        Computed("IF(email_verified_at_ms IS NOT NULL, email_norm, NULL)", persisted=True),
        nullable=True,
    )
    failed_login_count = Column(INTEGER(unsigned=True), nullable=False, server_default="0")
    locked_until_ms = Column(BIGINT(unsigned=True), nullable=True)
    password_updated_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    created_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    updated_at_ms = Column(BIGINT(unsigned=True), nullable=False)


class ExternalIdentity(Base):
    __tablename__ = "external_identities"
    __table_args__ = (
        UniqueConstraint("provider", "provider_subject", name="uq_ext_provider_subject"),
        Index("idx_ext_account", "account_id"),
        {"mysql_charset": "utf8mb4", "mysql_collate": "utf8mb4_0900_ai_ci"},
    )

    id = Column(BIGINT(unsigned=True), primary_key=True, autoincrement=True)
    account_id = Column(
        _ascii_bin(64),
        ForeignKey("accounts.account_id", name="fk_ext_account"),
        nullable=False,
    )
    provider = Column(
        Enum("wechat_miniapp", "apple", name="ext_provider_enum"),
        nullable=False,
    )
    provider_subject = Column(_ascii_bin(128), nullable=False)
    union_id = Column(_ascii_bin(128), nullable=True)
    created_at_ms = Column(BIGINT(unsigned=True), nullable=False)


class WechatLoginChallenge(Base):
    __tablename__ = "wechat_login_challenges"
    __table_args__ = (
        Index("idx_wx_challenge_status_exp", "status", "expires_at_ms"),
        {"mysql_charset": "utf8mb4", "mysql_collate": "utf8mb4_0900_ai_ci"},
    )

    id = Column(BIGINT(unsigned=True), primary_key=True, autoincrement=True)
    challenge_id = Column(_ascii_bin(64), nullable=False, unique=True)
    challenge_secret_hash = Column(_ascii_char_bin(64), nullable=False)
    device_binding_hash = Column(_ascii_char_bin(64), nullable=False)
    status = Column(
        Enum("pending", "confirmed", "cancelled", "consumed", "expired", name="wx_challenge_status_enum"),
        nullable=False,
        server_default="pending",
    )
    confirmed_open_id = Column(_ascii_bin(128), nullable=True)
    confirmed_union_id = Column(_ascii_bin(128), nullable=True)
    consumed_account_id = Column(_ascii_bin(64), nullable=True)
    expires_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    confirmed_at_ms = Column(BIGINT(unsigned=True), nullable=True)
    consumed_at_ms = Column(BIGINT(unsigned=True), nullable=True)
    created_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    updated_at_ms = Column(BIGINT(unsigned=True), nullable=False)


class OneTimeAuthToken(Base):
    __tablename__ = "one_time_auth_tokens"
    __table_args__ = (
        Index("idx_ot_account_purpose", "account_id", "purpose", "used_at_ms", "revoked_at_ms"),
        {"mysql_charset": "utf8mb4", "mysql_collate": "utf8mb4_0900_ai_ci"},
    )

    id = Column(BIGINT(unsigned=True), primary_key=True, autoincrement=True)
    account_id = Column(
        _ascii_bin(64),
        ForeignKey("accounts.account_id", name="fk_ot_account"),
        nullable=False,
    )
    purpose = Column(
        Enum("email_verify", "password_reset", name="ot_token_purpose_enum"),
        nullable=False,
    )
    target_email_norm = Column(_ascii_bin(254), nullable=False)
    token_hash = Column(_ascii_char_bin(64), nullable=False, unique=True)
    expires_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    used_at_ms = Column(BIGINT(unsigned=True), nullable=True)
    revoked_at_ms = Column(BIGINT(unsigned=True), nullable=True)
    created_at_ms = Column(BIGINT(unsigned=True), nullable=False)


class Workout(Base):
    __tablename__ = "workouts"
    __table_args__ = (
        UniqueConstraint("account_id", "workout_id", name="uq_workouts_account_wid"),
        CheckConstraint("total_sec IN (600, 900, 1200)", name="ck_workouts_total_sec"),
        CheckConstraint(
            "seconds >= 300 AND seconds <= total_sec", name="ck_workouts_seconds_range"
        ),
        CheckConstraint("ended_at_ms >= start_at_ms", name="ck_workouts_time_order"),
        Index(
            "idx_workouts_day", "account_id", "deleted_at_ms", "activity_day", "start_at_ms"
        ),
        Index(
            "idx_workouts_night", "account_id", "type", "deleted_at_ms", "start_at_ms"
        ),
        {"mysql_charset": "utf8mb4", "mysql_collate": "utf8mb4_0900_ai_ci"},
    )

    id = Column(BIGINT(unsigned=True), primary_key=True, autoincrement=True)
    account_id = Column(
        _ascii_bin(64),
        ForeignKey("accounts.account_id", name="fk_workouts_account"),
        nullable=False,
    )
    workout_id = Column(_ascii_bin(64), nullable=False)
    type = Column(
        Enum(
            "walk",
            "stretch",
            "run",
            "rope",
            "strength",
            "kettlebell",
            name="workout_type_enum",
        ),
        nullable=False,
    )
    start_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    ended_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    activity_day = Column(_ascii_char_bin(10), nullable=False)
    total_sec = Column(INTEGER(unsigned=True), nullable=False)
    seconds = Column(INTEGER(unsigned=True), nullable=False)
    end_reason = Column(_ascii_bin(32), nullable=False)
    source_entry = Column(
        Enum("normal", "a03_result_exception", name="workout_source_entry_enum"),
        nullable=False,
        server_default="normal",
    )
    consent_version = Column(INTEGER(unsigned=True), nullable=False)
    confirmed_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    deleted_at_ms = Column(BIGINT(unsigned=True), nullable=True)


class SleepSession(Base):
    __tablename__ = "sleep_sessions"
    __table_args__ = (
        UniqueConstraint("account_id", "session_id", name="uq_sessions_account_sid"),
        CheckConstraint("total_sec IN (900, 1800, 3600)", name="ck_sleep_sessions_total_sec"),
        CheckConstraint(
            "seconds >= 300 AND seconds <= total_sec",
            name="ck_sleep_sessions_seconds_range",
        ),
        CheckConstraint("ended_at_ms >= start_at_ms", name="ck_sleep_sessions_time_order"),
        Index("idx_sessions_night", "account_id", "deleted_at_ms", "start_at_ms"),
        {"mysql_charset": "utf8mb4", "mysql_collate": "utf8mb4_0900_ai_ci"},
    )

    id = Column(BIGINT(unsigned=True), primary_key=True, autoincrement=True)
    account_id = Column(
        _ascii_bin(64),
        ForeignKey("accounts.account_id", name="fk_sleep_sessions_account"),
        nullable=False,
    )
    session_id = Column(_ascii_bin(64), nullable=False)
    track_id = Column(_ascii_bin(64), nullable=False)
    start_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    ended_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    activity_day = Column(_ascii_char_bin(10), nullable=False)
    total_sec = Column(INTEGER(unsigned=True), nullable=False)
    seconds = Column(INTEGER(unsigned=True), nullable=False)
    interrupted = Column(TINYINT(1), nullable=False, server_default="0")
    end_reason = Column(_ascii_bin(32), nullable=False)
    consent_version = Column(INTEGER(unsigned=True), nullable=False)
    confirmed_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    deleted_at_ms = Column(BIGINT(unsigned=True), nullable=True)


class Journal(Base):
    __tablename__ = "journals"
    __table_args__ = (
        UniqueConstraint("account_id", "journal_id", name="uq_journals_account_jid"),
        UniqueConstraint("account_id", "active_wake_day", name="uq_journals_active_day"),
        CheckConstraint(
            "(bed_at_ms IS NULL AND wake_at_ms IS NULL) "
            "OR (bed_at_ms IS NOT NULL AND wake_at_ms IS NOT NULL AND wake_at_ms > bed_at_ms)",
            name="ck_journals_bed_wake_pair",
        ),
        Index("idx_journals_history", "account_id", "deleted_at_ms", "wake_day"),
        {"mysql_charset": "utf8mb4", "mysql_collate": "utf8mb4_0900_ai_ci"},
    )

    id = Column(BIGINT(unsigned=True), primary_key=True, autoincrement=True)
    account_id = Column(
        _ascii_bin(64),
        ForeignKey("accounts.account_id", name="fk_journals_account"),
        nullable=False,
    )
    journal_id = Column(_ascii_bin(64), nullable=False)
    wake_day = Column(_ascii_char_bin(10), nullable=False)
    active_wake_day = Column(
        _ascii_char_bin(10),
        Computed("IF(deleted_at_ms IS NULL, wake_day, NULL)", persisted=True),
        nullable=True,
    )
    mood = Column(
        Enum("good", "fine", "poor", name="journal_mood_enum"),
        nullable=False,
    )
    bed_at_ms = Column(BIGINT(unsigned=True), nullable=True)
    wake_at_ms = Column(BIGINT(unsigned=True), nullable=True)
    version = Column(INTEGER(unsigned=True), nullable=False, server_default="1")
    consent_version = Column(INTEGER(unsigned=True), nullable=False)
    created_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    updated_at_ms = Column(BIGINT(unsigned=True), nullable=False)
    deleted_at_ms = Column(BIGINT(unsigned=True), nullable=True)
