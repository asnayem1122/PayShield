# PayShield (Precision Sentinel) — Progress

## Current Phase
**PayShield v1 Campaign Complete (Quest 5B)** — All 3 drift items reconciled (`0 unresolved drift items`), `README.md` added, and all backend (`16 passed`) & frontend (`No issues found!`, `9 passed`) verification gates green.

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
- **Backend (`backend/`):** FastAPI + `HEURISTIC_RULES_V1` + SQLite (`BdtPaisaType`, WAL, `BEGIN IMMEDIATE`) + Alembic (`0001_initial_schema`) + 12 REST routes + RBAC + read-only Copilot (`llm` with `5.0s` timeout + `deterministic_fallback`). Verified: `16 passed`.
- **Frontend (`mobile/`):** Flutter 3.50 / Dart 3.14 MVVM (`ChangeNotifier` + `go_router` + `http`), zero-float `String amountBdt`, WCAG AA tokens (`#047857`, `#B45309`, `#DC2626`), responsive `<600dp` / `600–839dp` / `>=840dp` split master-detail with `account_id` search and split-pane case swap. Verified: `flutter analyze` (`No issues found!`), `flutter test` (`9 passed`), `flutter build web`.

## Completed Artifacts
- `README.md`, `.gitignore`, `GEMINI.md`, `PROGRESS.md`, `docs/concepts_brief.md`
- `docs/designs/01-risk-engine-and-api.md`, `02-data-and-analyst-case.md`, `03-precision-sentinel-ui.md`, `REVIEW_REPORT.md` (`resolved`), `2026-11-28_DRIFT_REPORT.md` (`0 unresolved drift items`)
- `backend/` (`pytest -v`: `16 passed`)
- `mobile/` (`flutter analyze`: `No issues found!`, `flutter test`: `9 passed`, `flutter build web`)

## Next Quest
None — PayShield v1 is released and pushed to `origin/main`.
