from __future__ import annotations

import hashlib
import json
import uuid
from datetime import datetime, timedelta, timezone
from decimal import Decimal
from zoneinfo import ZoneInfo

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.errors import PayShieldError
from app.db.models import AnalystCase, Transaction
from app.engine.rules_v1 import (
    AccountHistoryContext,
    Decision,
    TransactionInput,
    evaluate_heuristic_v1,
)
from app.schemas import (
    AnalystCaseSummaryOut,
    DashboardSummaryResponse,
    EvaluateTransactionRequest,
    EvaluateTransactionResponse,
    TransactionListResponse,
    TransactionOut,
    TriggeredRuleOut,
)

DHAKA_TZ = ZoneInfo("Asia/Dhaka")


def format_utc_iso(dt: datetime) -> str:
    return dt.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%fZ")


def format_dhaka_iso(dt: datetime) -> str:
    return dt.astimezone(DHAKA_TZ).strftime("%Y-%m-%dT%H:%M:%S+06:00")


def compute_request_hash(
    *,
    account_id: str,
    device_id: str,
    counterparty_id: str,
    amount_bdt: Decimal,
    tx_timestamp_utc: str,
) -> str:
    canonical = {
        "account_id": account_id,
        "amount_bdt": f"{amount_bdt.quantize(Decimal('0.01'))}",
        "counterparty_id": counterparty_id,
        "device_id": device_id,
        "tx_timestamp_utc": tx_timestamp_utc,
    }
    encoded = json.dumps(canonical, sort_keys=True, separators=(",", ":")).encode(
        "utf-8"
    )
    return hashlib.sha256(encoded).hexdigest()


def transaction_to_out(tx: Transaction) -> TransactionOut:
    rules_raw = json.loads(tx.triggered_rules_json)
    case_summary = None
    if tx.analyst_case is not None:
        case_summary = AnalystCaseSummaryOut(
            id=tx.analyst_case.id,
            status=tx.analyst_case.status,
            opened_by_sub=tx.analyst_case.opened_by_sub,
            created_at_utc=tx.analyst_case.created_at_utc,
        )
    return TransactionOut(
        id=tx.id,
        idempotency_key=tx.idempotency_key,
        account_id=tx.account_id,
        device_id=tx.device_id,
        counterparty_id=tx.counterparty_id,
        amount_bdt=f"{tx.amount_paisa:.2f}",
        tx_timestamp_utc=tx.tx_timestamp_utc,
        tx_timestamp_dhaka=tx.tx_timestamp_dhaka,
        risk_score=tx.risk_score,
        decision=Decision(tx.decision),
        ruleset_version=tx.ruleset_version,
        triggered_rules=[TriggeredRuleOut(**r) for r in rules_raw],
        analyst_case=case_summary,
        created_at_utc=tx.created_at_utc,
    )


async def evaluate_and_persist(
    session: AsyncSession,
    req: EvaluateTransactionRequest,
) -> EvaluateTransactionResponse:
    tx_utc_dt = req.tx_timestamp.astimezone(timezone.utc)
    tx_utc_str = format_utc_iso(tx_utc_dt)
    tx_dhaka_dt = req.tx_timestamp.astimezone(DHAKA_TZ)
    tx_dhaka_str = format_dhaka_iso(tx_dhaka_dt)

    req_hash = compute_request_hash(
        account_id=req.account_id,
        device_id=req.device_id,
        counterparty_id=req.counterparty_id,
        amount_bdt=req.amount_bdt,
        tx_timestamp_utc=tx_utc_str,
    )

    existing = await session.scalar(
        select(Transaction)
        .options(selectinload(Transaction.analyst_case))
        .where(Transaction.idempotency_key == req.idempotency_key)
    )
    if existing is not None:
        if existing.request_hash != req_hash:
            raise PayShieldError(
                status_code=409,
                code="IDEMPOTENCY_KEY_CONFLICT",
                message="idempotency_key already exists with a different payload.",
                details={"idempotency_key": req.idempotency_key},
            )
        out = transaction_to_out(existing)
        return EvaluateTransactionResponse(
            **out.model_dump(), idempotent_replay=True
        )

    # Query authoritative prior history for account_id
    window_start_str = format_utc_iso(tx_utc_dt - timedelta(minutes=10))
    prior_rows = (
        await session.execute(
            select(
                Transaction.device_id,
                Transaction.counterparty_id,
                Transaction.tx_timestamp_utc,
            ).where(Transaction.account_id == req.account_id)
        )
    ).all()

    known_devices = frozenset(row[0] for row in prior_rows)
    known_counterparties = frozenset(row[1] for row in prior_rows)
    recent_10m = sum(
        1 for row in prior_rows if window_start_str <= row[2] <= tx_utc_str
    )

    history = AccountHistoryContext(
        prior_tx_count=len(prior_rows),
        recent_10m_tx_count=recent_10m,
        known_device_ids=known_devices,
        known_counterparty_ids=known_counterparties,
    )
    scoring = evaluate_heuristic_v1(
        TransactionInput(
            account_id=req.account_id,
            device_id=req.device_id,
            counterparty_id=req.counterparty_id,
            amount_bdt=req.amount_bdt,
            tx_timestamp_dhaka=tx_dhaka_dt,
        ),
        history,
    )

    rules_payload = [
        {"code": r.code, "weight": r.weight, "reason": r.reason}
        for r in scoring.triggered_rules
    ]
    now_utc_str = format_utc_iso(datetime.now(timezone.utc))

    tx_row = Transaction(
        id=str(uuid.uuid4()),
        idempotency_key=req.idempotency_key,
        request_hash=req_hash,
        account_id=req.account_id,
        device_id=req.device_id,
        counterparty_id=req.counterparty_id,
        amount_paisa=req.amount_bdt,
        tx_timestamp_utc=tx_utc_str,
        tx_timestamp_dhaka=tx_dhaka_str,
        risk_score=scoring.risk_score,
        decision=scoring.decision.value,
        ruleset_version=scoring.ruleset_version,
        triggered_rules_json=json.dumps(rules_payload),
        created_at_utc=now_utc_str,
    )
    session.add(tx_row)
    await session.commit()

    # Reload cleanly with analyst_case=None
    persisted = await session.scalar(
        select(Transaction)
        .options(selectinload(Transaction.analyst_case))
        .where(Transaction.id == tx_row.id)
    )
    assert persisted is not None
    out = transaction_to_out(persisted)
    return EvaluateTransactionResponse(**out.model_dump(), idempotent_replay=False)


