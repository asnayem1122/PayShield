# PayShield (Precision Sentinel) — Progress

## Current Phase
**Quest 2: Formal Design Specs (`docs/designs/`)** — Drafted and ready for user review before `/egm-review` (no app code scaffolded yet).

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
- **SQLite `Decimal` Storage:** `BdtPaisaType` (`INTEGER` paisa <-> `Decimal`) with `WAL` mode, `PRAGMA foreign_keys=ON`, and `BEGIN IMMEDIATE` on `evaluate`.
- **`AnalystCase` Lifecycle:** Strict `OPEN -> IN_REVIEW -> RESOLVED_SAFE | RESOLVED_FRAUD` (terminal); RBAC split between `FRAUD_ANALYST` and `OPS_LEAD`.
- **Responsive Flutter Target:** MVVM (`ChangeNotifier` + `go_router` + `http`) across `<600dp` mobile and `>=840dp` desktop/web with zero-float BDT formatting.

## Completed Artifacts
- `.gitignore`, `GEMINI.md`, `PROGRESS.md`, `docs/concepts_brief.md`
- `docs/designs/01-risk-engine-and-api.md`
- `docs/designs/02-data-and-analyst-case.md`
- `docs/designs/03-precision-sentinel-ui.md`

## Next Quest
Run `/egm-review` on `docs/designs/` to stress-test the three specs, then proceed to Quest 3 (Backend TDD & FastAPI scaffolding).
