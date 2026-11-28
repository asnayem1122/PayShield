# PayShield (Precision Sentinel) — Progress

## Current Phase
**Quest 0: Greenfield Init** — Repository hygiene, directory structure, and Iron Laws documentation only (no FastAPI or Flutter app code yet).

## Locked Iron Laws
1. **Deterministic Scoring Engine:** `HEURISTIC_RULES_V1` (0–100) is owned strictly by FastAPI — not an ML model unless explicitly specified in a later phase.
2. **Locked Decision Thresholds:** `0–39` `APPROVE`, `40–74` `REVIEW`, `75–100` `BLOCK` (`risk_score` and `decision` are separate fields).
3. **Exact BDT Monetary Math:** BDT monetary math strictly uses Python `Decimal` across the engine, API, and DB — zero `float`.
4. **Timezone & Off-Hours Signal:** Timezone is `Asia/Dhaka`; `02:00–05:00` is a weighted off-hours risk signal, never an automatic standalone block.
5. **Case Cardinality:** `Transaction 1 — 0..1 AnalystCase` (optional, maximum one case per transaction enforced at DB level).
6. **Precision Sentinel Flutter UI:** Emerald (primary/`APPROVE`), Amber (`REVIEW`), Crimson (`BLOCK`), strictly no neon-glass styling.

## Active Decisions
- Workspace initialized at `D:\Code\PayShield` (target remote: `https://github.com/asnayem1122/PayShield`).
- **Python Tooling Rule:** Never invoke bare `python` (blocked by Windows Store alias); always use `py -3.15` and later `backend/.venv/Scripts/python.exe`.
- Project-local rules recorded in `GEMINI.md` to enforce the 6 Iron Laws and prevent global web/neon styling from overriding Precision Sentinel.
- Placeholder directories created (`backend/`, `mobile/`, `docs/designs/`) awaiting Quest 1.

## Completed Artifacts
- `.gitignore` — Python, Flutter/Dart, `.env`, and OS/IDE exclusions.
- `PROGRESS.md` — Initialized Quest 0 tracking and Locked Iron Laws.
- `GEMINI.md` — Workspace-scoped rules enforcing PayShield's 6 Locked Iron Laws.
- Empty directories: `backend/`, `mobile/`, `docs/designs/`.

## Next Quest
Initialize Git & remote (`origin` -> `https://github.com/asnayem1122/PayShield`) if not yet linked, then proceed to Quest 1 (architecture/design specs in `docs/designs/` and backend/mobile scaffolding).
