from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, time
from decimal import Decimal
from enum import StrEnum

RULESET_VERSION = "HEURISTIC_RULES_V1"

_AMT_20K = Decimal("20000.00")
_AMT_24K = Decimal("24000.00")
_AMT_24999 = Decimal("24999.99")
_AMT_25K = Decimal("25000.00")
_AMT_48K = Decimal("48000.00")
_AMT_49999 = Decimal("49999.99")
_AMT_50K = Decimal("50000.00")
_AMT_95K = Decimal("95000.00")
_AMT_99999 = Decimal("99999.99")
_AMT_100K = Decimal("100000.00")
_AMT_10K = Decimal("10000.00")
_ZERO = Decimal("0")

_OFF_HOURS_START = time(2, 0, 0)
_OFF_HOURS_END = time(5, 0, 0)


class Decision(StrEnum):
    APPROVE = "APPROVE"
    REVIEW = "REVIEW"
    BLOCK = "BLOCK"


@dataclass(frozen=True, slots=True)
class TransactionInput:
    account_id: str
    device_id: str
    counterparty_id: str
    amount_bdt: Decimal
    tx_timestamp_dhaka: datetime


@dataclass(frozen=True, slots=True)
class AccountHistoryContext:
    prior_tx_count: int
    recent_10m_tx_count: int
    known_device_ids: frozenset[str]
    known_counterparty_ids: frozenset[str]


@dataclass(frozen=True, slots=True)
class TriggeredRule:
    code: str
    weight: int
    reason: str


@dataclass(frozen=True, slots=True)
class ScoringResult:
    ruleset_version: str
    risk_score: int
    decision: Decision
    triggered_rules: tuple[TriggeredRule, ...]


def derive_decision(risk_score: int) -> Decision:
    if risk_score <= 39:
        return Decision.APPROVE
    if risk_score <= 74:
        return Decision.REVIEW
    return Decision.BLOCK


def evaluate_heuristic_v1(
    tx: TransactionInput,
    history: AccountHistoryContext,
) -> ScoringResult:
    """Deterministic HEURISTIC_RULES_V1 scoring engine (0-100)."""
    amt = tx.amount_bdt
    triggered: list[TriggeredRule] = []

    # 1. Mutually exclusive amount tiers
    if _AMT_25K <= amt <= _AMT_49999:
        triggered.append(
            TriggeredRule(
                code="AMT_MODERATE",
                weight=15,
                reason=f"Amount {amt:.2f} BDT in moderate band (25,000.00-49,999.99).",
            )
        )
    elif _AMT_50K <= amt <= _AMT_99999:
        triggered.append(
            TriggeredRule(
                code="AMT_ELEVATED",
                weight=28,
                reason=f"Amount {amt:.2f} BDT in elevated band (50,000.00-99,999.99).",
            )
        )
    elif amt >= _AMT_100K:
        triggered.append(
            TriggeredRule(
                code="AMT_HIGH",
                weight=42,
                reason=f"Amount {amt:.2f} BDT in high-value band (>= 100,000.00).",
            )
        )

    # 2. Structuring / threshold-avoidance windows
    if (
        (_AMT_24K <= amt <= _AMT_24999)
        or (_AMT_48K <= amt <= _AMT_49999)
        or (_AMT_95K <= amt <= _AMT_99999)
    ):
        triggered.append(
            TriggeredRule(
                code="STRUCTURING_BAND",
                weight=18,
                reason=f"Amount {amt:.2f} BDT falls in a threshold-avoidance structuring band.",
            )
        )

    # 3. Exact 10k round-amount multiple >= 20,000.00
    if amt >= _AMT_20K and (amt % _AMT_10K) == _ZERO:
        triggered.append(
            TriggeredRule(
                code="ROUND_AMOUNT",
                weight=10,
                reason=f"Amount {amt:.2f} BDT is an exact 10,000.00 BDT multiple >= 20,000.00.",
            )
        )

    # 4. Asia/Dhaka off-hours [02:00:00, 05:00:00) — weighted signal, never standalone block
    local_time = tx.tx_timestamp_dhaka.time().replace(tzinfo=None)
    if _OFF_HOURS_START <= local_time < _OFF_HOURS_END:
        triggered.append(
            TriggeredRule(
                code="OFF_HOURS_DHAKA",
                weight=20,
                reason=(
                    f"Dhaka local time {local_time.strftime('%H:%M:%S')} "
                    "is within off-hours window [02:00:00, 05:00:00)."
                ),
            )
        )

    # 5. Server-side 10-minute velocity window
    if history.recent_10m_tx_count >= 3:
        triggered.append(
            TriggeredRule(
                code="VELOCITY_10M",
                weight=25,
                reason=(
                    f"Account {tx.account_id} has {history.recent_10m_tx_count} "
                    "prior transactions in the preceding 10-minute window."
                ),
            )
        )

    # 6. Cold-start guarded new device & new counterparty signals
    if history.prior_tx_count >= 1:
        if tx.device_id not in history.known_device_ids:
            triggered.append(
                TriggeredRule(
                    code="NEW_DEVICE",
                    weight=15,
                    reason=f"Device {tx.device_id} has not been seen before for {tx.account_id}.",
                )
            )
        if tx.counterparty_id not in history.known_counterparty_ids:
            triggered.append(
                TriggeredRule(
                    code="NEW_COUNTERPARTY",
                    weight=12,
                    reason=f"Counterparty {tx.counterparty_id} has not been seen before for {tx.account_id}.",
                )
            )

    risk_score = min(100, sum(rule.weight for rule in triggered))
    decision = derive_decision(risk_score)
    return ScoringResult(
        ruleset_version=RULESET_VERSION,
        risk_score=risk_score,
        decision=decision,
        triggered_rules=tuple(triggered),
    )
