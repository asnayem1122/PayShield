# 02 — Data Model, Concurrency & `AnalystCase` Lifecycle

* **Status:** Resolved & Ready for Implementation (Quest 2)
* **Author:** MD. Ahnaf Shahryar Nayem
* **Scope:** Verified Python 3.15 async SQLite stack, hardened `BdtPaisaType`, DDL, SQLAlchemy 2.1 + `aiosqlite` `BEGIN IMMEDIATE` recipe, `AnalystCase` state machine + RBAC, and verified 9-row seed dataset.

---

## 1. Verified Python 3.15 Backend Stack & Test Runner

Confirmed via `--only-binary=:all:` dry-run probe on `py -3.15` (`cp315-cp315-win_amd64`):
- **Web & Validation:** `fastapi==0.165.0`, `uvicorn==0.54.0`, `pydantic==2.14.4` (`pydantic_core==2.50.5`)
- **Database & Migrations:** `SQLAlchemy==2.1.9`, `aiosqlite==0.22.1`, `greenlet==3.5.6`, `alembic==1.20.1`
- **Auth & Timezones:** `PyJWT==2.15.1` (pure-Python `HS256`), `tzdata==2026.6`
- **Testing:** `pytest==9.2.0`, `httpx==0.29.0`, `anyio==4.16.0`.
  - **Async Test Runner Pinning:** `backend/tests/conftest.py` **must** define:
    ```python
    @pytest.fixture
    def anyio_backend():
        return "asyncio"
    ```
    so `@pytest.mark.anyio` does not attempt to run `trio` variants.

---

## 2. Exact `BdtPaisaType` & Database DDL

### 2.1 Hardened `BdtPaisaType` (`app/db/types.py`)
A SQLAlchemy `TypeDecorator` backed by SQLite `INTEGER` storing exact paisa (`1 BDT = 100 paisa`):
- `process_bind_param(self, value, dialect)`:
  1. If `value is None`: return `None`.
  2. If `not isinstance(value, Decimal)`: raise `TypeError("BdtPaisaType requires Decimal")`.
  3. If `not value.is_finite()`: raise `ValueError("BdtPaisaType requires finite Decimal")`.
  4. `exp = value.as_tuple().exponent`; if `not isinstance(exp, int) or exp < -2`: raise `ValueError("BDT amount cannot exceed 2 decimal places")`.
  5. Return `int((value * Decimal("100")).to_integral_exact())`.
- `process_result_value(self, value, dialect)`:
  1. If `value is None`: return `None`.
  2. Return `(Decimal(value) / Decimal(100)).quantize(Decimal("0.01"))`.

### 2.2 Table Definitions

All `*_utc` timestamp columns store fixed-width `YYYY-MM-DDTHH:MM:SS.ffffffZ` strings for exact SQLite lexicographical range queries. `tx_timestamp_dhaka` stores `YYYY-MM-DDTHH:MM:SS+06:00`.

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
    created_at_utc TEXT NOT NULL
);

CREATE INDEX ix_transactions_account_ts ON transactions (account_id, tx_timestamp_utc);
CREATE INDEX ix_transactions_decision_created ON transactions (decision, created_at_utc, id);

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
    created_at_utc TEXT NOT NULL,
    updated_at_utc TEXT NOT NULL,
    resolved_at_utc TEXT
);

CREATE TABLE case_notes (
    id TEXT PRIMARY KEY,
    case_id TEXT NOT NULL REFERENCES analyst_cases(id) ON DELETE CASCADE,
    author_sub TEXT NOT NULL,
    author_role TEXT NOT NULL,
    body TEXT NOT NULL CHECK (length(trim(body)) > 0),
    created_at_utc TEXT NOT NULL
);

