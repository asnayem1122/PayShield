# 01 — Risk Engine, Auth & API Contract (`HEURISTIC_RULES_V1`)

* **Status:** Draft (Quest 2)
* **Author:** MD. Ahnaf Shahryar Nayem
* **Scope:** Pure scoring engine (`app/engine/`), input validation, `Asia/Dhaka` time handling, idempotency, `HS256` JWT demo auth, and REST API DTOs.

---

## 1. Pure Scoring Engine (`app/engine/rules_v1.py`)

`HEURISTIC_RULES_V1` is a pure Python module with **zero** FastAPI, SQLAlchemy, or I/O imports. All monetary math uses `decimal.Decimal` (never `float`).

### 1.1 Input & Context Contracts
```python
@dataclass(frozen=True, slots=True)
class TransactionInput:
    account_id: str
    device_id: str
    counterparty_id: str
    amount_bdt: Decimal          # Strictly > 0, scale <= 2
    tx_timestamp_dhaka: datetime # Aware datetime in ZoneInfo("Asia/Dhaka")

@dataclass(frozen=True, slots=True)
class AccountHistoryContext:
    prior_tx_count: int
    recent_10m_tx_count: int
    known_device_ids: frozenset[str]
    known_counterparty_ids: frozenset[str]
```

### 1.2 Exact `HEURISTIC_RULES_V1` Rule Table
Score is capped at `risk_score = min(100, sum(rule.weight for rule in triggered_rules))`.
Decision is derived separately from `risk_score`:
- `0 <= risk_score <= 39` -> `APPROVE`
- `40 <= risk_score <= 74` -> `REVIEW`
- `75 <= risk_score <= 100` -> `BLOCK`

| Rule Code | Exact Condition (`Decimal` / `Asia/Dhaka`) | Weight | Group / Guard |
| :--- | :--- | :---: | :--- |
| `AMT_MODERATE` | `Decimal("25000.00") <= amount_bdt <= Decimal("49999.99")` | +15 | Mutually exclusive amount tier |
| `AMT_ELEVATED` | `Decimal("50000.00") <= amount_bdt <= Decimal("99999.99")` | +28 | Mutually exclusive amount tier |
| `AMT_HIGH` | `amount_bdt >= Decimal("100000.00")` | +42 | Mutually exclusive amount tier |
| `STRUCTURING_BAND` | `(24,000.00..24,999.99)` OR `(48,000.00..49,999.99)` OR `(95,000.00..99,999.99)` inclusive | +18 | Stacks with amount tier if applicable |
| `ROUND_AMOUNT` | `amount_bdt >= Decimal("20000.00")` AND `amount_bdt % Decimal("10000.00") == Decimal("0")` | +10 | Exact 10k BDT multiple |
| `OFF_HOURS_DHAKA` | `time(2, 0, 0) <= tx_timestamp_dhaka.time() < time(5, 0, 0)` | +20 | Half-open `[02:00:00, 05:00:00)`; never standalone block |
| `VELOCITY_10M` | `recent_10m_tx_count >= 3` | +25 | Server-side 10-min prior window |
| `NEW_DEVICE` | `prior_tx_count >= 1` AND `device_id not in known_device_ids` | +15 | Cold-start guarded |
| `NEW_COUNTERPARTY` | `prior_tx_count >= 1` AND `counterparty_id not in known_counterparty_ids` | +12 | Cold-start guarded |

---

## 2. Input Validation, Timezones & Velocity Semantics

1. **BDT `amount` Validation:**
   - Accepted in JSON strictly as a string (e.g., `"49000.00"`), regex `^\d+(\.\d{1,2})?$`.
   - Reject JSON numbers (`float`/`int` literals), negative/zero values (`<= 0`), `NaN`/`Infinity`, or `> 2` decimal places with `422 Unprocessable Entity` (`INVALID_BDT_AMOUNT`). Never silently round.
2. **`Asia/Dhaka` Timestamp Normalization:**
   - `tx_timestamp` must be an ISO-8601 string with an explicit timezone offset (`tzinfo is not None` and `utcoffset() is not None`). Naive timestamps return `422` (`NAIVE_TIMESTAMP_NOT_ALLOWED`).
   - Convert via `.astimezone(ZoneInfo("Asia/Dhaka"))` (`tzdata` pinned).
   - **Clock-skew guard:** Reject timestamps more than 5 minutes in the future (`tx_utc > now_utc + timedelta(minutes=5)`) with `422` (`FUTURE_TIMESTAMP_EXCEEDED`).
3. **Authoritative Velocity Window (`VELOCITY_10M`):**
   - Computed server-side only (no client risk flags or counts accepted).
   - Counts strictly *prior* persisted transactions for the same `account_id` where:
     `tx_timestamp_utc - 10 minutes <= prior.tx_timestamp_utc <= tx_timestamp_utc`.

