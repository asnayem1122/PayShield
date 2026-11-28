from __future__ import annotations

import re
from datetime import datetime, timedelta, timezone
from decimal import Decimal, InvalidOperation
from typing import Annotated, Literal
from zoneinfo import ZoneInfo

from pydantic import BaseModel, BeforeValidator, ConfigDict, Field

from app.core.security import Role
from app.engine.rules_v1 import Decision

DHAKA_TZ = ZoneInfo("Asia/Dhaka")
_BDT_RE = re.compile(r"^\d+(\.\d{1,2})?$")


def _validate_amount_bdt(value: object) -> Decimal:
    if not isinstance(value, str):
        raise ValueError(
            "INVALID_BDT_AMOUNT: amount_bdt must be a JSON string (e.g. '49000.00'), not a number."
        )
    stripped = value.strip()
    if not _BDT_RE.match(stripped):
        raise ValueError(
            "INVALID_BDT_AMOUNT: amount_bdt must be a positive decimal string with at most 2 decimal places."
        )
    try:
        dec = Decimal(stripped)
    except InvalidOperation as exc:
        raise ValueError("INVALID_BDT_AMOUNT: invalid decimal string.") from exc
    if not dec.is_finite() or dec <= Decimal("0"):
        raise ValueError("INVALID_BDT_AMOUNT: amount_bdt must be strictly > 0.")
    return dec.quantize(Decimal("0.01"))


def _validate_tx_timestamp(value: object) -> datetime:
    if not isinstance(value, str):
        raise ValueError("tx_timestamp must be an ISO-8601 string with timezone offset.")
    try:
        dt = datetime.fromisoformat(value.strip())
    except ValueError as exc:
        raise ValueError("Invalid ISO-8601 tx_timestamp format.") from exc
    if dt.tzinfo is None or dt.utcoffset() is None:
        raise ValueError(
            "NAIVE_TIMESTAMP_NOT_ALLOWED: tx_timestamp must include an explicit timezone offset or 'Z'."
        )
    now_utc = datetime.now(timezone.utc)
    if dt.astimezone(timezone.utc) > now_utc + timedelta(minutes=5):
        raise ValueError(
            "FUTURE_TIMESTAMP_EXCEEDED: tx_timestamp cannot exceed current time by more than 5 minutes."
        )
    return dt


BdtDecimal = Annotated[Decimal, BeforeValidator(_validate_amount_bdt)]
AwareTimestamp = Annotated[datetime, BeforeValidator(_validate_tx_timestamp)]


class DemoLoginRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    role: Role


class AuthUserOut(BaseModel):
    sub: str
    role: Role


class DemoLoginResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expires_in_seconds: int
    user: AuthUserOut


class EvaluateTransactionRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    idempotency_key: str = Field(min_length=1, max_length=64)
    account_id: str = Field(min_length=1, max_length=64)
    device_id: str = Field(min_length=1, max_length=64)
    counterparty_id: str = Field(min_length=1, max_length=64)
    amount_bdt: BdtDecimal
    tx_timestamp: AwareTimestamp


class TriggeredRuleOut(BaseModel):
    code: str
    weight: int
    reason: str


class AnalystCaseSummaryOut(BaseModel):
    id: str
    status: str
    opened_by_sub: str
    created_at_utc: str


class TransactionOut(BaseModel):
    id: str
    idempotency_key: str
    account_id: str
    device_id: str
    counterparty_id: str
    amount_bdt: str
    tx_timestamp_utc: str
    tx_timestamp_dhaka: str
    risk_score: int
    decision: Decision
    ruleset_version: str
    triggered_rules: list[TriggeredRuleOut]
    analyst_case: AnalystCaseSummaryOut | None
    created_at_utc: str


class EvaluateTransactionResponse(TransactionOut):
    idempotent_replay: bool


class TransactionListResponse(BaseModel):
    items: list[TransactionOut]
    total: int
    limit: int
    offset: int


class DashboardSummaryResponse(BaseModel):
    total_transactions: int
    approve_count: int
    review_count: int
    block_count: int
    untriaged_review_count: int
    open_cases_count: int


class OpenCaseRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    escalation_reason: str | None = None


class UpdateCaseStatusRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    status: Literal["IN_REVIEW"]


class AddCaseNoteRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    body: str = Field(min_length=1, max_length=2000)


class ResolveCaseRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    status: Literal["RESOLVED_SAFE", "RESOLVED_FRAUD"]
    resolution_rationale: str = Field(min_length=1, max_length=2000)


class CaseNoteOut(BaseModel):
    id: str
    case_id: str
    author_sub: str
    author_role: str
    body: str
    created_at_utc: str


class AnalystCaseOut(BaseModel):
    id: str
    transaction_id: str
    status: str
    opened_by_sub: str
    opened_by_role: str
    escalation_reason: str | None
    resolution_rationale: str | None
    resolved_by_sub: str | None
    resolved_by_role: str | None
    created_at_utc: str
    updated_at_utc: str
    resolved_at_utc: str | None
    transaction: TransactionOut | None = None
    notes: list[CaseNoteOut] = Field(default_factory=list)


class CopilotSummaryRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    lang: Literal["en", "bn"]


class CopilotSummaryResponse(BaseModel):
    case_id: str
    lang: Literal["en", "bn"]
    summary: str
    verification_checklist: list[str]
    source: Literal["llm", "deterministic_fallback"]
    disclaimer: str
