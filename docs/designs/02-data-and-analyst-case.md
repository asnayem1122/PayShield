# 02 — Data Model, Concurrency & `AnalystCase` Lifecycle

* **Status:** Draft (Quest 2)
* **Author:** MD. Ahnaf Shahryar Nayem
* **Scope:** Verified Python 3.15 async SQLite stack, `BdtPaisaType` (`Decimal` <-> `INTEGER`), DDL, WAL/`BEGIN IMMEDIATE` concurrency, `AnalystCase` state machine + RBAC, and idempotent seed dataset.

---

## 1. Verified Python 3.15 Backend Stack

Confirmed via `--only-binary=:all:` dry-run probe on `py -3.15` (`cp315-cp315-win_amd64`):
- **Web & Validation:** `fastapi==0.165.0`, `uvicorn==0.54.0`, `pydantic==2.14.4` (`pydantic_core==2.50.5`)
- **Database & Migrations:** `SQLAlchemy==2.1.9`, `aiosqlite==0.22.1`, `greenlet==3.5.6`, `alembic==1.20.1`
- **Auth & Timezones:** `PyJWT==2.15.1` (pure-Python `HS256`), `tzdata==2026.6`
- **Testing:** `pytest==9.2.0`, `httpx==0.29.0`, `anyio==4.16.0` (use `@pytest.mark.anyio` with `asyncio` backend so zero extra async test plugins are needed).

---

## 2. Exact `BdtPaisaType` & Database DDL

### 2.1 `BdtPaisaType` (`app/db/types.py`)
A SQLAlchemy `TypeDecorator` backed by SQLite `INTEGER` storing exact paisa (`1 BDT = 100 paisa`):
- `process_bind_param(value, dialect)`: Accepts `Decimal` only (raises `TypeError` on `float`), verifies scale `<= 2`, returns `int(value * 100)`.
- `process_result_value(value, dialect)`: Returns `(Decimal(value) / Decimal(100)).quantize(Decimal("0.01"))`.

### 2.2 Table Definitions

```sql
CREATE TABLE transactions (
    id TEXT PRIMARY KEY,
    idempotency_key TEXT NOT NULL UNIQUE,
    request_hash TEXT NOT NULL,
    account_id TEXT NOT NULL,
    device_id TEXT NOT NULL,
    counterparty_id TEXT NOT NULL,
    amount_paisa INTEGER NOT NULL CHECK (amount_paisa > 0),
    tx_timestamp_utc TEXT NOT NULL,
    tx_timestamp_dhaka TEXT NOT NULL,
    risk_score INTEGER NOT NULL CHECK (risk_score BETWEEN 0 AND 100),
    decision TEXT NOT NULL CHECK (decision IN ('APPROVE', 'REVIEW', 'BLOCK')),
    ruleset_version TEXT NOT NULL,
    triggered_rules_json TEXT NOT NULL,
    created_at TEXT NOT NULL
);

CREATE INDEX ix_transactions_account_ts ON transactions (account_id, tx_timestamp_utc);
CREATE INDEX ix_transactions_decision_created ON transactions (decision, created_at);

CREATE TABLE analyst_cases (
    id TEXT PRIMARY KEY,
    transaction_id TEXT NOT NULL UNIQUE REFERENCES transactions(id) ON DELETE RESTRICT,
    status TEXT NOT NULL CHECK (status IN ('OPEN', 'IN_REVIEW', 'RESOLVED_SAFE', 'RESOLVED_FRAUD')),
    opened_by_sub TEXT NOT NULL,
    opened_by_role TEXT NOT NULL,
    escalation_reason TEXT,
    resolution_rationale TEXT,
    resolved_by_sub TEXT,
    resolved_by_role TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    resolved_at TEXT
);

CREATE TABLE case_notes (
    id TEXT PRIMARY KEY,
    case_id TEXT NOT NULL REFERENCES analyst_cases(id) ON DELETE CASCADE,
    author_sub TEXT NOT NULL,
    author_role TEXT NOT NULL,
    body TEXT NOT NULL CHECK (length(trim(body)) > 0),
    created_at TEXT NOT NULL
);

CREATE INDEX ix_case_notes_case_created ON case_notes (case_id, created_at);
```