---

## 3. Idempotency (`POST /api/v1/transactions/evaluate`)

- `idempotency_key` (`str`, `1..64` chars) is **required** in the request body.
- Compute `request_hash = sha256(canonical_json(account_id, device_id, counterparty_id, canonical_2dp_amount, tx_timestamp_utc_iso))`.
- If `idempotency_key` already exists:
  - **Matching `request_hash`:** Replay the persisted transaction with `200 OK` and `idempotent_replay: true`.
  - **Mismatched `request_hash`:** Return `409 Conflict` (`IDEMPOTENCY_KEY_CONFLICT`).
- If `idempotency_key` is new: Persist and return `201 Created` with `idempotent_replay: false`.

---

## 4. Auth, Security & Standard Error Envelope

- **Demo Login (`POST /api/v1/auth/demo-login`):**
  - Gated by `PAYSHIELD_DEMO_MODE=true` (returns `403 Forbidden` when `false`).
  - Request: `{ "role": "FRAUD_ANALYST" | "OPS_LEAD" }`.
  - Issues an `HS256` JWT via pure-Python `PyJWT` (no `cryptography` dependency) with claims: `sub` (`"demo-analyst"` or `"demo-ops-lead"`), `role`, `iat`, `exp` (8 hours).
- **Startup Secret Guard:**
  - Read `PAYSHIELD_JWT_SECRET`. If `PAYSHIELD_DEMO_MODE=false` and the secret is missing or `< 32` characters, abort startup with `RuntimeError`. If `PAYSHIELD_DEMO_MODE=true` and unset, use a clearly logged ephemeral/dev-only secret.
- **Standard Error Envelope:**
```json
{
  "error": {
    "code": "CASE_ALREADY_EXISTS",
    "message": "An AnalystCase already exists for this transaction.",
    "details": { "transaction_id": "..." }
  }
}
```

---

## 5. Complete REST Endpoints & DTOs

| Method & Path | Auth Role | Purpose |
| :--- | :--- | :--- |
| `POST /api/v1/auth/demo-login` | Public (demo mode) | Issue `HS256` JWT for `FRAUD_ANALYST` or `OPS_LEAD` |
| `GET /api/v1/auth/me` | Any authenticated | Return current `sub` and `role` |
| `POST /api/v1/transactions/evaluate` | Any authenticated | Validate, compute history, score `HEURISTIC_RULES_V1`, persist |
| `GET /api/v1/transactions` | Any authenticated | Paginated list (`limit`, `offset`, `decision`, `untriaged_only`, `account_id`) |
| `GET /api/v1/transactions/{id}` | Any authenticated | Full transaction verdict + `triggered_rules` + optional `case` summary |
| `GET /api/v1/dashboard/summary` | Any authenticated | Counts by `APPROVE` / `REVIEW` / `BLOCK`, untriaged `REVIEW` count, open cases |
| `POST /api/v1/transactions/{id}/case` | Analyst / Ops Lead* | Open `0..1` `AnalystCase` (*`APPROVE` requires `OPS_LEAD` + `escalation_reason`) |
| `GET /api/v1/cases/{case_id}` | Any authenticated | Case details + linked transaction + append-only `notes` |
| `PATCH /api/v1/cases/{case_id}/status` | Any authenticated | Transition `OPEN -> IN_REVIEW` |
| `POST /api/v1/cases/{case_id}/notes` | Any authenticated | Append a `CaseNote` |
| `POST /api/v1/cases/{case_id}/resolve` | Analyst / Ops Lead* | Transition `IN_REVIEW -> RESOLVED_SAFE | RESOLVED_FRAUD` (*`BLOCK`/`APPROVE` requires `OPS_LEAD`) |
| `POST /api/v1/cases/{case_id}/copilot-summary` | Any authenticated | Read-only AI summary (`lang: "en" | "bn"`) with deterministic fallback |

### Copilot Response Contract (`POST /api/v1/cases/{case_id}/copilot-summary`)
```json
{
  "case_id": "uuid",
  "lang": "en",
  "summary": "Transaction flagged for REVIEW (score 50/100) due to AMT_MODERATE (+15), OFF_HOURS_DHAKA (+20), and NEW_DEVICE (+15).",
  "verification_checklist": [
    "Verify customer device fingerprint against recent session logs.",
    "Confirm beneficiary counterparty relationship for 25,000.00+ BDT transfer."
  ],
  "source": "deterministic_fallback",
  "disclaimer": "Read-only evidence summary. Does not alter risk_score or decision."
}
```
When no LLM API key is configured—or if the upstream LLM call times out or fails—`CopilotService` returns `source: "deterministic_fallback"` generated directly from the immutable `Transaction.triggered_rules_json` snapshot.