async def list_transactions(
    session: AsyncSession,
    *,
    limit: int,
    offset: int,
    decision: Decision | None,
    untriaged_only: bool,
    account_id: str | None,
) -> TransactionListResponse:
    filters = []
    if decision is not None:
        filters.append(Transaction.decision == decision.value)
    if account_id:
        filters.append(Transaction.account_id == account_id)
    if untriaged_only:
        filters.append(Transaction.decision == Decision.REVIEW.value)
        filters.append(~Transaction.analyst_case.has())

    total = (
        await session.scalar(
            select(func.count()).select_from(Transaction).where(*filters)
        )
        or 0
    )

    rows = (
        await session.scalars(
            select(Transaction)
            .options(selectinload(Transaction.analyst_case))
            .where(*filters)
            .order_by(Transaction.created_at_utc.desc(), Transaction.id.desc())
            .limit(limit)
            .offset(offset)
        )
    ).all()

    return TransactionListResponse(
        items=[transaction_to_out(row) for row in rows],
        total=total,
        limit=limit,
        offset=offset,
    )


async def get_transaction_by_id(
    session: AsyncSession, transaction_id: str
) -> TransactionOut:
    row = await session.scalar(
        select(Transaction)
        .options(selectinload(Transaction.analyst_case))
        .where(Transaction.id == transaction_id)
    )
    if row is None:
        raise PayShieldError(
            status_code=404,
            code="TRANSACTION_NOT_FOUND",
            message=f"Transaction {transaction_id} was not found.",
            details={"transaction_id": transaction_id},
        )
    return transaction_to_out(row)


async def get_dashboard_summary(session: AsyncSession) -> DashboardSummaryResponse:
    total = await session.scalar(select(func.count()).select_from(Transaction)) or 0
    approve = (
        await session.scalar(
            select(func.count())
            .select_from(Transaction)
            .where(Transaction.decision == Decision.APPROVE.value)
        )
        or 0
    )
    review = (
        await session.scalar(
            select(func.count())
            .select_from(Transaction)
            .where(Transaction.decision == Decision.REVIEW.value)
        )
        or 0
    )
    block = (
        await session.scalar(
            select(func.count())
            .select_from(Transaction)
            .where(Transaction.decision == Decision.BLOCK.value)
        )
        or 0
    )
    untriaged_review = (
        await session.scalar(
            select(func.count())
            .select_from(Transaction)
            .where(
                Transaction.decision == Decision.REVIEW.value,
                ~Transaction.analyst_case.has(),
            )
        )
        or 0
    )
    open_cases = (
        await session.scalar(
            select(func.count())
            .select_from(AnalystCase)
            .where(AnalystCase.status.in_(("OPEN", "IN_REVIEW")))
        )
        or 0
    )
    return DashboardSummaryResponse(
        total_transactions=total,
        approve_count=approve,
        review_count=review,
        block_count=block,
        untriaged_review_count=untriaged_review,
        open_cases_count=open_cases,
    )
