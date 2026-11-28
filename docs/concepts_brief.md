# PayShield (Precision Sentinel) — Concepts Brief

* **Author:** MD. Ahnaf Shahryar Nayem
* **Date:** 2026-11-28

## Overview

PayShield (Precision Sentinel) is an internal financial operations and transaction fraud-triage console—not a consumer wallet. Fraud Analysts and Operations Leads use it to evaluate BDT transactions against a deterministic, explainable heuristic engine (`HEURISTIC_RULES_V1`), inspect triggered rule evidence, and manage optional `0..1` investigation cases (`AnalystCase`) with an immutable audit trail.

The backend runs on FastAPI (Python 3.15 via `py -3.15`) with async SQLAlchemy 2.0, SQLite (`aiosqlite`), Alembic, and lightweight HS256 JWT authentication (`POST /api/v1/auth/demo-login`). The frontend runs on Flutter 3.50 / Dart 3.14 using official MVVM (`ChangeNotifier` + `go_router` + `http`), responsive across Android mobile (`<600dp`) and Windows desktop / Chrome web (`>=840dp`), styled in high-contrast Precision Sentinel surfaces (Emerald, Amber, Crimson) with zero neon-glass effects.

---

## Analysis

A 7-lens Goldfish brainstorm review (`egm-design`, `egm-codebase-details`, `egm-zoom-out`, `egm-comprehension`, `egm-implementation-readiness`, `egm-structural`, `egm-inventive-catalyst`) stress-tested the anchored hypothesis against the 6 Locked Iron Laws in `GEMINI.md` and surfaced four critical technical traps plus concrete architectural resolutions.

### 1. Four Critical Technical Traps Identified

1. **SQLite `Decimal` Coercion Trap:** SQLite has no native fixed-point `DECIMAL` type; `NUMERIC` affinity can silently coerce values to IEEE-754 `float` in driver or query paths.
   - **Resolution:** Store BDT amounts as `INTEGER` paisa (`amount * 100`) via a custom SQLAlchemy `TypeDecorator` (`BdtPaisaType`). This guarantees exact `Decimal` in Python, exact SQL range queries and indexing in SQLite, and zero `float` anywhere. Serialize BDT amounts as 2-decimal-place strings (e.g., `"24999.99"`) in JSON DTOs, and never parse them into `double` in Dart.
2. **Python 3.15 (`py -3.15`) Windows Wheel Risk:** Using pure-Python `PyJWT` (HS256, without `cryptography`) avoids OpenSSL/Rust build failures, **but** `pydantic-core` and `greenlet` (required by SQLAlchemy async) ship native extensions that may lack prebuilt Python 3.15 Windows wheels.
   - **Resolution:** Run a dependency probe (`py -3.15 -m venv backend/.venv` and install `fastapi`, `sqlalchemy[asyncio]`, `aiosqlite`, `alembic`, `pyjwt`, `pytest`, `httpx`, `tzdata`) as the very first gate before writing application code.
3. **Windows `ZoneInfo("Asia/Dhaka")` Missing `tzdata` Trap:** Windows does not include an IANA timezone database. Without `tzdata` in `requirements.txt`, `ZoneInfo("Asia/Dhaka")` raises `ZoneInfoNotFoundError`.
   - **Resolution:** Pin `tzdata` in `backend/requirements.txt` and normalize all incoming timestamps to `Asia/Dhaka` (`UTC+06:00`). Define the off-hours window as half-open `[02:00:00, 05:00:00)`.
4. **Concurrent Velocity Race Condition:** Under SQLite's default `DEFERRED` transactions, two concurrent `POST /api/v1/transactions/evaluate` calls for the same `account_id` can miscount the 10-minute sliding velocity window.
   - **Resolution:** Support an optional `idempotency_key` (`UNIQUE` on `Transaction`) and execute evaluation writes under `BEGIN IMMEDIATE` (or serialized write transaction) so velocity counts remain deterministic.

### 2. Inventive Decoupling & Structural Patterns

