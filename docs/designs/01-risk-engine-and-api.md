# 01 — Risk Engine, Auth & API Contract (`HEURISTIC_RULES_V1`)

* **Status:** Resolved & Ready for Implementation (Quest 2)
* **Author:** MD. Ahnaf Shahryar Nayem
* **Scope:** Pure scoring engine (`app/engine/`), canonical JSON field dictionary, input validation, `Asia/Dhaka` time handling, idempotency, `HS256` JWT demo auth, and complete REST DTOs.

---

## 1. Canonical API JSON Field Dictionary (Cross-Spec Parity)

All backend Pydantic schemas, SQLite mappings, and Flutter DTOs share these exact field names and wire types:
- **Money:** `amount_bdt` (JSON 2-decimal-place `string`, e.g., `"49000.00"`) <-> SQLite `amount_paisa` (`INTEGER`) <-> Dart `String amountBdt` (zero `double`).
- **Timestamps:**
  - Evaluate request input: `tx_timestamp` (ISO-8601 string with explicit offset or `Z`).
  - API response outputs: `tx_timestamp_utc` (`YYYY-MM-DDTHH:MM:SS.ffffffZ`), `tx_timestamp_dhaka` (`YYYY-MM-DDTHH:MM:SS+06:00`), `created_at_utc` (`YYYY-MM-DDTHH:MM:SS.ffffffZ`).
- **Actor IDs:** `opened_by_sub`, `resolved_by_sub`, `author_sub` (plus `*_role` in `{"FRAUD_ANALYST", "OPS_LEAD"}`).
- **Embedded `0..1` Case Summary (on Transaction list & detail):**
  `analyst_case: { "id": str, "status": str, "opened_by_sub": str, "created_at_utc": str } | null` (loaded via `selectinload(Transaction.analyst_case)`).
- **Triggered Rule Item:** `{ "code": str, "weight": int, "reason": str }`.

---

## 2. Pure Scoring Engine (`app/engine/rules_v1.py`)

`HEURISTIC_RULES_V1` is a pure Python module with **zero** FastAPI, SQLAlchemy, or I/O imports. All monetary math uses `decimal.Decimal` (never `float`).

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

Score is capped at `risk_score = min(100, sum(rule.weight for rule in triggered_rules))`.
Decision is derived separately from `risk_score`:
- `0 <= risk_score <= 39` -> `APPROVE`
- `40 <= risk_score <= 74` -> `REVIEW`
- `75 <= risk_score <= 100` -> `BLOCK`

| Rule Code (`code`) | Exact Condition (`Decimal` / `Asia/Dhaka`) | Weight | Group / Guard |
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

## 3. Input Validation, Timezones, Velocity & Idempotency

1. **BDT `amount_bdt` Validation:**
   - Accepted in JSON strictly as a string (e.g., `"49000.00"`), regex `^\d+(\.\d{1,2})?$`.
   - Reject JSON numbers (`float`/`int` literals), `<= 0`, `NaN`/`Infinity`, or `> 2` decimal places with `422 Unprocessable Entity` (`INVALID_BDT_AMOUNT`). Never silently round.
2. **`Asia/Dhaka` Timestamp Normalization:**
   - `tx_timestamp` must be an ISO-8601 string with an explicit offset or `Z` (`tzinfo is not None` and `utcoffset() is not None`). Naive timestamps return `422` (`NAIVE_TIMESTAMP_NOT_ALLOWED`).
   - Normalize to UTC (`tx_timestamp_utc = dt.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%fZ")`) and Dhaka (`tx_timestamp_dhaka = dt.astimezone(ZoneInfo("Asia/Dhaka")).strftime("%Y-%m-%dT%H:%M:%S+06:00")`, `tzdata` pinned).
   - **Clock-skew guard:** Reject `tx_utc > now_utc + timedelta(minutes=5)` with `422` (`FUTURE_TIMESTAMP_EXCEEDED`).
3. **Authoritative Velocity Window (`VELOCITY_10M`):**
   - Computed server-side only (no client risk flags or counts accepted).
   - Counts strictly *prior* persisted transactions for the same `account_id` where `tx_timestamp_utc - 10 minutes <= prior.tx_timestamp_utc <= tx_timestamp_utc`.
4. **Idempotency (`POST /api/v1/transactions/evaluate`):**
   - `idempotency_key` (`str`, `1..64` chars) is **required**.
   - `canonical_payload = {"account_id": account_id, "amount_bdt": f"{amount.quantize(Decimal('0.01'))}", "counterparty_id": counterparty_id, "device_id": device_id, "tx_timestamp_utc": tx_timestamp_utc}`
   - `request_hash = sha256(json.dumps(canonical_payload, sort_keys=True, separators=(",", ":")).encode("utf-8")).hexdigest()`
   - Same key + matching `request_hash` -> `200 OK` (`idempotent_replay: true`).
   - Same key + mismatched `request_hash` -> `409 Conflict` (`IDEMPOTENCY_KEY_CONFLICT`).
   - New key -> `201 Created` (`idempotent_replay: false`).

