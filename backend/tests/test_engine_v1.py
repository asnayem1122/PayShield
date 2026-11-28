from __future__ import annotations

from datetime import datetime
from decimal import Decimal
from zoneinfo import ZoneInfo

import pytest

from app.db.types import BdtPaisaType
from app.engine.rules_v1 import (
    AccountHistoryContext,
    Decision,
    TransactionInput,
    derive_decision,
    evaluate_heuristic_v1,
)

DHAKA = ZoneInfo("Asia/Dhaka")


def _empty_history() -> AccountHistoryContext:
    return AccountHistoryContext(
        prior_tx_count=0,
        recent_10m_tx_count=0,
        known_device_ids=frozenset(),
        known_counterparty_ids=frozenset(),
    )


def test_decision_threshold_boundaries() -> None:
    assert derive_decision(0) == Decision.APPROVE
    assert derive_decision(39) == Decision.APPROVE
    assert derive_decision(40) == Decision.REVIEW
    assert derive_decision(74) == Decision.REVIEW
    assert derive_decision(75) == Decision.BLOCK
    assert derive_decision(100) == Decision.BLOCK


@pytest.mark.parametrize(
    ("hour", "minute", "second", "expected_off_hours"),
    [
        (1, 59, 59, False),
        (2, 0, 0, True),
        (4, 59, 59, True),
        (5, 0, 0, False),
    ],
)
def test_off_hours_dhaka_boundaries_and_never_standalone_block(
    hour: int, minute: int, second: int, expected_off_hours: bool
) -> None:
    dt = datetime(2026, 11, 20, hour, minute, second, tzinfo=DHAKA)
    res = evaluate_heuristic_v1(
        TransactionInput(
            account_id="ACC-1",
            device_id="DEV-1",
            counterparty_id="CP-1",
            amount_bdt=Decimal("500.00"),
            tx_timestamp_dhaka=dt,
        ),
        _empty_history(),
    )
    codes = {r.code for r in res.triggered_rules}
    assert ("OFF_HOURS_DHAKA" in codes) is expected_off_hours
    assert res.decision == Decision.APPROVE
    assert res.risk_score == (20 if expected_off_hours else 0)


def test_cold_start_guard_prevents_new_device_and_counterparty_on_first_tx() -> None:
    dt = datetime(2026, 11, 20, 12, 0, 0, tzinfo=DHAKA)
    res = evaluate_heuristic_v1(
        TransactionInput(
            account_id="ACC-NEW",
            device_id="DEV-X",
            counterparty_id="CP-X",
            amount_bdt=Decimal("1000.00"),
            tx_timestamp_dhaka=dt,
        ),
        _empty_history(),
    )
    assert res.risk_score == 0
    assert res.decision == Decision.APPROVE
    assert res.triggered_rules == ()


def test_all_nine_rules_and_score_cap_at_100() -> None:
    dt = datetime(2026, 11, 20, 3, 0, 0, tzinfo=DHAKA)
    history = AccountHistoryContext(
        prior_tx_count=4,
        recent_10m_tx_count=3,
        known_device_ids=frozenset({"DEV-OLD"}),
        known_counterparty_ids=frozenset({"CP-OLD"}),
    )
    res = evaluate_heuristic_v1(
        TransactionInput(
            account_id="ACC-1",
            device_id="DEV-NEW",
            counterparty_id="CP-NEW",
            amount_bdt=Decimal("100000.00"),
            tx_timestamp_dhaka=dt,
        ),
        history,
    )
    codes = {r.code for r in res.triggered_rules}
    assert codes == {
        "AMT_HIGH",
        "ROUND_AMOUNT",
        "OFF_HOURS_DHAKA",
        "VELOCITY_10M",
        "NEW_DEVICE",
        "NEW_COUNTERPARTY",
    }
    assert res.risk_score == 100
    assert res.decision == Decision.BLOCK


def test_amount_tiers_and_structuring_bands() -> None:
    dt = datetime(2026, 11, 20, 12, 0, 0, tzinfo=DHAKA)
    # 24,000.00 -> STRUCTURING_BAND (18)
    r1 = evaluate_heuristic_v1(
        TransactionInput("A", "D", "C", Decimal("24000.00"), dt),
        _empty_history(),
    )
    assert [r.code for r in r1.triggered_rules] == ["STRUCTURING_BAND"]
    assert r1.risk_score == 18

    # 49,000.00 -> AMT_MODERATE (15) + STRUCTURING_BAND (18) = 33
    r2 = evaluate_heuristic_v1(
        TransactionInput("A", "D", "C", Decimal("49000.00"), dt),
        _empty_history(),
    )
    assert {r.code for r in r2.triggered_rules} == {"AMT_MODERATE", "STRUCTURING_BAND"}
    assert r2.risk_score == 33

    # 95,000.00 -> AMT_ELEVATED (28) + STRUCTURING_BAND (18) = 46 (REVIEW)
    r3 = evaluate_heuristic_v1(
        TransactionInput("A", "D", "C", Decimal("95000.00"), dt),
        _empty_history(),
    )
    assert {r.code for r in r3.triggered_rules} == {"AMT_ELEVATED", "STRUCTURING_BAND"}
    assert r3.risk_score == 46
    assert r3.decision == Decision.REVIEW


def test_bdt_paisa_type_rejects_float_non_finite_and_excess_scale() -> None:
    t = BdtPaisaType()
    assert t.process_bind_param(None, None) is None  # type: ignore[arg-type]
    assert t.process_bind_param(Decimal("49000.00"), None) == 4900000  # type: ignore[arg-type]
    assert t.process_result_value(4900000, None) == Decimal("49000.00")  # type: ignore[arg-type]

    with pytest.raises(TypeError):
        t.process_bind_param(49000.00, None)  # type: ignore[arg-type]
    with pytest.raises(ValueError):
        t.process_bind_param(Decimal("NaN"), None)  # type: ignore[arg-type]
    with pytest.raises(ValueError):
        t.process_bind_param(Decimal("10.999"), None)  # type: ignore[arg-type]
