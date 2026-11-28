from __future__ import annotations

from fastapi import APIRouter, Depends, Query, Response
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import AuthUser, get_current_user
from app.db.session import get_db_session
from app.engine.rules_v1 import Decision
from app.schemas import (
    DashboardSummaryResponse,
    EvaluateTransactionRequest,
    EvaluateTransactionResponse,
    TransactionListResponse,
    TransactionOut,
)
from app.services.evaluation import (
    evaluate_and_persist,
    get_dashboard_summary,
    get_transaction_by_id,
    list_transactions,
)

router = APIRouter(tags=["transactions"])


@router.post(
    "/transactions/evaluate",
    response_model=EvaluateTransactionResponse,
    status_code=201,
)
async def evaluate_transaction_endpoint(
    body: EvaluateTransactionRequest,
    response: Response,
    _user: AuthUser = Depends(get_current_user),
    session: AsyncSession = Depends(get_db_session),
) -> EvaluateTransactionResponse:
    result = await evaluate_and_persist(session, body)
    if result.idempotent_replay:
        response.status_code = 200
    return result


@router.get("/transactions", response_model=TransactionListResponse)
async def list_transactions_endpoint(
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    decision: Decision | None = Query(default=None),
    untriaged_only: bool = Query(default=False),
    account_id: str | None = Query(default=None),
    _user: AuthUser = Depends(get_current_user),
    session: AsyncSession = Depends(get_db_session),
) -> TransactionListResponse:
    return await list_transactions(
        session,
        limit=limit,
        offset=offset,
        decision=decision,
        untriaged_only=untriaged_only,
        account_id=account_id,
    )


@router.get("/transactions/{transaction_id}", response_model=TransactionOut)
async def get_transaction_endpoint(
    transaction_id: str,
    _user: AuthUser = Depends(get_current_user),
    session: AsyncSession = Depends(get_db_session),
) -> TransactionOut:
    return await get_transaction_by_id(session, transaction_id)


@router.get("/dashboard/summary", response_model=DashboardSummaryResponse)
async def dashboard_summary_endpoint(
    _user: AuthUser = Depends(get_current_user),
    session: AsyncSession = Depends(get_db_session),
) -> DashboardSummaryResponse:
    return await get_dashboard_summary(session)
