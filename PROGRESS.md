# PayShield (Precision Sentinel) — Progress

## Current Phase
**Quest 2: Formal Design Specs (`docs/designs/`) — Goldfish Review Resolved** — All 18 findings (3 Critical, 8 High, 7 Medium) from `docs/designs/REVIEW_REPORT.md` resolved across all three specs; ready for final verification pass and Quest 3 (Backend TDD & FastAPI scaffolding).

## Locked Iron Laws
1. **Deterministic Scoring Engine:** `HEURISTIC_RULES_V1` (0–100) is owned strictly by FastAPI — not an ML model unless explicitly specified in a later phase.
2. **Locked Decision Thresholds:** `0–39` `APPROVE`, `40–74` `REVIEW`, `75–100` `BLOCK` (`risk_score` and `decision` are separate fields).
3. **Exact BDT Monetary Math:** BDT monetary math strictly uses Python `Decimal` across the engine, API, and DB — zero `float`.
4. **Timezone & Off-Hours Signal:** Timezone is `Asia/Dhaka`; `02:00–05:00` is a weighted off-hours risk signal, never an automatic standalone block.
5. **Case Cardinality:** `Transaction 1 — 0..1 AnalystCase` (optional, maximum one case per transaction enforced at DB level).
6. **Precision Sentinel Flutter UI:** Emerald (primary/`APPROVE`), Amber (`REVIEW`), Crimson (`BLOCK`), strictly no neon-glass styling.

## Active Decisions
- Workspace initialized at `D:\Code\PayShield` (remote: `https://github.com/asnayem1122/PayShield.git`).
- **Python Tooling Rule:** Never invoke bare `python` (blocked by Windows Store alias); always use `py -3.15` and `backend/.venv/Scripts/python.exe`.
- **Python 3.15 Binary Wheels Verified:** `--only-binary=:all:` dry-run passed for `fastapi`, `uvicorn`, `SQLAlchemy`, `aiosqlite`, `alembic`, `greenlet`, `PyJWT`, `tzdata`, `pytest`, `httpx`, and `pydantic_core`.
- **Canonical API Dictionary:** `amount_bdt` (2-dp string), `tx_timestamp_utc` (`YYYY-MM-DDTHH:MM:SS.ffffffZ`), `tx_timestamp_dhaka` (`YYYY-MM-DDTHH:MM:SS+06:00`), `created_at_utc`, `opened_by_sub`/`resolved_by_sub`/`author_sub`, `analyst_case` summary embedded via `selectinload`, and unified `{"error": {"code", "message", "details"}}` envelope.
- **SQLite `Decimal` & Concurrency:** `BdtPaisaType` (`INTEGER` paisa <-> `Decimal`) with `isolation_level = None`, `WAL` + `PRAGMA foreign_keys=ON`, and `BEGIN IMMEDIATE` via `engine.sync_engine` listeners.
- **`AnalystCase` Lifecycle & Seed:** Strict `OPEN -> IN_REVIEW -> RESOLVED_SAFE | RESOLVED_FRAUD` (terminal); 9 fixed-timestamp historical seed rows (`seed-tx-001`..`seed-tx-009`) + 1 `IN_REVIEW` case.
- **Precision Sentinel WCAG AA UI:** `#047857` (Emerald-700) and `#B45309` (Amber-700) for text/button fills, `#DC2626` (Crimson), `StatefulShellRoute.indexedStack` responsive routing (`<840dp` push vs `>=840dp` split master-detail), and zero-float `String amountBdt` formatting.

## Completed Artifacts
- `.gitignore`, `GEMINI.md`, `PROGRESS.md`, `docs/concepts_brief.md`
- `docs/designs/01-risk-engine-and-api.md` (Resolved)
- `docs/designs/02-data-and-analyst-case.md` (Resolved)
- `docs/designs/03-precision-sentinel-ui.md` (Resolved)
- `docs/designs/REVIEW_REPORT.md` (`Status: resolved`)

## Next Quest
**Quest 3: Backend TDD & FastAPI Scaffolding** — Install verified Python 3.15 dependencies into `backend/.venv`, implement `app/engine/rules_v1.py` + boundary tests first, then DB/Alembic, REST API, RBAC, seed, and Copilot fallback.
