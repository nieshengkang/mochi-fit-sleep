"""APP-13 morning journals table with generated active_wake_day uniqueness and CHECK constraint.

Revision ID: 0003_journals
Revises: 0002_workouts_sleep_sessions
Create Date: 2026-12-21
"""

from __future__ import annotations

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import mysql

revision = "0003_journals"
down_revision = "0002_workouts_sleep_sessions"
branch_labels = None
depends_on = None


def _ascii_bin(length: int) -> mysql.VARCHAR:
    return mysql.VARCHAR(length, charset="ascii", collation="ascii_bin")


def _ascii_char_bin(length: int) -> mysql.CHAR:
    return mysql.CHAR(length, charset="ascii", collation="ascii_bin")


def upgrade() -> None:
    op.create_table(
        "journals",
        sa.Column("id", mysql.BIGINT(unsigned=True), autoincrement=True, nullable=False),
        sa.Column("account_id", _ascii_bin(64), nullable=False),
        sa.Column("journal_id", _ascii_bin(64), nullable=False),
        sa.Column("wake_day", _ascii_char_bin(10), nullable=False),
        sa.Column(
            "active_wake_day",
            _ascii_char_bin(10),
            sa.Computed("IF(deleted_at_ms IS NULL, wake_day, NULL)", persisted=True),
            nullable=True,
        ),
        sa.Column(
            "mood",
            sa.Enum("good", "fine", "poor", name="journal_mood_enum"),
            nullable=False,
        ),
        sa.Column("bed_at_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.Column("wake_at_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.Column("version", mysql.INTEGER(unsigned=True), server_default="1", nullable=False),
        sa.Column("consent_version", mysql.INTEGER(unsigned=True), nullable=False),
        sa.Column("created_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("updated_at_ms", mysql.BIGINT(unsigned=True), nullable=False),
        sa.Column("deleted_at_ms", mysql.BIGINT(unsigned=True), nullable=True),
        sa.CheckConstraint(
            "(bed_at_ms IS NULL AND wake_at_ms IS NULL) "
            "OR (bed_at_ms IS NOT NULL AND wake_at_ms IS NOT NULL AND wake_at_ms > bed_at_ms)",
            name="ck_journals_bed_wake_pair",
        ),
        sa.ForeignKeyConstraint(["account_id"], ["accounts.account_id"], name="fk_journals_account"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("account_id", "journal_id", name="uq_journals_account_jid"),
        sa.UniqueConstraint("account_id", "active_wake_day", name="uq_journals_active_day"),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_0900_ai_ci",
    )
    op.create_index(
        "idx_journals_history",
        "journals",
        ["account_id", "deleted_at_ms", "wake_day"],
    )


def downgrade() -> None:
    # In MySQL 8.4 InnoDB, DROP TABLE atomically removes indexes (avoids errno 1553 on FK indexes).
    op.drop_table("journals")