- **Pure Scoring Engine (`app/engine/`):** Separate database querying from rule evaluation via a pure `AccountHistoryContext(prior_tx_count, recent_10m_tx_count, known_device_ids, known_counterparty_ids)` dataclass. `HEURISTIC_RULES_V1` becomes 100% deterministic, fast, and unit-testable with zero DB or FastAPI imports.
- **Cold-Start Guard & Seeded History:** `NEW_DEVICE` and `NEW_COUNTERPARTY` only fire when `prior_tx_count >= 1` for `account_id`, preventing false-positive stacking on brand-new accounts. An idempotent `seed.py` populates realistic prior BDT transactions across sample accounts so reviewers can immediately test velocity and new-device/counterparty rules.
- **Append-Only `CaseNote` Table:** Model analyst notes as a separate `case_notes` table (`case_id` FK, `author_id`, `author_role`, `body`, `created_at`) instead of a mutable JSON column on `AnalystCase`.
- **Template-First AI Copilot (`app/services/copilot.py`):** Build the deterministic local template narrator (English and Bengali) *first* from the immutable `Transaction.triggered_rules` snapshot. Any external LLM call is strictly an optional, read-only prose polisher with automatic fallback to the local template. AI never computes BDT math, alters `risk_score`, or changes `decision`.

---

## Goals vs. Non-Goals

* **In-Scope Goals:**
  * Deterministic `HEURISTIC_RULES_V1` (0–100) in FastAPI with strict `Decimal` BDT math and `Asia/Dhaka` timezone handling.
  * Server-side authoritative velocity, new-device, and new-counterparty evaluation from persisted SQLite history.
  * `Transaction 1 — 0..1 AnalystCase` enforced at the DB level (`UNIQUE(transaction_id)` -> HTTP `409 Conflict` on duplicate) with RBAC (`Fraud Analyst` vs. `Ops Lead`) and immutable transaction evidence.
  * Lightweight `HS256` JWT demo login (`POST /api/v1/auth/demo-login`) for `Fraud Analyst` and `Ops Lead`.
  * Read-only AI Analyst Copilot (EN/BN) inside `AnalystCase` with deterministic local template fallback.
  * Responsive 4-screen Flutter 3.50 MVVM console (`Risk Queue`, `Transaction Evaluator`, `Risk Verdict Detail`, `Analyst Case Workspace`) using Emerald/Amber/Crimson + high-contrast neutral surfaces.

