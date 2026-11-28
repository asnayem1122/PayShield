# PayShield (Precision Sentinel) — Progress

## Current Phase
**Quest 4A: Backend Implementation & Verification (`backend/`)** — FastAPI, `HEURISTIC_RULES_V1`, SQLAlchemy 2.1 + `aiosqlite` (`BdtPaisaType` + `BEGIN IMMEDIATE`), Alembic (`0001_initial_schema`), all 12 REST endpoints, RBAC, idempotent seed, and `pytest` suite implemented and verified (no `mobile/` code yet).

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
- **Python 3.15 Binary Wheels Verified:** Installed `--only-binary=:all:` from `backend/requirements.txt` (`fastapi==0.165.0`, `uvicorn==0.54.0`, `pydantic==2.14.4`, `SQLAlchemy==2.1.9`, `aiosqlite==0.22.1`, `alembic==1.20.1`, `greenlet==3.5.6`, `PyJWT==2.15.1`, `tzdata==2026.6`, `pytest==9.2.0`, `httpx==0.29.0`, `anyio==4.16.0`).
- **Backend Verification:** `alembic upgrade head` (`0001_initial_schema`), double-run `app.seed` idempotency (`0, 20, 0, 53, 55, 20, 20, 20, 100`), and `pytest -v` all verified.

## Completed Artifacts
- `.gitignore`, `GEMINI.md`, `PROGRESS.md`, `docs/concepts_brief.md`
- `docs/designs/01-risk-engine-and-api.md`, `02-data-and-analyst-case.md`, `03-precision-sentinel-ui.md`, `REVIEW_REPORT.md`
- `backend/requirements.txt`, `backend/.env.example`, `backend/alembic.ini`, `backend/alembic/`
- `backend/app/` (core, engine, db, schemas, services, api/v1, main, seed)
- `backend/tests/` (`conftest.py`, `test_engine_v1.py`, `test_api_and_rbac.py`, `test_seed_and_copilot.py`)

## Next Quest
**Quest 4B: Precision Sentinel Flutter Frontend (`mobile/`)** — Scaffold Flutter 3.50 / Dart 3.14 MVVM console against `docs/designs/03-precision-sentinel-ui.md` and verify with `flutter analyze`, `flutter test`, and `flutter_a11y_agent`.
