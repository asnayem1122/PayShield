"""Initial PayShield v1 schema.

Revision ID: 0001_initial_schema
Revises:
Create Date: 2026-11-28 15:55:00.000000
"""
from __future__ import annotations

from alembic import op
import sqlalchemy as sa

revision = "0001_initial_schema"
down_revision = None
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "transactions",
        sa.Column("id", sa.Text(), nullable=False),
        sa.Column("idempotency_key", sa.Text(), nullable=False),
        sa.Column("request_hash", sa.Text(), nullable=False),
        sa.Column("account_id", sa.Text(), nullable=False),
        sa.Column("device_id", sa.Text(), nullable=False),
        sa.Column("counterparty_id", sa.Text(), nullable=False),
        sa.Column("amount_paisa", sa.Integer(), nullable=False),
        sa.Column("tx_timestamp_utc", sa.Text(), nullable=False),
        sa.Column("tx_timestamp_dhaka", sa.Text(), nullable=False),
        sa.Column("risk_score", sa.Integer(), nullable=False),
        sa.Column("decision", sa.Text(), nullable=False),
        sa.Column("ruleset_version", sa.Text(), nullable=False),
        sa.Column("triggered_rules_json", sa.Text(), nullable=False),
        sa.Column("created_at_utc", sa.Text(), nullable=False),
        sa.CheckConstraint("amount_paisa > 0", name="ck_transactions_amount_positive"),
        sa.CheckConstraint(
            "risk_score BETWEEN 0 AND 100", name="ck_transactions_score_range"
        ),
        sa.CheckConstraint(
            "decision IN ('APPROVE', 'REVIEW', 'BLOCK')",
            name="ck_transactions_decision_enum",
        ),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("idempotency_key"),
    )
    op.create_index(
        "ix_transactions_account_ts",
        "transactions",
        ["account_id", "tx_timestamp_utc"],
        unique=False,
    )
    op.create_index(
        "ix_transactions_decision_created",
        "transactions",
        ["decision", "created_at_utc", "id"],
        unique=False,
    )

    op.create_table(
        "analyst_cases",
        sa.Column("id", sa.Text(), nullable=False),
        sa.Column("transaction_id", sa.Text(), nullable=False),
        sa.Column("status", sa.Text(), nullable=False),
        sa.Column("opened_by_sub", sa.Text(), nullable=False),
        sa.Column("opened_by_role", sa.Text(), nullable=False),
        sa.Column("escalation_reason", sa.Text(), nullable=True),
        sa.Column("resolution_rationale", sa.Text(), nullable=True),
        sa.Column("resolved_by_sub", sa.Text(), nullable=True),
        sa.Column("resolved_by_role", sa.Text(), nullable=True),
        sa.Column("created_at_utc", sa.Text(), nullable=False),
        sa.Column("updated_at_utc", sa.Text(), nullable=False),
        sa.Column("resolved_at_utc", sa.Text(), nullable=True),
        sa.CheckConstraint(
            "status IN ('OPEN', 'IN_REVIEW', 'RESOLVED_SAFE', 'RESOLVED_FRAUD')",
            name="ck_analyst_cases_status_enum",
        ),
        sa.ForeignKeyConstraint(
            ["transaction_id"], ["transactions.id"], ondelete="RESTRICT"
        ),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("transaction_id"),
    )

    op.create_table(
        "case_notes",
        sa.Column("id", sa.Text(), nullable=False),
        sa.Column("case_id", sa.Text(), nullable=False),
        sa.Column("author_sub", sa.Text(), nullable=False),
        sa.Column("author_role", sa.Text(), nullable=False),
        sa.Column("body", sa.Text(), nullable=False),
        sa.Column("created_at_utc", sa.Text(), nullable=False),
        sa.CheckConstraint(
            "length(trim(body)) > 0", name="ck_case_notes_body_nonempty"
        ),
        sa.ForeignKeyConstraint(
            ["case_id"], ["analyst_cases.id"], ondelete="CASCADE"
        ),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(
        "ix_case_notes_case_created",
        "case_notes",
        ["case_id", "created_at_utc"],
        unique=False,
    )


def downgrade() -> None:
    op.drop_index("ix_case_notes_case_created", table_name="case_notes")
    op.drop_table("case_notes")
    op.drop_table("analyst_cases")
    op.drop_index("ix_transactions_decision_created", table_name="transactions")
    op.drop_index("ix_transactions_account_ts", table_name="transactions")
    op.drop_table("transactions")
