# Consolidated Goldfish Review Report (`Mode: REVIEW`)

**Status:** `resolved` (All 18 findings resolved across Specs 1, 2, and 3)
**Targets:**
- `docs/designs/01-risk-engine-and-api.md`
- `docs/designs/02-data-and-analyst-case.md`
- `docs/designs/03-precision-sentinel-ui.md`

**Baselines Enforced:** `GEMINI.md` (6 Locked Iron Laws + `py -3.15` rule), `docs/concepts_brief.md`
**Lenses Applied:** `egm-zoom-out`, `egm-comprehension`, `egm-design`, `egm-codebase-details`, `egm-implementation-readiness` + 4 explicit stress tests.

## Executive Summary
- **Critical:** 3 -> **3 Resolved**
- **High:** 8 -> **8 Resolved**
- **Medium:** 7 -> **7 Resolved**

---

## 1. `docs/designs/01-risk-engine-and-api.md`

1. **[Critical] 11 of 12 REST Endpoints Lack Request/Response DTO Schemas — RESOLVED**
   - Added complete JSON request/response DTOs for all 12 endpoints, `triggered_rules` item shape (`{"code", "weight", "reason"}`), pagination envelope (`{"items", "total", "limit", "offset"}`), and `dashboard/summary` keys in `01-risk-engine-and-api.md` Section 5.
2. **[High] Missing `401` / `404` Contracts & FastAPI Default `422` Envelope Mismatch — RESOLVED**
   - Mandated global FastAPI exception handlers for `RequestValidationError`, `HTTPException`, and domain errors returning `{"error": {"code", "message", "details"}}`, and enumerated `401` (`UNAUTHORIZED`, `TOKEN_EXPIRED`) and `404` (`TRANSACTION_NOT_FOUND`, `CASE_NOT_FOUND`) in Section 4.
3. **[High] Unspecified `PAYSHIELD_DEMO_MODE` Default & JWT Algorithm Pinning — RESOLVED**
   - Locked `PAYSHIELD_DEMO_MODE` default to `"false"` and mandated `jwt.decode(token, secret, algorithms=["HS256"])` in Section 4.
4. **[High] Canonical `request_hash` Serialization Precision — RESOLVED**
   - Pinned `json.dumps(canonical_payload, sort_keys=True, separators=(",", ":"))` with `tx_timestamp_utc` formatted as `YYYY-MM-DDTHH:MM:SS.ffffffZ` and `amount_bdt` quantized to 2dp in Section 3.
5. **[Medium] `GET /api/v1/transactions` Query Semantics & Sort Order Unspecified — RESOLVED**
   - Defined `untriaged_only` (`decision == 'REVIEW' AND no linked AnalystCase`), `limit` (`default=50`, `max=200`), `offset` (`default=0`), and sort `ORDER BY created_at_utc DESC, id DESC` in Section 5.2.
6. **[Medium] `CopilotService` Config, Timeout & Bengali Fallback Contract Incomplete — RESOLVED**
   - Pinned `PAYSHIELD_COPILOT_API_KEY`, `PAYSHIELD_COPILOT_TIMEOUT_SECONDS=5.0`, `Literal["en", "bn"]`, and localized `"bn"` deterministic fallback output in Section 5.4.

---

## 2. `docs/designs/02-data-and-analyst-case.md`

7. **[Critical] Seed Dataset Mathematical & Temporal Contradictions — RESOLVED**
   - Replaced startup-relative seeds with 9 fixed-historical-timestamp seed transactions (`seed-tx-001`..`seed-tx-009`, `2026-11-19` to `2026-11-20` `+06:00`) + 1 `IN_REVIEW` `AnalystCase` + 1 `CaseNote`, with every score verified against `HEURISTIC_RULES_V1` in Section 5.
8. **[High] SQLAlchemy 2.1 + `aiosqlite` `BEGIN IMMEDIATE` Transaction Conflict — RESOLVED**
   - Added the official `dbapi_connection.isolation_level = None` + `PRAGMA` `"connect"` listener and `conn.exec_driver_sql("BEGIN IMMEDIATE")` `"begin"` listener on `engine.sync_engine` in Section 3.
9. **[High] `@pytest.mark.anyio` Fails Without `anyio_backend` Pinning — RESOLVED**
   - Pinned `@pytest.fixture def anyio_backend(): return "asyncio"` in `backend/tests/conftest.py` in Section 1.
10. **[Medium] `BdtPaisaType` Edge-Case Validation — RESOLVED**
    - Hardened `process_bind_param` to handle `None`, reject non-`Decimal` and non-finite values, and validate `exponent >= -2` before multiplying by `100` in Section 2.1.
11. **[Medium] `TEXT` Timestamp Normalization & Exhaustive State Transition Guards — RESOLVED**
    - Mandated fixed-width `YYYY-MM-DDTHH:MM:SS.ffffffZ` for `*_utc` columns (Section 2.2) and explicit `409 INVALID_CASE_TRANSITION` for any transition outside `{OPEN -> IN_REVIEW, IN_REVIEW -> RESOLVED_SAFE, IN_REVIEW -> RESOLVED_FRAUD}` (Section 4.1).

---

## 3. `docs/designs/03-precision-sentinel-ui.md`

12. **[Critical] WCAG AA Contrast Failures on `emeraldPrimary` (`#059669`) and `amberWarning` (`#D97706`) — RESOLVED**
    - Upgraded text/button-fill tokens to `#047857` (5.22:1 / 4.99:1) and `#B45309` (5.00:1 / 4.78:1), restricted `#059669`/`#D97706` to `>= 3:1` borders/icons only, and preserved passing badge pairs in Section 2.
13. **[High] Quick Test Presets Can Trigger `422 FUTURE_TIMESTAMP_EXCEEDED` — RESOLVED**
    - Updated Off-Hours preset to pick the most recent past `03:15:00+06:00` and mandated explicit `+06:00` or `Z` formatting on all outgoing `tx_timestamp` strings in Section 3.2.
14. **[High] `go_router` Split Master-Detail vs. Mobile Push Route Mapping Underspecified — RESOLVED**
    - Pinned `StatefulShellRoute.indexedStack` route table (`/login`, `/queue`, `/evaluate`, `/transactions/:id`, `/cases/:caseId`) across `< 840dp` and `>= 840dp` in Section 3.1.
15. **[Medium] Missing `401` Expiry Redirect & Role-Switch ViewModel Reset — RESOLVED**
    - Added `401` interceptor -> `authViewModel.logout()` and full cached ViewModel reset on role switch in Section 1.
16. **[Medium] Ambiguous Dart BDT Representation (`String` vs `int amountPaisa`) — RESOLVED**
    - Standardized Dart DTOs on `String amountBdt` with pure string/int comma formatting in Section 1.

---

## 4. Cross-Spec Contract Parity

17. **[High] Field Name Drift Across Specs 1, 2, and 3 — RESOLVED**
    - Locked canonical JSON field dictionary (`amount_bdt`, `tx_timestamp`, `tx_timestamp_utc`, `tx_timestamp_dhaka`, `created_at_utc`, `opened_by_sub`, `resolved_by_sub`, `author_sub`) across Specs 1, 2, and 3.
18. **[Medium] `GET /api/v1/transactions` Must Embed `0..1` Case Summary — RESOLVED**
    - Added `analyst_case: { "id", "status", "opened_by_sub", "created_at_utc" } | null` via `selectinload` to `GET /api/v1/transactions` and `GET /api/v1/transactions/{id}` in Spec 1 and Spec 3.
