"""APP-11 workouts and sleep_sessions tables with CHECK constraints and tombstones.

Revision ID: 0002_workouts_sleep_sessions
Revises: 0001_auth_consent_core
Create Date: 2026-12-20
"""

from __future__ import annotations

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import mysql

revision = "0002_workouts_sleep_sessions"
down_revision = "0001_auth_consent_core"
branch_labels = None
depends_on = None


def _ascii_bin(length: int) -> mysql.VARCHAR:
    return mysql.VARCHAR(length, charset="ascii", collation="ascii_bin")


def _ascii_char_bin(length: int) -> mysql.CHAR:
    return mysql.CHAR(length, charset="ascii", collation="ascii_bin")


def upgrade() -> None:
    op.create_table(
        "workouts",
        sa.Column("id", mysql.BIGINT(unsigned=True), autoincrement=True, nullable=False),
        sa.Column("account_id", _ascii_bin(64), nullable=False),
        sa.Column("workout_id", _ascii_bin(64), nullable=False),
        sa.Column(
            "type",
            sa.Enum(
                "walk",
                "stretch",
                "run",
                "rope",
                "strength",
                "kettlebell",
                name="workout_type_enum",
            ),
            nullable=False,
        ),
        sa.Column("start_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("ended_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("activity_day", _ascii_char_bin(10), nullable=False),
        sa.Column("total_sec", mysql.INTEGER(unsigned=True), nullable=False),
        sa.Column("seconds", mysql.INTEGER(unsigned=True), nullable=False),
        sa.Column("end_reason", _ascii_bin(32), nullable=False),
        sa.Column(
            "source_entry",
            sa.Enum("normal", "a03_result_exception", name="workout_source_entry_enum"),
            server_default="normal",
            nullable=False,
        ),
        sa.Column("consent_version", mysql.INTEGER(unsigned=True), nullable=False),
        sa.Column("confirmed_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("deleted_at_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.CheckConstraint("total_sec IN (600, 900, 1200)", name="ck_workouts_total_sec"),
        sa.CheckConstraint(
            "seconds >= 300 AND seconds <= total_sec", name="ck_workouts_seconds_range"
        ),
        sa.CheckConstraint("ended_at_ms >= start_at_ms", name="ck_workouts_time_order"),
        sa.ForeignKeyConstraint(["account_id"], ["accounts.account_id"], name="fk_workouts_account"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("account_id", "workout_id", name="uq_workouts_account_wid"),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_0900_ai_ci",
    )
    op.create_index(
        "idx_workouts_day",
        "workouts",
        ["account_id", "deleted_at_ms", "activity_day", "start_at_ms"],
    )
    op.create_index(
        "idx_workouts_night",
        "workouts",
        ["account_id", "type", "deleted_at_ms", "start_at_ms"],
    )

    op.create_table(
        "sleep_sessions",
        sa.Column("id", mysql.BIGINT(unsigned=True), autoincrement=True, nullable=False),
        sa.Column("account_id", _ascii_bin(64), nullable=False),
        sa.Column("session_id", _ascii_bin(64), nullable=False),
        sa.Column("track_id", _ascii_bin(64), nullable=False),
        sa.Column("start_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("ended_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("activity_day", _ascii_char_bin(10), nullable=False),
        sa.Column("total_sec", mysql.INTEGER(unsigned=True), nullable=False),
        sa.Column("seconds", mysql.INTEGER(unsigned=True), nullable=False),
        sa.Column("interrupted", mysql.TINYINT(1), server_default="0", nullable=False),
        sa.Column("end_reason", _ascii_bin(32), nullable=False),
        sa.Column("consent_version", mysql.INTEGER(unsigned=True), nullable=False),
        sa.Column("confirmed_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("deleted_at_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.CheckConstraint(
            "total_sec IN (900, 1800, 3600)", name="ck_sleep_sessions_total_sec"
        ),
        sa.CheckConstraint(
            "seconds >= 300 AND seconds <= total_sec",
            name="ck_sleep_sessions_seconds_range",
        ),
        sa.CheckConstraint("ended_at_ms >= start_at_ms", name="ck_sleep_sessions_time_order"),
        sa.ForeignKeyConstraint(
            ["account_id"], ["accounts.account_id"], name="fk_sleep_sessions_account"
        ),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("account_id", "session_id", name="uq_sessions_account_sid"),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_0900_ai_ci",
    )
    op.create_index(
        "idx_sessions_night",
        "sleep_sessions",
        ["account_id", "deleted_at_ms", "start_at_ms"],
    )


def downgrade() -> None:
    # In MySQL 8.4 InnoDB, DROP TABLE atomically removes indexes (avoids errno 1553 on FK indexes).
    op.drop_table("sleep_sessions")
    op.drop_table("workouts")
