from __future__ import annotations

import asyncio
import os
from dataclasses import dataclass

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import AuthUser, Role
from app.db.session import create_payshield_engine, create_session_factory
from app.schemas import EvaluateTransactionRequest
from app.services.cases import add_case_note, open_case_for_transaction, start_case_review
from app.services.evaluation import evaluate_and_persist


@dataclass(frozen=True, slots=True)
class SeedSpec:
    idempotency_key: str
    account_id: str
    device_id: str
    counterparty_id: str
    amount_bdt: str
    tx_timestamp: str
    expected_score: int
    expected_decision: str


SEED_TRANSACTIONS: tuple[SeedSpec, ...] = (
    SeedSpec(
        idempotency_key="seed-tx-001",
        account_id="ACC-BD-1001",
        device_id="DEV-A1",
        counterparty_id="CP-M1",
        amount_bdt="4500.00",
        tx_timestamp="2026-11-19T10:00:00+06:00",
        expected_score=0,
        expected_decision="APPROVE",
    ),
    SeedSpec(
        idempotency_key="seed-tx-002",
        account_id="ACC-BD-1001",
        device_id="DEV-A1",
        counterparty_id="CP-M1",
        amount_bdt="8000.00",
        tx_timestamp="2026-11-20T03:15:00+06:00",
        expected_score=20,
        expected_decision="APPROVE",
    ),
    SeedSpec(
        idempotency_key="seed-tx-003",
        account_id="ACC-BD-1002",
        device_id="DEV-B1",
        counterparty_id="CP-M2",
        amount_bdt="6000.00",
        tx_timestamp="2026-11-19T11:00:00+06:00",
        expected_score=0,
        expected_decision="APPROVE",
    ),
    SeedSpec(
        idempotency_key="seed-tx-004",
        account_id="ACC-BD-1002",
        device_id="DEV-B1",
        counterparty_id="CP-M2",
        amount_bdt="49000.00",
        tx_timestamp="2026-11-20T03:30:00+06:00",
        expected_score=53,
        expected_decision="REVIEW",
    ),
    SeedSpec(
        idempotency_key="seed-tx-005",
        account_id="ACC-BD-1002",
        device_id="DEV-B2",
        counterparty_id="CP-M9",
        amount_bdt="55000.00",
        tx_timestamp="2026-11-20T15:00:00+06:00",
        expected_score=55,
        expected_decision="REVIEW",
    ),
    SeedSpec(
        idempotency_key="seed-tx-006",
        account_id="ACC-BD-1003",
        device_id="DEV-C1",
        counterparty_id="CP-M3",
        amount_bdt="3000.00",
        tx_timestamp="2026-11-20T02:02:00+06:00",
        expected_score=20,
        expected_decision="APPROVE",
    ),
    SeedSpec(
        idempotency_key="seed-tx-007",
        account_id="ACC-BD-1003",
        device_id="DEV-C1",
        counterparty_id="CP-M3",
        amount_bdt="3500.00",
        tx_timestamp="2026-11-20T02:05:00+06:00",
        expected_score=20,
        expected_decision="APPROVE",
    ),
    SeedSpec(
        idempotency_key="seed-tx-008",
        account_id="ACC-BD-1003",
        device_id="DEV-C1",
        counterparty_id="CP-M3",
        amount_bdt="4000.00",
        tx_timestamp="2026-11-20T02:08:00+06:00",
        expected_score=20,
        expected_decision="APPROVE",
    ),
    SeedSpec(
        idempotency_key="seed-tx-009",
        account_id="ACC-BD-1003",
        device_id="DEV-C9",
        counterparty_id="CP-M8",
        amount_bdt="100000.00",
        tx_timestamp="2026-11-20T02:10:00+06:00",
        expected_score=100,
        expected_decision="BLOCK",
    ),
)


async def seed_demo_data(session: AsyncSession) -> list[tuple[str, int, str]]:
    """Idempotently seed 9 verified transactions + 1 IN_REVIEW case + 1 note."""
    results: list[tuple[str, int, str]] = []
    tx_ids_by_key: dict[str, str] = {}

    for spec in SEED_TRANSACTIONS:
        req = EvaluateTransactionRequest(
            idempotency_key=spec.idempotency_key,
            account_id=spec.account_id,
            device_id=spec.device_id,
            counterparty_id=spec.counterparty_id,
            amount_bdt=spec.amount_bdt,
            tx_timestamp=spec.tx_timestamp,
        )
        res = await evaluate_and_persist(session, req)
        assert res.risk_score == spec.expected_score, (
            f"{spec.idempotency_key}: expected score {spec.expected_score}, got {res.risk_score}"
        )
        assert res.decision.value == spec.expected_decision, (
            f"{spec.idempotency_key}: expected decision {spec.expected_decision}, got {res.decision.value}"
        )
        results.append((spec.idempotency_key, res.risk_score, res.decision.value))
        tx_ids_by_key[spec.idempotency_key] = res.id

    # Seed 1 IN_REVIEW AnalystCase + 1 CaseNote on seed-tx-005 if not already present
    from app.db.models import AnalystCase

    tx5_id = tx_ids_by_key["seed-tx-005"]
    existing_case = await session.scalar(
        select(AnalystCase).where(AnalystCase.transaction_id == tx5_id)
    )
    if existing_case is None:
        analyst = AuthUser(sub="demo-analyst", role=Role.FRAUD_ANALYST)
        opened = await open_case_for_transaction(
            session,
            transaction_id=tx5_id,
            user=analyst,
            escalation_reason=None,
        )
        await start_case_review(session, case_id=opened.id)
        await add_case_note(
            session,
            case_id=opened.id,
            user=analyst,
            body="Seeded investigation: elevated amount with new device and new counterparty.",
        )

    return results


async def _main() -> None:
    db_url = os.getenv("PAYSHIELD_DATABASE_URL", "sqlite+aiosqlite:///./payshield.db")
    engine = create_payshield_engine(db_url)
    session_factory = create_session_factory(engine)
    try:
        async with session_factory() as session:
            summary = await seed_demo_data(session)
            for key, score, decision in summary:
                print(f"{key}: score={score} decision={decision}")
    finally:
        await engine.dispose()


if __name__ == "__main__":
    asyncio.run(_main())