---

## 3. SQLite Concurrency & Integrity Guards

1. **Connection PRAGMAs:** On every SQLite connection (`@event.listens_for(engine.sync_engine, "connect")`):
   - `PRAGMA journal_mode=WAL;`
   - `PRAGMA foreign_keys=ON;`
   - `PRAGMA busy_timeout=5000;`
2. **Velocity Race-Condition Prevention:**
   - `POST /api/v1/transactions/evaluate` acquires a SQLite write lock up front via `BEGIN IMMEDIATE` before querying `AccountHistoryContext` and inserting the new `Transaction`. Concurrent evaluations for the same `account_id` serialize cleanly and never miscount `VELOCITY_10M`.
3. **Audit Immutability:**
   - `transactions` rows are append-only. Opening, updating, or resolving an `AnalystCase` never modifies `risk_score`, `decision`, or `triggered_rules_json`.

---

## 4. `AnalystCase` State Machine & RBAC Matrix

### 4.1 Allowed State Transitions (Strict)
```text
[No Case] --(open)--> OPEN --(start review)--> IN_REVIEW --(resolve)--> RESOLVED_SAFE | RESOLVED_FRAUD
```
- **No skipping:** `OPEN -> RESOLVED_*` is rejected with `409 Conflict` (`INVALID_CASE_TRANSITION`).
- **Terminal states:** `RESOLVED_SAFE` and `RESOLVED_FRAUD` are terminal in v1 (no reopening).
- **Cardinality:** Duplicate `POST /api/v1/transactions/{id}/case` returns `409 Conflict` (`CASE_ALREADY_EXISTS`).

### 4.2 Role-Based Access Control (RBAC)

| Action | `APPROVE` Tx | `REVIEW` Tx | `BLOCK` Tx |
| :--- | :--- | :--- | :--- |
| **Open Case** | `OPS_LEAD` only (`escalation_reason` required) | `FRAUD_ANALYST` or `OPS_LEAD` | `FRAUD_ANALYST` or `OPS_LEAD` |
| **Start Review (`OPEN -> IN_REVIEW`)** | `FRAUD_ANALYST` or `OPS_LEAD` | `FRAUD_ANALYST` or `OPS_LEAD` | `FRAUD_ANALYST` or `OPS_LEAD` |
| **Add `CaseNote` / Run Copilot** | `FRAUD_ANALYST` or `OPS_LEAD` | `FRAUD_ANALYST` or `OPS_LEAD` | `FRAUD_ANALYST` or `OPS_LEAD` |
| **Resolve (`RESOLVED_SAFE` / `RESOLVED_FRAUD`)** | `OPS_LEAD` only (`resolution_rationale` required) | `FRAUD_ANALYST` or `OPS_LEAD` (`resolution_rationale` required) | `OPS_LEAD` only (`resolution_rationale` required) |

Unauthorized role attempts return `403 Forbidden` (`INSUFFICIENT_ROLE_PERMISSIONS`).

---

## 5. Idempotent Demo Seed Dataset (`app/services/seed.py`)

Executed safely on startup (or via CLI) using deterministic `idempotency_key`s (`seed-tx-001` .. `seed-tx-008`) so re-runs are no-ops:
- **Account `ACC-BD-1001` (Established Retail):** 3 prior `APPROVE` transactions using `DEV-AND-01` and `CP-MERCHANT-01` (enables immediate testing of `NEW_DEVICE` and `NEW_COUNTERPARTY` without cold-start suppression).
- **Account `ACC-BD-1002` (High-Velocity / Untriaged Review):** 3 recent transactions within 10 minutes + 1 untriaged `REVIEW` transaction (`49,000.00` BDT structuring + off-hours) highlighted in the Risk Queue.
- **Account `ACC-BD-1003` (Escalated Block):** 1 `BLOCK` transaction (`120,000.00` BDT + off-hours + velocity) with an `OPEN` `AnalystCase` awaiting `Ops Lead` resolution.