---

## 4. Auth, Security & Standard Error Envelope

- **Demo Login (`POST /api/v1/auth/demo-login`):**
  - `PAYSHIELD_DEMO_MODE` defaults to `"false"` in application config (set `"true"` explicitly in local dev `.env`). When `"false"`, `demo-login` returns `403 Forbidden` (`DEMO_MODE_DISABLED`).
  - Issues an `HS256` JWT via pure-Python `PyJWT` (`sub`, `role` in `{"FRAUD_ANALYST", "OPS_LEAD"}`, `iat`, `exp` 8h).
  - All JWT verification calls **must** pin `jwt.decode(token, secret, algorithms=["HS256"])`.
- **Startup Secret Guard:** If `PAYSHIELD_DEMO_MODE=false` and `PAYSHIELD_JWT_SECRET` is missing or `< 32` chars, abort startup with `RuntimeError`.
- **Global Error Envelope (All `401`, `403`, `404`, `409`, `422`, `500` responses):**
  Override FastAPI's `RequestValidationError`, `HTTPException`, and domain exceptions so **every** error returns:
  ```json
  {
    "error": {
      "code": "VALIDATION_ERROR",
      "message": "Human-readable explanation.",
      "details": {}
    }
  }
  ```
  Enumerated error codes: `401` (`UNAUTHORIZED`, `TOKEN_EXPIRED`), `403` (`DEMO_MODE_DISABLED`, `INSUFFICIENT_ROLE_PERMISSIONS`), `404` (`TRANSACTION_NOT_FOUND`, `CASE_NOT_FOUND`), `409` (`IDEMPOTENCY_KEY_CONFLICT`, `CASE_ALREADY_EXISTS`, `INVALID_CASE_TRANSITION`), `422` (`VALIDATION_ERROR`, `INVALID_BDT_AMOUNT`, `NAIVE_TIMESTAMP_NOT_ALLOWED`, `FUTURE_TIMESTAMP_EXCEEDED`).

---

## 5. Complete REST Endpoints & JSON DTO Schemas (All 12 Routes)

### 5.1 Auth
1. **`POST /api/v1/auth/demo-login`** (Public when `PAYSHIELD_DEMO_MODE=true`)
   - Request: `{ "role": "FRAUD_ANALYST" | "OPS_LEAD" }`
   - `200 OK`: `{ "access_token": "jwt...", "token_type": "bearer", "expires_in_seconds": 28800, "user": { "sub": "demo-analyst", "role": "FRAUD_ANALYST" } }`
2. **`GET /api/v1/auth/me`** (Authenticated)
   - `200 OK`: `{ "sub": "demo-analyst", "role": "FRAUD_ANALYST" }`

### 5.2 Transactions & Dashboard
3. **`POST /api/v1/transactions/evaluate`** (Authenticated)
   - Request: `{ "idempotency_key": "uuid-or-key", "account_id": "ACC-BD-1001", "device_id": "DEV-AND-01", "counterparty_id": "CP-MERCHANT-01", "amount_bdt": "49000.00", "tx_timestamp": "2026-11-20T03:30:00+06:00" }`
   - `201 Created` (or `200 OK` on replay):
     ```json
     {
       "id": "uuid",
       "idempotency_key": "uuid-or-key",
       "account_id": "ACC-BD-1001",
       "device_id": "DEV-AND-01",
       "counterparty_id": "CP-MERCHANT-01",
       "amount_bdt": "49000.00",
       "tx_timestamp_utc": "2026-11-19T21:30:00.000000Z",
       "tx_timestamp_dhaka": "2026-11-20T03:30:00+06:00",
       "risk_score": 53,
       "decision": "REVIEW",
       "ruleset_version": "HEURISTIC_RULES_V1",
       "triggered_rules": [
         { "code": "AMT_MODERATE", "weight": 15, "reason": "Amount 49000.00 BDT in moderate band (25,000.00–49,999.99)" },
         { "code": "STRUCTURING_BAND", "weight": 18, "reason": "Amount 49000.00 BDT in structuring window (48,000.00–49,999.99)" },
         { "code": "OFF_HOURS_DHAKA", "weight": 20, "reason": "Dhaka local time 03:30:00 in off-hours window [02:00, 05:00)" }
       ],
       "analyst_case": null,
       "idempotent_replay": false,
       "created_at_utc": "2026-11-28T09:30:00.123456Z"
     }
     ```
4. **`GET /api/v1/transactions`** (Authenticated)
   - Query params: `limit` (default `50`, min `1`, max `200`), `offset` (default `0`, min `0`), `decision` (optional `APPROVE | REVIEW | BLOCK`), `untriaged_only` (bool, default `false`; when `true`, filters `decision == 'REVIEW' AND no linked AnalystCase`), `account_id` (optional exact/prefix match).
   - Sort order: `ORDER BY created_at_utc DESC, id DESC`.
   - `200 OK`: `{ "items": [ /* Transaction objects with embedded analyst_case */ ], "total": 9, "limit": 50, "offset": 0 }`
