from __future__ import annotations

from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import Settings
from app.core.security import AuthUser, get_current_user, get_settings
from app.db.session import get_db_session
from app.schemas import (
    AddCaseNoteRequest,
    AnalystCaseOut,
    CaseNoteOut,
    CopilotSummaryRequest,
    CopilotSummaryResponse,
    OpenCaseRequest,
    ResolveCaseRequest,
    UpdateCaseStatusRequest,
)
from app.services.cases import (
    _load_case,
    add_case_note,
    get_case_detail,
    open_case_for_transaction,
    resolve_case,
    start_case_review,
)
from app.services.copilot import generate_copilot_summary

router = APIRouter(tags=["cases"])


@router.post(
    "/transactions/{transaction_id}/case",
    response_model=AnalystCaseOut,
    status_code=201,
)
async def open_case_endpoint(
    transaction_id: str,
    body: OpenCaseRequest,
    user: AuthUser = Depends(get_current_user),
    session: AsyncSession = Depends(get_db_session),
) -> AnalystCaseOut:
    return await open_case_for_transaction(
        session,
        transaction_id=transaction_id,
        user=user,
        escalation_reason=body.escalation_reason,
    )


@router.get("/cases/{case_id}", response_model=AnalystCaseOut)
async def get_case_endpoint(
    case_id: str,
    _user: AuthUser = Depends(get_current_user),
    session: AsyncSession = Depends(get_db_session),
) -> AnalystCaseOut:
    return await get_case_detail(session, case_id)


@router.patch("/cases/{case_id}/status", response_model=AnalystCaseOut)
async def update_case_status_endpoint(
    case_id: str,
    body: UpdateCaseStatusRequest,
    _user: AuthUser = Depends(get_current_user),
    session: AsyncSession = Depends(get_db_session),
) -> AnalystCaseOut:
    _ = body.status
    return await start_case_review(session, case_id=case_id)


@router.post("/cases/{case_id}/notes", response_model=CaseNoteOut, status_code=201)
async def add_case_note_endpoint(
    case_id: str,
    body: AddCaseNoteRequest,
    user: AuthUser = Depends(get_current_user),
    session: AsyncSession = Depends(get_db_session),
) -> CaseNoteOut:
    return await add_case_note(
        session, case_id=case_id, user=user, body=body.body
    )


@router.post("/cases/{case_id}/resolve", response_model=AnalystCaseOut)
async def resolve_case_endpoint(
    case_id: str,
    body: ResolveCaseRequest,
    user: AuthUser = Depends(get_current_user),
    session: AsyncSession = Depends(get_db_session),
) -> AnalystCaseOut:
    return await resolve_case(
        session,
        case_id=case_id,
        user=user,
        target_status=body.status,
        resolution_rationale=body.resolution_rationale,
    )


@router.post("/cases/{case_id}/copilot-summary", response_model=CopilotSummaryResponse)
async def copilot_summary_endpoint(
    case_id: str,
    body: CopilotSummaryRequest,
    _user: AuthUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
    session: AsyncSession = Depends(get_db_session),
) -> CopilotSummaryResponse:
    case = await _load_case(session, case_id)
    return await generate_copilot_summary(
        case_id=case.id,
        tx=case.transaction,
        lang=body.lang,
        settings=settings,
    )