CREATE INDEX ix_case_notes_case_created ON case_notes (case_id, created_at_utc);
```

---

## 3. SQLAlchemy 2.1 + `aiosqlite` Concurrency Recipe

To avoid `OperationalError: cannot start a transaction within a transaction` while serializing `evaluate` writes:

1. **Disable DBAPI implicit transactions & set PRAGMAs on connect (`engine.sync_engine`):**
   ```python
   @event.listens_for(engine.sync_engine, "connect")
   def _on_connect(dbapi_connection, connection_record):
       dbapi_connection.isolation_level = None
       cursor = dbapi_connection.cursor()
       cursor.execute("PRAGMA journal_mode=WAL;")
       cursor.execute("PRAGMA foreign_keys=ON;")
       cursor.execute("PRAGMA busy_timeout=5000;")
       cursor.close()
   ```
2. **Emit `BEGIN IMMEDIATE` on transaction start (`engine.sync_engine`):**
   ```python
   @event.listens_for(engine.sync_engine, "begin")
   def _on_begin(conn):
       conn.exec_driver_sql("BEGIN IMMEDIATE")
   ```
   *(SQLAlchemy owns `BEGIN IMMEDIATE` / `COMMIT` / `ROLLBACK`, so `AsyncSession` cleanly serializes concurrent `evaluate` calls without double-transaction errors.)*
3. **Audit Immutability:** `transactions` rows are append-only. Case actions never alter `risk_score`, `decision`, or `triggered_rules_json`.

---

## 4. `AnalystCase` State Machine & RBAC Matrix

### 4.1 Allowed State Transitions (Exhaustive)
```text
[No Case] --(open)--> OPEN --(start review)--> IN_REVIEW --(resolve)--> RESOLVED_SAFE | RESOLVED_FRAUD
```
- **Allowed transitions ONLY:** `{OPEN -> IN_REVIEW, IN_REVIEW -> RESOLVED_SAFE, IN_REVIEW -> RESOLVED_FRAUD}`.
- **Any other transition** (e.g., `OPEN -> RESOLVED_*`, `IN_REVIEW -> OPEN`, or any transition from `RESOLVED_SAFE` / `RESOLVED_FRAUD`) returns `409 Conflict` (`INVALID_CASE_TRANSITION`).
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

Executed idempotently on startup using fixed historical `Asia/Dhaka` timestamps (`2026-11-19` to `2026-11-20`) and deterministic `idempotency_key`s (`seed-tx-001`..`seed-tx-009`), evaluated through `HEURISTIC_RULES_V1` in chronological order:

| Key | Account | Device / CP | Amount (`amount_bdt`) | Dhaka Timestamp (`+06:00`) | Triggered Rules & Math | Score / Decision |
| :--- | :--- | :--- | :---: | :--- | :--- | :---: |
| `seed-tx-001` | `ACC-BD-1001` | `DEV-A1` / `CP-M1` | `4500.00` | `2026-11-19T10:00:00+06:00` | *(none; 1st tx cold-start)* | `0` `APPROVE` |
| `seed-tx-002` | `ACC-BD-1001` | `DEV-A1` / `CP-M1` | `8000.00` | `2026-11-20T03:15:00+06:00` | `OFF_HOURS_DHAKA` (+20) | `20` `APPROVE` |
| `seed-tx-003` | `ACC-BD-1002` | `DEV-B1` / `CP-M2` | `6000.00` | `2026-11-19T11:00:00+06:00` | *(none; 1st tx cold-start)* | `0` `APPROVE` |
| `seed-tx-004` | `ACC-BD-1002` | `DEV-B1` / `CP-M2` | `49000.00` | `2026-11-20T03:30:00+06:00` | `AMT_MODERATE` (+15) + `STRUCTURING_BAND` (+18) + `OFF_HOURS_DHAKA` (+20) | `53` `REVIEW` *(untriaged)* |
| `seed-tx-005` | `ACC-BD-1002` | `DEV-B2` / `CP-M9` | `55000.00` | `2026-11-20T15:00:00+06:00` | `AMT_ELEVATED` (+28) + `NEW_DEVICE` (+15) + `NEW_COUNTERPARTY` (+12) | `55` `REVIEW` *(with `IN_REVIEW` case + 1 note)* |
| `seed-tx-006` | `ACC-BD-1003` | `DEV-C1` / `CP-M3` | `3000.00` | `2026-11-20T02:02:00+06:00` | `OFF_HOURS_DHAKA` (+20) | `20` `APPROVE` |
| `seed-tx-007` | `ACC-BD-1003` | `DEV-C1` / `CP-M3` | `3500.00` | `2026-11-20T02:05:00+06:00` | `OFF_HOURS_DHAKA` (+20) | `20` `APPROVE` |
| `seed-tx-008` | `ACC-BD-1003` | `DEV-C1` / `CP-M3` | `4000.00` | `2026-11-20T02:08:00+06:00` | `OFF_HOURS_DHAKA` (+20) | `20` `APPROVE` |
| `seed-tx-009` | `ACC-BD-1003` | `DEV-C9` / `CP-M8` | `100000.00` | `2026-11-20T02:10:00+06:00` | `AMT_HIGH` (+42) + `ROUND_AMOUNT` (+10) + `OFF_HOURS_DHAKA` (+20) + `VELOCITY_10M` (+25) + `NEW_DEVICE` (+15) + `NEW_COUNTERPARTY` (+12) = `124` | `100` `BLOCK` *(capped)* |

*Note:* Unit and integration tests for `VELOCITY_10M` must construct explicit timestamps within 10 minutes of the test transaction rather than relying on startup-relative wall-clock time.
