from __future__ import annotations

from decimal import Decimal

from sqlalchemy import CheckConstraint, ForeignKey, Index, Integer, Text
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship

from app.db.types import BdtPaisaType


class Base(DeclarativeBase):
    pass


class Transaction(Base):
    __tablename__ = "transactions"
    __table_args__ = (
        CheckConstraint("amount_paisa > 0", name="ck_transactions_amount_positive"),
        CheckConstraint(
            "risk_score BETWEEN 0 AND 100", name="ck_transactions_score_range"
        ),
        CheckConstraint(
            "decision IN ('APPROVE', 'REVIEW', 'BLOCK')",
            name="ck_transactions_decision_enum",
        ),
        Index("ix_transactions_account_ts", "account_id", "tx_timestamp_utc"),
        Index(
            "ix_transactions_decision_created",
            "decision",
            "created_at_utc",
            "id",
        ),
    )

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    idempotency_key: Mapped[str] = mapped_column(Text, nullable=False, unique=True)
    request_hash: Mapped[str] = mapped_column(Text, nullable=False)
    account_id: Mapped[str] = mapped_column(Text, nullable=False)
    device_id: Mapped[str] = mapped_column(Text, nullable=False)
    counterparty_id: Mapped[str] = mapped_column(Text, nullable=False)
    amount_paisa: Mapped[Decimal] = mapped_column(BdtPaisaType(), nullable=False)
    tx_timestamp_utc: Mapped[str] = mapped_column(Text, nullable=False)
    tx_timestamp_dhaka: Mapped[str] = mapped_column(Text, nullable=False)
    risk_score: Mapped[int] = mapped_column(Integer, nullable=False)
    decision: Mapped[str] = mapped_column(Text, nullable=False)
    ruleset_version: Mapped[str] = mapped_column(Text, nullable=False)
    triggered_rules_json: Mapped[str] = mapped_column(Text, nullable=False)
    created_at_utc: Mapped[str] = mapped_column(Text, nullable=False)

    analyst_case: Mapped[AnalystCase | None] = relationship(
        back_populates="transaction",
        uselist=False,
    )


class AnalystCase(Base):
    __tablename__ = "analyst_cases"
    __table_args__ = (
        CheckConstraint(
            "status IN ('OPEN', 'IN_REVIEW', 'RESOLVED_SAFE', 'RESOLVED_FRAUD')",
            name="ck_analyst_cases_status_enum",
        ),
    )

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    transaction_id: Mapped[str] = mapped_column(
        Text,
        ForeignKey("transactions.id", ondelete="RESTRICT"),
        nullable=False,
        unique=True,
    )
    status: Mapped[str] = mapped_column(Text, nullable=False)
    opened_by_sub: Mapped[str] = mapped_column(Text, nullable=False)
    opened_by_role: Mapped[str] = mapped_column(Text, nullable=False)
    escalation_reason: Mapped[str | None] = mapped_column(Text, nullable=True)
    resolution_rationale: Mapped[str | None] = mapped_column(Text, nullable=True)
    resolved_by_sub: Mapped[str | None] = mapped_column(Text, nullable=True)
    resolved_by_role: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at_utc: Mapped[str] = mapped_column(Text, nullable=False)
    updated_at_utc: Mapped[str] = mapped_column(Text, nullable=False)
    resolved_at_utc: Mapped[str | None] = mapped_column(Text, nullable=True)

    transaction: Mapped[Transaction] = relationship(back_populates="analyst_case")
    notes: Mapped[list[CaseNote]] = relationship(
        back_populates="analyst_case",
        cascade="all, delete-orphan",
        order_by="CaseNote.created_at_utc",
    )


class CaseNote(Base):
    __tablename__ = "case_notes"
    __table_args__ = (
        CheckConstraint(
            "length(trim(body)) > 0", name="ck_case_notes_body_nonempty"
        ),
        Index("ix_case_notes_case_created", "case_id", "created_at_utc"),
    )

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    case_id: Mapped[str] = mapped_column(
        Text,
        ForeignKey("analyst_cases.id", ondelete="CASCADE"),
        nullable=False,
    )
    author_sub: Mapped[str] = mapped_column(Text, nullable=False)
    author_role: Mapped[str] = mapped_column(Text, nullable=False)
    body: Mapped[str] = mapped_column(Text, nullable=False)
    created_at_utc: Mapped[str] = mapped_column(Text, nullable=False)

    analyst_case: Mapped[AnalystCase] = relationship(back_populates="notes")