5. **`GET /api/v1/transactions/{id}`** (Authenticated)
   - `200 OK`: Single Transaction object (same schema as above, without `idempotent_replay`, with `analyst_case`). Returns `404 TRANSACTION_NOT_FOUND` if missing.
6. **`GET /api/v1/dashboard/summary`** (Authenticated)
   - `200 OK`:
     ```json
     {
       "total_transactions": 9,
       "approve_count": 6,
       "review_count": 2,
       "block_count": 1,
       "untriaged_review_count": 1,
       "open_cases_count": 1
     }
     ```

### 5.3 Analyst Cases (`0..1`)
7. **`POST /api/v1/transactions/{id}/case`** (Authenticated; `APPROVE` requires `OPS_LEAD`)
   - Request: `{ "escalation_reason": "Optional for REVIEW/BLOCK; required non-empty for APPROVE" }`
   - `201 Created`: Full `AnalystCase` object (see below). Errors: `404 TRANSACTION_NOT_FOUND`, `409 CASE_ALREADY_EXISTS`, `403 INSUFFICIENT_ROLE_PERMISSIONS`, `422` (missing `escalation_reason` on `APPROVE`).
8. **`GET /api/v1/cases/{case_id}`** (Authenticated)
   - `200 OK`:
     ```json
     {
       "id": "uuid",
       "transaction_id": "uuid",
       "status": "IN_REVIEW",
       "opened_by_sub": "demo-analyst",
       "opened_by_role": "FRAUD_ANALYST",
       "escalation_reason": null,
       "resolution_rationale": null,
       "resolved_by_sub": null,
       "resolved_by_role": null,
       "created_at_utc": "2026-11-28T09:30:00.000000Z",
       "updated_at_utc": "2026-11-28T09:31:00.000000Z",
       "resolved_at_utc": null,
       "transaction": { /* Full Transaction object (analyst_case omitted or summary) */ },
       "notes": [
         {
           "id": "uuid",
           "case_id": "uuid",
           "author_sub": "demo-analyst",
           "author_role": "FRAUD_ANALYST",
           "body": "Initial device check started.",
           "created_at_utc": "2026-11-28T09:31:00.000000Z"
         }
       ]
     }
     ```
9. **`PATCH /api/v1/cases/{case_id}/status`** (Authenticated)
   - Request: `{ "status": "IN_REVIEW" }`
   - `200 OK`: Updated `AnalystCase` object. Rejects any other target or non-`OPEN` source with `409 INVALID_CASE_TRANSITION`.
10. **`POST /api/v1/cases/{case_id}/notes`** (Authenticated)
    - Request: `{ "body": "Non-empty analyst note" }`
    - `201 Created`: `CaseNote` object (`id`, `case_id`, `author_sub`, `author_role`, `body`, `created_at_utc`).
11. **`POST /api/v1/cases/{case_id}/resolve`** (Authenticated; `BLOCK` and `APPROVE` require `OPS_LEAD`)
    - Request: `{ "status": "RESOLVED_SAFE" | "RESOLVED_FRAUD", "resolution_rationale": "Mandatory non-empty rationale" }`
    - `200 OK`: Updated `AnalystCase` object. Rejects if current status != `IN_REVIEW` (`409 INVALID_CASE_TRANSITION`) or role lacks permission (`403 INSUFFICIENT_ROLE_PERMISSIONS`).

### 5.4 Optional Read-Only AI Copilot
12. **`POST /api/v1/cases/{case_id}/copilot-summary`** (Authenticated)
    - Request: `{ "lang": "en" | "bn" }` (`Literal["en", "bn"]`, `422` otherwise).
    - Config: `PAYSHIELD_COPILOT_API_KEY` (optional), `PAYSHIELD_COPILOT_TIMEOUT_SECONDS=5.0`.
    - `200 OK` (returns `source: "deterministic_fallback"` when API key is unset or on upstream failure/timeout; renders localized English or Bengali strings):
      ```json
      {
        "case_id": "uuid",
        "lang": "bn",
        "summary": "লেনদেনটি REVIEW হিসেবে চিহ্নিত হয়েছে (স্কোর 53/100)। কারণ: AMT_MODERATE (+15), STRUCTURING_BAND (+18), OFF_HOURS_DHAKA (+20)।",
        "verification_checklist": [
          "গ্রাহকের সাম্প্রতিক সেশন লগের সাথে ডিভাইস আইডি যাচাই করুন।",
          "রাত ০২:০০–০৫:০০ (Asia/Dhaka) লেনদেনের জন্য গ্রাহকের সাথে নিশ্চিতকরণ কল করুন।"
        ],
        "source": "deterministic_fallback",
        "disclaimer": "শুধুমাত্র পঠনযোগ্য প্রমাণ সারসংক্ষেপ। risk_score বা decision পরিবর্তন করে না।"
      }
      ```
