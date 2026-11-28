# PayShield (Precision Sentinel) — Workspace Rules

These project-level rules apply to all work in `D:\Code\PayShield` and override any conflicting global styling or implementation defaults.

## Locked Iron Laws
1. **Deterministic Scoring Engine:** `HEURISTIC_RULES_V1` (0–100) is owned strictly by FastAPI — never replace with an ML model unless explicitly specified in a later phase.
2. **Locked Decision Thresholds:** `0–39` = `APPROVE`, `40–74` = `REVIEW`, `75–100` = `BLOCK`. Keep `risk_score` and `decision` as separate fields.
3. **Exact BDT Monetary Math:** All BDT monetary calculations and storage must strictly use Python `Decimal` across the scoring engine, API schemas/routes, and database layer — zero `float`.
4. **Timezone & Off-Hours Signal:** All transaction timestamps operate in `Asia/Dhaka`; the `02:00–05:00` window is a weighted off-hours risk signal, never an automatic standalone block.
5. **Case Cardinality:** Enforce `Transaction 1 — 0..1 AnalystCase` (optional, maximum one case per transaction enforced at the database level).
6. **Precision Sentinel Flutter UI:** Use Emerald (primary / `APPROVE`), Amber (`REVIEW`), and Crimson (`BLOCK`). Strictly **no neon-glass styling** (no glassmorphism, neon glows, or dark-cyberpunk gradients).

## Tooling Rules
- **Python Interpreter:** Never invoke bare `python` (blocked by the Windows Store App Execution Alias). Always use `py -3.15` (`C:\Users\asnay\AppData\Local\Python\pythoncore-3.15-64\python.exe`) and, once created, `backend/.venv/Scripts/python.exe`.

