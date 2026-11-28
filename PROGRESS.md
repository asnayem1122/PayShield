# PayShield (Precision Sentinel) — Progress

## Current Phase
**Quest 4B: Precision Sentinel Flutter Frontend (`mobile/`)** — Implemented Flutter 3.50 / Dart 3.14 MVVM console (`ChangeNotifier` + `go_router` + `http`) with WCAG AA Precision Sentinel tokens, zero-float BDT formatting, Demo Login Gate, and all 4 core responsive screens; verified with `flutter analyze` and `flutter test` (not committed/pushed yet).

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
- **Backend (`backend/`):** Committed at `0603190`; Alembic `0001_initial_schema`, double-run `app.seed`, and `pytest` (`15 passed`) verified.
- **Frontend (`mobile/`):** Scaffolded for `android,windows,web` (`go_router`, `http`). Zero-float `String amountBdt` formatting, WCAG AA tokens (`#047857`, `#B45309`, `#DC2626`), `401` logout + role-switch ViewModel reset, and `<600dp` / `600–839dp` / `>=840dp` responsive layouts implemented and tested.

## Completed Artifacts
- `.gitignore`, `GEMINI.md`, `PROGRESS.md`, `docs/concepts_brief.md`
- `docs/designs/01-risk-engine-and-api.md`, `02-data-and-analyst-case.md`, `03-precision-sentinel-ui.md`, `REVIEW_REPORT.md`
- `backend/` (committed at `0603190`)
- `mobile/` (`lib/core/`, `lib/theme/`, `lib/models/`, `lib/repositories/`, `lib/viewmodels/`, `lib/widgets/`, `lib/screens/`, `lib/routing/`, `test/`)

## Next Quest
**Quest 5: End-to-End Integration & Commit/Push** — Run FastAPI + Flutter Web/Windows live integration verification, accessibility audit, and push `main` to `origin`.
