from __future__ import annotations

import uuid
from datetime import datetime, timezone

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.errors import PayShieldError
from app.core.security import AuthUser, Role
from app.db.models import AnalystCase, CaseNote, Transaction
from app.engine.rules_v1 import Decision
from app.schemas import AnalystCaseOut, CaseNoteOut
from app.services.evaluation import format_utc_iso, transaction_to_out


def _note_to_out(note: CaseNote) -> CaseNoteOut:
    return CaseNoteOut(
        id=note.id,
        case_id=note.case_id,
        author_sub=note.author_sub,
        author_role=note.author_role,
        body=note.body,
        created_at_utc=note.created_at_utc,
    )


def _case_to_out(case: AnalystCase, include_tx: bool = True) -> AnalystCaseOut:
    tx_out = (
        transaction_to_out(case.transaction)
        if include_tx and case.transaction is not None
        else None
    )
    return AnalystCaseOut(
        id=case.id,
        transaction_id=case.transaction_id,
        status=case.status,
        opened_by_sub=case.opened_by_sub,
        opened_by_role=case.opened_by_role,
        escalation_reason=case.escalation_reason,
        resolution_rationale=case.resolution_rationale,
        resolved_by_sub=case.resolved_by_sub,
        resolved_by_role=case.resolved_by_role,
        created_at_utc=case.created_at_utc,
        updated_at_utc=case.updated_at_utc,
        resolved_at_utc=case.resolved_at_utc,
        transaction=tx_out,
        notes=[_note_to_out(n) for n in case.notes],
    )


async def _load_case(session: AsyncSession, case_id: str) -> AnalystCase:
    case = await session.scalar(
        select(AnalystCase)
        .options(
            selectinload(AnalystCase.transaction).selectinload(Transaction.analyst_case),
            selectinload(AnalystCase.notes),
        )
        .where(AnalystCase.id == case_id)
    )
    if case is None:
        raise PayShieldError(
            status_code=404,
            code="CASE_NOT_FOUND",
            message=f"AnalystCase {case_id} was not found.",
            details={"case_id": case_id},
        )
    return case


async def open_case_for_transaction(
    session: AsyncSession,
    *,
    transaction_id: str,
    user: AuthUser,
    escalation_reason: str | None,
) -> AnalystCaseOut:
    tx = await session.scalar(
        select(Transaction)
        .options(selectinload(Transaction.analyst_case))
        .where(Transaction.id == transaction_id)
    )
    if tx is None:
        raise PayShieldError(
            status_code=404,
            code="TRANSACTION_NOT_FOUND",
            message=f"Transaction {transaction_id} was not found.",
            details={"transaction_id": transaction_id},
        )

    if tx.analyst_case is not None:
        raise PayShieldError(
            status_code=409,
            code="CASE_ALREADY_EXISTS",
            message="An AnalystCase already exists for this transaction.",
            details={"transaction_id": transaction_id, "case_id": tx.analyst_case.id},
        )

    clean_reason = escalation_reason.strip() if escalation_reason else None
    if tx.decision == Decision.APPROVE.value:
        if user.role != Role.OPS_LEAD:
            raise PayShieldError(
                status_code=403,
                code="INSUFFICIENT_ROLE_PERMISSIONS",
                message="Only OPS_LEAD may open a post-hoc audit case on an APPROVE transaction.",
            )
        if not clean_reason:
            raise PayShieldError(
                status_code=422,
                code="VALIDATION_ERROR",
                message="escalation_reason is required when opening an audit case on an APPROVE transaction.",
            )

    now_str = format_utc_iso(datetime.now(timezone.utc))
    case_row = AnalystCase(
        id=str(uuid.uuid4()),
        transaction_id=transaction_id,
        status="OPEN",
        opened_by_sub=user.sub,
        opened_by_role=user.role.value,
        escalation_reason=clean_reason,
        created_at_utc=now_str,
        updated_at_utc=now_str,
    )
    session.add(case_row)
    try:
        await session.commit()
    except IntegrityError as exc:
        await session.rollback()
        raise PayShieldError(
            status_code=409,
            code="CASE_ALREADY_EXISTS",
            message="An AnalystCase already exists for this transaction.",
            details={"transaction_id": transaction_id},
        ) from exc

    loaded = await _load_case(session, case_row.id)
    return _case_to_out(loaded)


async def get_case_detail(session: AsyncSession, case_id: str) -> AnalystCaseOut:
    case = await _load_case(session, case_id)
    return _case_to_out(case)


async def start_case_review(
    session: AsyncSession, *, case_id: str
) -> AnalystCaseOut:
    case = await _load_case(session, case_id)
    if case.status != "OPEN":
        raise PayShieldError(
            status_code=409,
            code="INVALID_CASE_TRANSITION",
            message=f"Cannot transition case from {case.status} to IN_REVIEW.",
            details={"current_status": case.status, "target_status": "IN_REVIEW"},
        )
    case.status = "IN_REVIEW"
    case.updated_at_utc = format_utc_iso(datetime.now(timezone.utc))
    await session.commit()
    loaded = await _load_case(session, case_id)
    return _case_to_out(loaded)


async def add_case_note(
    session: AsyncSession,
    *,
    case_id: str,
    user: AuthUser,
    body: str,
) -> CaseNoteOut:
    clean_body = body.strip()
    if not clean_body:
        raise PayShieldError(
            status_code=422,
            code="VALIDATION_ERROR",
            message="Note body cannot be blank.",
        )
    case = await _load_case(session, case_id)
    now_str = format_utc_iso(datetime.now(timezone.utc))
    note = CaseNote(
        id=str(uuid.uuid4()),
        case_id=case.id,
        author_sub=user.sub,
        author_role=user.role.value,
        body=clean_body,
        created_at_utc=now_str,
    )
    session.add(note)
    case.updated_at_utc = now_str
    await session.commit()
    return _note_to_out(note)


async def resolve_case(
    session: AsyncSession,
    *,
    case_id: str,
    user: AuthUser,
    target_status: str,
    resolution_rationale: str,
) -> AnalystCaseOut:
    clean_rationale = resolution_rationale.strip()
    if not clean_rationale:
        raise PayShieldError(
            status_code=422,
            code="VALIDATION_ERROR",
            message="resolution_rationale is required and cannot be blank.",
        )

    case = await _load_case(session, case_id)
    if case.status != "IN_REVIEW":
        raise PayShieldError(
            status_code=409,
            code="INVALID_CASE_TRANSITION",
            message=f"Case must be IN_REVIEW before resolving (current status: {case.status}).",
            details={"current_status": case.status, "target_status": target_status},
        )

    tx_decision = case.transaction.decision
    if tx_decision in (Decision.BLOCK.value, Decision.APPROVE.value):
        if user.role != Role.OPS_LEAD:
            raise PayShieldError(
                status_code=403,
                code="INSUFFICIENT_ROLE_PERMISSIONS",
                message=f"Only OPS_LEAD may resolve a {tx_decision} transaction case.",
            )

    now_str = format_utc_iso(datetime.now(timezone.utc))
    case.status = target_status
    case.resolution_rationale = clean_rationale
    case.resolved_by_sub = user.sub
    case.resolved_by_role = user.role.value
    case.updated_at_utc = now_str
    case.resolved_at_utc = now_str
    await session.commit()
    loaded = await _load_case(session, case_id)
    return _case_to_out(loaded)
