from __future__ import annotations

import httpx
import pytest

from app.seed import seed_demo_data


@pytest.mark.anyio
async def test_seed_idempotency_scores_and_copilot_fallback(
    test_app, client: httpx.AsyncClient
) -> None:
    async with test_app.state.session_factory() as session:
        first_run = await seed_demo_data(session)
        second_run = await seed_demo_data(session)

    expected = [
        ("seed-tx-001", 0, "APPROVE"),
        ("seed-tx-002", 20, "APPROVE"),
        ("seed-tx-003", 0, "APPROVE"),
        ("seed-tx-004", 53, "REVIEW"),
        ("seed-tx-005", 55, "REVIEW"),
        ("seed-tx-006", 20, "APPROVE"),
        ("seed-tx-007", 20, "APPROVE"),
        ("seed-tx-008", 20, "APPROVE"),
        ("seed-tx-009", 100, "BLOCK"),
    ]
    assert first_run == expected
    assert second_run == expected

    login = await client.post("/api/v1/auth/demo-login", json={"role": "FRAUD_ANALYST"})
    headers = {"Authorization": f"Bearer {login.json()['access_token']}"}

    summary = await client.get("/api/v1/dashboard/summary", headers=headers)
    assert summary.status_code == 200
    assert summary.json() == {
        "total_transactions": 9,
        "approve_count": 6,
        "review_count": 2,
        "block_count": 1,
        "untriaged_review_count": 1,
        "open_cases_count": 1,
    }

    # Find the seeded IN_REVIEW case on seed-tx-005
    txs = await client.get("/api/v1/transactions", headers=headers)
    assert txs.status_code == 200
    case_id = next(
        item["analyst_case"]["id"]
        for item in txs.json()["items"]
        if item["idempotency_key"] == "seed-tx-005"
    )

    en = await client.post(
        f"/api/v1/cases/{case_id}/copilot-summary",
        headers=headers,
        json={"lang": "en"},
    )
    assert en.status_code == 200
    assert en.json()["source"] == "deterministic_fallback"
    assert "AMT_ELEVATED" in en.json()["summary"]

    bn = await client.post(
        f"/api/v1/cases/{case_id}/copilot-summary",
        headers=headers,
        json={"lang": "bn"},
    )
    assert bn.status_code == 200
    assert bn.json()["source"] == "deterministic_fallback"
    assert "REVIEW" in bn.json()["summary"]
    assert len(bn.json()["verification_checklist"]) >= 1
