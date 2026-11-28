# Spec-vs-Code Drift Report (`2026-11-28`)

**Status:** `0 unresolved drift items` (All 3 Quest 5A findings reconciled and verified).

## `01-risk-engine-and-api.md`
- **[Resolved] `backend/app/services/copilot.py`:** `generate_copilot_summary` now returns `deterministic_fallback` immediately when `PAYSHIELD_COPILOT_API_KEY` is unset/blank, and otherwise attempts an async `httpx.AsyncClient(timeout=settings.copilot_timeout_seconds)` call returning `source="llm"` on valid JSON or falling back cleanly to `deterministic_fallback` on any timeout/HTTP/parse error. Verified via mocked `pytest` tests.
- No drift detected.

## `02-data-and-analyst-case.md`
- No drift detected.

## `03-precision-sentinel-ui.md`
- **[Resolved] `mobile/lib/screens/queue_screen.dart`:** Added accessible `Filter by Account ID` `TextField` with clear button wired to `QueueViewModel.setAccountQuery`.
- **[Resolved] `mobile/lib/screens/queue_screen.dart` & `mobile/lib/routing/app_router.dart`:** On `>= 840dp`, opening or viewing an `AnalystCase` swaps the right-hand split pane to `CaseWorkspaceScreen` with a `Back to Verdict` action, while `< 840dp` continues to push `/cases/:caseId`. Verified via desktop `1200x800` widget test.

## Locked Iron Laws Parity Check
- `HEURISTIC_RULES_V1` purity & 9 rule weights (`0–100` cap, separate `risk_score` vs `decision`): **Verified — Zero drift.**
- Zero `float` / `double` for BDT across `backend/` and `mobile/`: **Verified — Zero drift.**
- `Asia/Dhaka` `[02:00:00, 05:00:00)` weighted off-hours signal: **Verified — Zero drift.**
- `Transaction 1 — 0..1 AnalystCase` DB `UNIQUE` + strict state machine + RBAC: **Verified — Zero drift.**
- Precision Sentinel WCAG AA tokens & zero neon-glass styling: **Verified — Zero drift.**
- Canonical JSON field parity (`amount_bdt`, `tx_timestamp_*`, `*_sub`, `analyst_case`, `triggered_rules`): **Verified — Zero drift.**