* **Out-of-Scope Non-Goals:**
  * Consumer wallet features (balances, P2P transfers, onboarding KYC, push notifications).
  * Machine learning fraud models or AI-driven scoring/decision overrides.
  * Multi-case history per transaction (strictly `0..1` per Locked Iron Law #5).
  * Neon-glass, glassmorphism, or dark-cyberpunk UI styling (strictly banned per Locked Iron Law #6).
  * Client-supplied risk booleans or velocity counts in the Evaluator payload.

---

## Alternatives Weighed

1. **SQLite `NUMERIC` / `TEXT` vs. `INTEGER` Paisa (`BdtPaisaType`):**
   - *Rejected `NUMERIC`:* SQLite silently coerces `NUMERIC` to IEEE-754 `float` in query/driver paths, violating Iron Law #3.
   - *Rejected `TEXT`:* Prevents exact SQL range comparisons and aggregations without casting.
   - *Selected `INTEGER` Paisa:* Exact `Decimal` in Python, exact SQL comparisons in SQLite, zero `float`.
2. **Client-Supplied Risk Flags vs. Server-Side History Lookup:**
   - *Rejected client flags:* Easily spoofed by callers and untestable against real transaction history.
   - *Selected server-side lookup + `AccountHistoryContext`:* Authoritative, tamper-resistant, and keeps `app/engine/` pure.
3. **Auto-Creating `AnalystCase` on `REVIEW`/`BLOCK` vs. Manual Creation:**
   - *Rejected auto-creation:* Creates noisy empty cases and blurs triage ownership.
   - *Selected manual creation:* Analysts open cases from `Risk Verdict Detail`, while `Risk Queue` highlights untriaged `REVIEW` and open `BLOCK` items.
4. **`python-jose` / `cryptography` vs. Pure-Python `PyJWT` (HS256):**
   - *Rejected `cryptography` / `python-jose`:* Unnecessary native/OpenSSL wheel risk on Python 3.15 Windows; `PyJWT` handles `HS256` in pure Python.

---

## Key Decisions & Staging for Next Steps

### 1. Locked `HEURISTIC_RULES_V1` Specification (Draft Target for Formal Design)
Score is `min(100, sum(triggered_weights))`. Decision is computed separately: `0–39` = `APPROVE`, `40–74` = `REVIEW`, `75–100` = `BLOCK`.

| Rule Code | Condition (`Decimal` / `Asia/Dhaka`) | Weight | Notes |
| :--- | :--- | :---: | :--- |
| `AMT_MODERATE` | `25,000.00 <= amount <= 49,999.99` | +15 | Mutually exclusive amount tier |
| `AMT_ELEVATED` | `50,000.00 <= amount <= 99,999.99` | +28 | Mutually exclusive amount tier |
| `AMT_HIGH` | `amount >= 100,000.00` | +42 | Mutually exclusive amount tier |
| `STRUCTURING_BAND` | `24,000.00–24,999.99` OR `48,000.00–49,999.99` OR `95,000.00–99,999.99` | +18 | Threshold-avoidance signal (stacks with tier if applicable) |
| `ROUND_AMOUNT` | `amount >= 20,000.00` AND `amount % 10,000.00 == 0` | +10 | Exact 10k BDT multiple |
| `OFF_HOURS_DHAKA` | `02:00:00 <= local_time < 05:00:00` (`Asia/Dhaka`) | +20 | Never standalone block (`20 < 40`, stays `APPROVE`) |
| `VELOCITY_10M` | `recent_10m_tx_count >= 3` for `account_id` | +25 | Server-side 10-min sliding window |
| `NEW_DEVICE` | `prior_tx_count >= 1` AND `device_id` unseen for `account_id` | +15 | Cold-start guarded |
| `NEW_COUNTERPARTY` | `prior_tx_count >= 1` AND `counterparty_id` unseen for `account_id` | +12 | Cold-start guarded |

*Calibration check:* Off-hours alone = `20` (`APPROVE`). Moderate + Off-hours + New Device = `15 + 20 + 15 = 50` (`REVIEW`). High + Velocity + Off-hours = `42 + 25 + 20 = 87` (`BLOCK`).

### 2. Locked `AnalystCase` State & RBAC Matrix
- **Cardinality:** `Transaction 1 — 0..1 AnalystCase` (`UNIQUE(transaction_id)`, HTTP `409 Conflict` on duplicate).
- **States:** `OPEN`, `IN_REVIEW`, `RESOLVED_SAFE`, `RESOLVED_FRAUD`.
- **`Fraud Analyst`:** Evaluate transactions; view queues/details; open case on `REVIEW`/`BLOCK`; transition `OPEN -> IN_REVIEW`; run read-only AI Copilot; add `CaseNote`; resolve **`REVIEW`** cases (`RESOLVED_SAFE` / `RESOLVED_FRAUD`).
- **`Ops Lead`:** All `Fraud Analyst` permissions + resolve **`BLOCK`** cases (mandatory `resolution_rationale`) + open post-hoc audit case on **`APPROVE`** transactions (mandatory `escalation_reason`).
- **Immutability:** Case creation/resolution never alters `Transaction.risk_score`, `Transaction.decision`, or `Transaction.triggered_rules`.

### 3. Precision Sentinel 4-Screen Responsive Flutter Plan
- **Breakpoints:** `<600dp` (Android mobile: `NavigationBar`, single-column layout), `600–839dp` (compact `NavigationRail`), `>=840dp` (Windows/Web desktop: `NavigationRail` + split master-detail).
- **Screens:** (1) Risk Queue / Dashboard, (2) Transaction Evaluator, (3) Risk Verdict Detail, (4) Analyst Case Workspace.
- **Visual Guardrails:** Emerald (primary/`APPROVE`), Amber (`REVIEW`), Crimson (`BLOCK`), high-contrast neutral surfaces, tabular numerals for BDT amounts, zero neon-glass styling.

### 4. Immediate Next Step (Quest 2)
1. Run the Python 3.15 wheel probe (`py -3.15 -m venv backend/.venv`) to confirm `fastapi`, `sqlalchemy[asyncio]`, `aiosqlite`, `alembic`, `pyjwt`, `pytest`, `httpx`, and `tzdata` install cleanly.
2. Run `/egm-draft` (or author formal design spec in `docs/designs/`) to lock exact API schemas, Alembic migration DDL, and Flutter MVVM contracts before scaffolding code.
