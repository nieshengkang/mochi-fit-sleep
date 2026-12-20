"""APP-09 auth, session, consent, wardrobe read, idempotency, and deletion tables.

Revision ID: 0001_auth_consent_core
Revises:
Create Date: 2026-12-20
"""

from __future__ import annotations

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import mysql

revision = "0001_auth_consent_core"
down_revision = None
branch_labels = None
depends_on = None


def _ascii_bin(length: int) -> mysql.VARCHAR:
    return mysql.VARCHAR(length, charset="ascii", collation="ascii_bin")


def _ascii_char_bin(length: int) -> mysql.CHAR:
    return mysql.CHAR(length, charset="ascii", collation="ascii_bin")


def upgrade() -> None:
    op.create_table(
        "accounts",
        sa.Column("id", mysql.BIGINT(unsigned=True), autoincrement=True, nullable=False),
        sa.Column("account_id", _ascii_bin(64), nullable=False),
        sa.Column(
            "status",
            sa.Enum("active", "deleting", "deleted", name="account_status_enum"),
            server_default="active",
            nullable=False,
        ),
        sa.Column("created_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("updated_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("deleted_at_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("account_id", name="uq_accounts_account_id"),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_0900_ai_ci",
    )

    op.create_table(
        "account_sessions",
        sa.Column("id", mysql.BIGINT(unsigned=True), autoincrement=True, nullable=False),
        sa.Column("session_id", _ascii_bin(64), nullable=False),
        sa.Column("account_id", _ascii_bin(64), nullable=False),
        sa.Column("token_hash", _ascii_char_bin(64), nullable=False),
        sa.Column("expires_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("revoked_at_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.Column("created_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.ForeignKeyConstraint(["account_id"], ["accounts.account_id"], name="fk_sessions_account"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("session_id", name="uq_sessions_session_id"),
        sa.UniqueConstraint("token_hash", name="uq_sessions_token_hash"),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_0900_ai_ci",
    )
    op.create_index(
        "idx_sessions_account_active",
        "account_sessions",
        ["account_id", "revoked_at_ms", "expires_at_ms"],
    )

    op.create_table(
        "account_consents",
        sa.Column("account_id", _ascii_bin(64), nullable=False),
        sa.Column("save_enabled", mysql.TINYINT(1), server_default="0", nullable=False),
        sa.Column("consent_version", mysql.INTEGER(unsigned=True), server_default="1", nullable=False),
        sa.Column("policy_version", _ascii_bin(32), nullable=False),
        sa.Column("updated_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.ForeignKeyConstraint(["account_id"], ["accounts.account_id"], name="fk_consents_account"),
        sa.PrimaryKeyConstraint("account_id"),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_0900_ai_ci",
    )

    op.create_table(
        "account_wardrobes",
        sa.Column("account_id", _ascii_bin(64), nullable=False),
        sa.Column(
            "equipped_outfit",
            sa.Enum(
                "moon_collar",
                "amber_headband",
                "moon_pillow",
                "cloud_cap",
                "aurora_phones",
                "star_trophy",
                name="outfit_id_enum",
            ),
            server_default="moon_collar",
            nullable=False,
        ),
        sa.Column("updated_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.ForeignKeyConstraint(["account_id"], ["accounts.account_id"], name="fk_wardrobes_account"),
        sa.PrimaryKeyConstraint("account_id"),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_0900_ai_ci",
    )

    op.create_table(
        "account_rewards",
        sa.Column("id", mysql.BIGINT(unsigned=True), autoincrement=True, nullable=False),
        sa.Column("account_id", _ascii_bin(64), nullable=False),
        sa.Column("reward_code", _ascii_bin(32), nullable=False),
        sa.Column(
            "source_kind",
            sa.Enum("workout", "sleep_session", name="reward_source_kind_enum"),
            nullable=False,
        ),
        sa.Column("source_record_id", _ascii_bin(64), nullable=False),
        sa.Column("granted_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.ForeignKeyConstraint(["account_id"], ["accounts.account_id"], name="fk_rewards_account"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("account_id", "reward_code", name="uq_rewards_account_code"),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_0900_ai_ci",
    )

    op.create_table(
        "idempotency_records",
        sa.Column("id", mysql.BIGINT(unsigned=True), autoincrement=True, nullable=False),
        sa.Column("account_id", _ascii_bin(64), nullable=False),
        sa.Column("operation_type", _ascii_bin(48), nullable=False),
        sa.Column("request_id", _ascii_bin(64), nullable=False),
        sa.Column("payload_sha256", _ascii_char_bin(64), nullable=False),
        sa.Column("response_status", mysql.SMALLINT(unsigned=True), nullable=False),
        sa.Column("response_body_json", sa.JSON(), nullable=False),
        sa.Column("created_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.ForeignKeyConstraint(["account_id"], ["accounts.account_id"], name="fk_idem_account"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("account_id", "operation_type", "request_id", name="uq_idem_key"),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_0900_ai_ci",
    )

    op.create_table(
        "account_deletion_requests",
        sa.Column("id", mysql.BIGINT(unsigned=True), autoincrement=True, nullable=False),
        sa.Column("deletion_request_id", _ascii_bin(64), nullable=False),
        sa.Column("account_id", _ascii_bin(64), nullable=False),
        sa.Column("policy_version", _ascii_bin(32), nullable=False),
        sa.Column(
            "status",
            sa.Enum("pending", "processing", "completed", name="deletion_status_enum"),
            server_default="pending",
            nullable=False,
        ),
        sa.Column("requested_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("sla_deadline_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("completed_at_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.Column("status_token_hash", _ascii_char_bin(64), nullable=True),
        sa.Column("status_token_expires_at_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.ForeignKeyConstraint(["account_id"], ["accounts.account_id"], name="fk_del_account"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("deletion_request_id", name="uq_del_request_id"),
        sa.UniqueConstraint("status_token_hash", name="uq_del_status_token_hash"),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_0900_ai_ci",
    )
    op.create_index("idx_del_account", "account_deletion_requests", ["account_id", "requested_at_ms"])

    op.create_table(
        "account_credentials",
        sa.Column("account_id", _ascii_bin(64), nullable=False),
        sa.Column("username_norm", _ascii_bin(64), nullable=False),
        sa.Column(
            "username_display",
            mysql.VARCHAR(64, charset="utf8mb4", collation="utf8mb4_bin"),
            nullable=False,
        ),
        sa.Column("password_hash", _ascii_bin(255), nullable=False),
        sa.Column("email_norm", _ascii_bin(254), nullable=True),
        sa.Column("email_verified_at_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.Column(
            "active_verified_email",
            _ascii_bin(254),
            sa.Computed("IF(email_verified_at_ms IS NOT NULL, email_norm, NULL)", persisted=True),
            nullable=True,
        ),
        sa.Column("failed_login_count", mysql.INTEGER(unsigned=True), server_default="0", nullable=False),
        sa.Column("locked_until_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.Column("password_updated_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("created_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("updated_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.ForeignKeyConstraint(["account_id"], ["accounts.account_id"], name="fk_cred_account"),
        sa.PrimaryKeyConstraint("account_id"),
        sa.UniqueConstraint("username_norm", name="uq_cred_username_norm"),
        sa.UniqueConstraint("active_verified_email", name="uq_cred_verified_email"),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_0900_ai_ci",
    )

    op.create_table(
        "external_identities",
        sa.Column("id", mysql.BIGINT(unsigned=True), autoincrement=True, nullable=False),
        sa.Column("account_id", _ascii_bin(64), nullable=False),
        sa.Column(
            "provider",
            sa.Enum("wechat_miniapp", "apple", name="ext_provider_enum"),
            nullable=False,
        ),
        sa.Column("provider_subject", _ascii_bin(128), nullable=False),
        sa.Column("union_id", _ascii_bin(128), nullable=True),
        sa.Column("created_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.ForeignKeyConstraint(["account_id"], ["accounts.account_id"], name="fk_ext_account"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("provider", "provider_subject", name="uq_ext_provider_subject"),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_0900_ai_ci",
    )
    op.create_index("idx_ext_account", "external_identities", ["account_id"])

    op.create_table(
        "wechat_login_challenges",
        sa.Column("id", mysql.BIGINT(unsigned=True), autoincrement=True, nullable=False),
        sa.Column("challenge_id", _ascii_bin(64), nullable=False),
        sa.Column("challenge_secret_hash", _ascii_char_bin(64), nullable=False),
        sa.Column("device_binding_hash", _ascii_char_bin(64), nullable=False),
        sa.Column(
            "status",
            sa.Enum("pending", "confirmed", "cancelled", "consumed", "expired", name="wx_challenge_status_enum"),
            server_default="pending",
            nullable=False,
        ),
        sa.Column("confirmed_open_id", _ascii_bin(128), nullable=True),
        sa.Column("confirmed_union_id", _ascii_bin(128), nullable=True),
        sa.Column("consumed_account_id", _ascii_bin(64), nullable=True),
        sa.Column("expires_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("confirmed_at_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.Column("consumed_at_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.Column("created_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("updated_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("challenge_id", name="uq_wx_challenge_id"),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_0900_ai_ci",
    )
    op.create_index("idx_wx_challenge_status_exp", "wechat_login_challenges", ["status", "expires_at_ms"])

    op.create_table(
        "one_time_auth_tokens",
        sa.Column("id", mysql.BIGINT(unsigned=True), autoincrement=True, nullable=False),
        sa.Column("account_id", _ascii_bin(64), nullable=False),
        sa.Column(
            "purpose",
            sa.Enum("email_verify", "password_reset", name="ot_token_purpose_enum"),
            nullable=False,
        ),
        sa.Column("target_email_norm", _ascii_bin(254), nullable=False),
        sa.Column("token_hash", _ascii_char_bin(64), nullable=False),
        sa.Column("expires_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("used_at_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.Column("revoked_at_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.Column("created_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.ForeignKeyConstraint(["account_id"], ["accounts.account_id"], name="fk_ot_account"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("token_hash", name="uq_ot_token_hash"),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_0900_ai_ci",
    )
    op.create_index(
        "idx_ot_account_purpose",
        "one_time_auth_tokens",
        ["account_id", "purpose", "used_at_ms", "revoked_at_ms"],
    )


def downgrade() -> None:
    # In MySQL 8.4 InnoDB, DROP TABLE atomically removes table indexes (including FK-supporting ones).
    op.drop_table("one_time_auth_tokens")
    op.drop_table("wechat_login_challenges")
    op.drop_table("external_identities")
    op.drop_table("account_credentials")
    op.drop_table("account_deletion_requests")
    op.drop_table("idempotency_records")
    op.drop_table("account_rewards")
    op.drop_table("account_wardrobes")
    op.drop_table("account_consents")
    op.drop_table("account_sessions")
    op.drop_table("accounts")
