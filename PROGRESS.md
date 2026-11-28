# PayShield (Precision Sentinel) — Progress

## Current Phase
**Quest 1: Multi-Lens Brainstorm (`docs/concepts_brief.md`)** — Completed. Anchored hypothesis stress-tested across all 7 Goldfish lenses (`egm-brainstorm`); no app code scaffolded yet.

## Locked Iron Laws
1. **Deterministic Scoring Engine:** `HEURISTIC_RULES_V1` (0–100) is owned strictly by FastAPI — not an ML model unless explicitly specified in a later phase.
2. **Locked Decision Thresholds:** `0–39` `APPROVE`, `40–74` `REVIEW`, `75–100` `BLOCK` (`risk_score` and `decision` are separate fields).
3. **Exact BDT Monetary Math:** BDT monetary math strictly uses Python `Decimal` across the engine, API, and DB — zero `float`.
4. **Timezone & Off-Hours Signal:** Timezone is `Asia/Dhaka`; `02:00–05:00` is a weighted off-hours risk signal, never an automatic standalone block.
5. **Case Cardinality:** `Transaction 1 — 0..1 AnalystCase` (optional, maximum one case per transaction enforced at DB level).
6. **Precision Sentinel Flutter UI:** Emerald (primary/`APPROVE`), Amber (`REVIEW`), Crimson (`BLOCK`), strictly no neon-glass styling.

## Active Decisions
- Workspace initialized at `D:\Code\PayShield` (remote: `https://github.com/asnayem1122/PayShield.git`).
- **Python Tooling Rule:** Never invoke bare `python` (blocked by Windows Store alias); always use `py -3.15` and later `backend/.venv/Scripts/python.exe`.
- **SQLite `Decimal` Storage:** Use `INTEGER` paisa (`amount * 100`) via a custom SQLAlchemy `TypeDecorator` (`BdtPaisaType`) and serialize BDT as 2-dp strings in JSON DTOs.
- **Authoritative Server-Side Signals:** Velocity (`10m` window), `NEW_DEVICE`, and `NEW_COUNTERPARTY` (with cold-start guard `prior_tx_count >= 1`) are computed server-side via `AccountHistoryContext`, never from client-supplied flags.
- **`AnalystCase` RBAC:** Manual case creation only (`UNIQUE(transaction_id)` -> `409 Conflict`). `Fraud Analyst` resolves `REVIEW`; `Ops Lead` additionally resolves `BLOCK` (mandatory rationale) and opens post-hoc `APPROVE` audit cases (mandatory escalation reason).
- **Demo Auth & AI Guardrail:** Real `HS256` JWT via `POST /api/v1/auth/demo-login` (pure-Python `PyJWT`); read-only AI Copilot (EN/BN) with deterministic local template fallback.
- **Responsive Flutter Target:** MVVM (`ChangeNotifier` + `go_router` + `http`) across `<600dp` mobile and `>=840dp` desktop/web.

## Completed Artifacts
- `.gitignore` — Python, Flutter/Dart, `.env`, and OS/IDE exclusions.
- `GEMINI.md` — Workspace-scoped rules enforcing PayShield's 6 Locked Iron Laws and Python tooling rule.
- `PROGRESS.md` — Updated through Quest 1.
- `docs/concepts_brief.md` — Multi-lens Goldfish brainstorm brief locking `HEURISTIC_RULES_V1`, `AnalystCase` RBAC, Python 3.15 risk mitigations, and Precision Sentinel 4-screen UX.
- Empty directories: `backend/`, `mobile/`, `docs/designs/`.

## Next Quest
**Quest 2: Formal Design & Python 3.15 Dependency Probe** — Verify `py -3.15` wheel compatibility in `backend/.venv`, then formalize API contracts, DB schema, and UI tokens in `docs/designs/` (e.g., via `/egm-draft`) before scaffolding `backend/` and `mobile/`.
