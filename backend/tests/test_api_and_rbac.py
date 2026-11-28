from __future__ import annotations

from datetime import datetime, timedelta, timezone

import httpx
import pytest

from app.core.config import Settings


def test_startup_secret_guard_requires_secret_when_demo_mode_false(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    monkeypatch.setenv("PAYSHIELD_DEMO_MODE", "false")
    monkeypatch.delenv("PAYSHIELD_JWT_SECRET", raising=False)
    with pytest.raises(RuntimeError, match="PAYSHIELD_JWT_SECRET"):
        Settings.from_env()


async def _login(client: httpx.AsyncClient, role: str) -> dict[str, str]:
    resp = await client.post("/api/v1/auth/demo-login", json={"role": role})
    assert resp.status_code == 200
    token = resp.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


@pytest.mark.anyio
async def test_auth_and_unified_error_envelope(client: httpx.AsyncClient) -> None:
    # 401 when unauthenticated
    r = await client.get("/api/v1/auth/me")
    assert r.status_code == 401
    assert r.json()["error"]["code"] == "UNAUTHORIZED"

    headers = await _login(client, "FRAUD_ANALYST")
    me = await client.get("/api/v1/auth/me", headers=headers)
    assert me.status_code == 200
    assert me.json()["role"] == "FRAUD_ANALYST"

    # 404 on missing transaction
    r404 = await client.get("/api/v1/transactions/nonexistent-id", headers=headers)
    assert r404.status_code == 404
    assert r404.json()["error"]["code"] == "TRANSACTION_NOT_FOUND"


@pytest.mark.anyio
async def test_input_validation_decimal_and_timestamps(
    client: httpx.AsyncClient,
) -> None:
    headers = await _login(client, "FRAUD_ANALYST")
    base = {
        "idempotency_key": "val-1",
        "account_id": "ACC-VAL",
        "device_id": "DEV-1",
        "counterparty_id": "CP-1",
        "amount_bdt": "100.00",
        "tx_timestamp": "2026-11-20T10:00:00+06:00",
    }

    # Float literal rejected
    r_float = await client.post(
        "/api/v1/transactions/evaluate",
        headers=headers,
        json={**base, "amount_bdt": 100.0},
    )
    assert r_float.status_code == 422
    assert r_float.json()["error"]["code"] == "INVALID_BDT_AMOUNT"

    # >2 decimal places rejected
    r_scale = await client.post(
        "/api/v1/transactions/evaluate",
        headers=headers,
        json={**base, "amount_bdt": "10.999"},
    )
    assert r_scale.status_code == 422
    assert r_scale.json()["error"]["code"] == "INVALID_BDT_AMOUNT"

    # Zero/negative rejected
    r_zero = await client.post(
        "/api/v1/transactions/evaluate",
        headers=headers,
        json={**base, "amount_bdt": "0"},
    )
    assert r_zero.status_code == 422
    assert r_zero.json()["error"]["code"] == "INVALID_BDT_AMOUNT"

    # Naive timestamp rejected
    r_naive = await client.post(
        "/api/v1/transactions/evaluate",
        headers=headers,
        json={**base, "tx_timestamp": "2026-11-20T10:00:00"},
    )
    assert r_naive.status_code == 422
    assert r_naive.json()["error"]["code"] == "NAIVE_TIMESTAMP_NOT_ALLOWED"

    # Future timestamp > 5 minutes rejected
    future_ts = (datetime.now(timezone.utc) + timedelta(minutes=10)).isoformat()
    r_future = await client.post(
        "/api/v1/transactions/evaluate",
        headers=headers,
        json={**base, "tx_timestamp": future_ts},
    )
    assert r_future.status_code == 422
    assert r_future.json()["error"]["code"] == "FUTURE_TIMESTAMP_EXCEEDED"


@pytest.mark.anyio
async def test_idempotency_replay_and_conflict(client: httpx.AsyncClient) -> None:
    headers = await _login(client, "FRAUD_ANALYST")
    payload = {
        "idempotency_key": "idem-key-1",
        "account_id": "ACC-IDEM",
        "device_id": "DEV-1",
        "counterparty_id": "CP-1",
        "amount_bdt": "1500.00",
        "tx_timestamp": "2026-11-20T10:00:00+06:00",
    }
    r1 = await client.post(
        "/api/v1/transactions/evaluate", headers=headers, json=payload
    )
    assert r1.status_code == 201
    assert r1.json()["idempotent_replay"] is False

    # Same key + same payload -> 200 replay
    r2 = await client.post(
        "/api/v1/transactions/evaluate", headers=headers, json=payload
    )
    assert r2.status_code == 200
    assert r2.json()["idempotent_replay"] is True
    assert r2.json()["id"] == r1.json()["id"]

    # Same key + different payload -> 409
    r3 = await client.post(
        "/api/v1/transactions/evaluate",
        headers=headers,
        json={**payload, "amount_bdt": "2500.00"},
    )
    assert r3.status_code == 409
    assert r3.json()["error"]["code"] == "IDEMPOTENCY_KEY_CONFLICT"


@pytest.mark.anyio
async def test_case_cardinality_state_machine_rbac_and_immutability(
    client: httpx.AsyncClient,
) -> None:
    analyst_h = await _login(client, "FRAUD_ANALYST")
    ops_h = await _login(client, "OPS_LEAD")

    # 1. Create APPROVE tx
    approve_tx = (
        await client.post(
            "/api/v1/transactions/evaluate",
            headers=analyst_h,
            json={
                "idempotency_key": "tx-approve-1",
                "account_id": "ACC-RBAC",
                "device_id": "DEV-1",
                "counterparty_id": "CP-1",
                "amount_bdt": "500.00",
                "tx_timestamp": "2026-11-20T10:00:00+06:00",
            },
        )
    ).json()
    assert approve_tx["decision"] == "APPROVE"

    # Analyst cannot open case on APPROVE -> 403
    r_forbid = await client.post(
        f"/api/v1/transactions/{approve_tx['id']}/case",
        headers=analyst_h,
        json={"escalation_reason": "Audit check"},
    )
    assert r_forbid.status_code == 403
    assert r_forbid.json()["error"]["code"] == "INSUFFICIENT_ROLE_PERMISSIONS"

    # Ops Lead can open case on APPROVE with escalation_reason -> 201
    r_ops_open = await client.post(
        f"/api/v1/transactions/{approve_tx['id']}/case",
        headers=ops_h,
        json={"escalation_reason": "Post-hoc audit sampling"},
    )
    assert r_ops_open.status_code == 201
    approve_case_id = r_ops_open.json()["id"]

    # Duplicate case creation -> 409 CASE_ALREADY_EXISTS
    r_dup = await client.post(
        f"/api/v1/transactions/{approve_tx['id']}/case",
        headers=ops_h,
        json={"escalation_reason": "Duplicate"},
    )
    assert r_dup.status_code == 409
    assert r_dup.json()["error"]["code"] == "CASE_ALREADY_EXISTS"

    # Cannot skip IN_REVIEW -> 409 INVALID_CASE_TRANSITION
    r_skip = await client.post(
        f"/api/v1/cases/{approve_case_id}/resolve",
        headers=ops_h,
        json={"status": "RESOLVED_SAFE", "resolution_rationale": "Skip attempt"},
    )
    assert r_skip.status_code == 409
    assert r_skip.json()["error"]["code"] == "INVALID_CASE_TRANSITION"

    # 2. Create BLOCK tx (high amount + round + off-hours + new device + new cp = 42+10+20+15+12 = 99)
    block_tx = (
        await client.post(
            "/api/v1/transactions/evaluate",
            headers=analyst_h,
            json={
                "idempotency_key": "tx-block-1",
                "account_id": "ACC-RBAC",
                "device_id": "DEV-NEW",
                "counterparty_id": "CP-NEW",
                "amount_bdt": "100000.00",
                "tx_timestamp": "2026-11-20T03:00:00+06:00",
            },
        )
    ).json()
    assert block_tx["decision"] == "BLOCK"
    assert block_tx["risk_score"] == 99

    # Analyst opens BLOCK case and moves OPEN -> IN_REVIEW
    block_case = (
        await client.post(
            f"/api/v1/transactions/{block_tx['id']}/case",
            headers=analyst_h,
            json={},
        )
    ).json()
    assert block_case["status"] == "OPEN"

    r_in_rev = await client.patch(
        f"/api/v1/cases/{block_case['id']}/status",
        headers=analyst_h,
        json={"status": "IN_REVIEW"},
    )
    assert r_in_rev.status_code == 200
    assert r_in_rev.json()["status"] == "IN_REVIEW"

    # Analyst cannot resolve BLOCK case -> 403
    r_analyst_res = await client.post(
        f"/api/v1/cases/{block_case['id']}/resolve",
        headers=analyst_h,
        json={"status": "RESOLVED_FRAUD", "resolution_rationale": "Confirmed"},
    )
    assert r_analyst_res.status_code == 403

    # Ops Lead resolves BLOCK case -> 200
    r_ops_res = await client.post(
        f"/api/v1/cases/{block_case['id']}/resolve",
        headers=ops_h,
        json={"status": "RESOLVED_FRAUD", "resolution_rationale": "Confirmed fraud"},
    )
    assert r_ops_res.status_code == 200
    assert r_ops_res.json()["status"] == "RESOLVED_FRAUD"

    # Terminal state: cannot transition back -> 409
    r_reopen = await client.patch(
        f"/api/v1/cases/{block_case['id']}/status",
        headers=ops_h,
        json={"status": "IN_REVIEW"},
    )
    assert r_reopen.status_code == 409
    assert r_reopen.json()["error"]["code"] == "INVALID_CASE_TRANSITION"

    # Transaction evidence remains immutable
    tx_after = (
        await client.get(f"/api/v1/transactions/{block_tx['id']}", headers=ops_h)
    ).json()
    assert tx_after["risk_score"] == 99
    assert tx_after["decision"] == "BLOCK"
    assert tx_after["analyst_case"]["status"] == "RESOLVED_FRAUD"
