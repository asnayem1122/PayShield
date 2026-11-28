# 03 — Precision Sentinel Flutter MVVM & UX Specification

* **Status:** Resolved & Ready for Implementation (Quest 2)
* **Author:** MD. Ahnaf Shahryar Nayem
* **Scope:** Flutter 3.50 / Dart 3.14 MVVM architecture, zero-float BDT formatting, WCAG AA Precision Sentinel tokens, `go_router` responsive layout, and 4 core screens + Demo Login Gate.

---

## 1. Architecture & Zero-Float Frontend Rule

- **Pattern:** Official Flutter MVVM:
  - `lib/models/`: Immutable typed DTOs (`AuthSession`, `TransactionVerdict`, `TriggeredRule`, `AnalystCaseSummary`, `AnalystCaseDetail`, `CaseNote`, `CopilotSummary`, `DashboardSummary`) matching Spec 1's canonical JSON keys (`amount_bdt`, `tx_timestamp_dhaka`, `tx_timestamp_utc`, `created_at_utc`, `opened_by_sub`, `resolved_by_sub`, `author_sub`, `analyst_case`).
  - `lib/repositories/`: API clients over `package:http` with JWT bearer injection, structured `ApiException` parsing (`{"error": {"code", "message", "details"}}`), and a **`401` interceptor** that immediately calls `authViewModel.logout()` (triggering `go_router` redirect to `/login`).
  - `lib/viewmodels/`: `ChangeNotifier` ViewModels (`AuthViewModel`, `QueueViewModel`, `EvaluatorViewModel`, `VerdictDetailViewModel`, `CaseWorkspaceViewModel`). Role switching or logout **must** clear/reset all cached data in `QueueViewModel`, `VerdictDetailViewModel`, and `CaseWorkspaceViewModel`.
- **Zero-Float BDT Rule:** Standardize all Dart DTOs on `String amountBdt` (matching Spec 1's 2-decimal-place string, e.g., `"49000.00"`). Never call `double.parse` on BDT amounts; format commas via pure string/integer splitting and render with `FontFeature.tabularFigures()`.

---

## 2. Precision Sentinel Design System (WCAG AA & Zero Neon-Glass)

Strictly **no** glassmorphism, backdrop blur cards, neon glows, or dark-cyberpunk gradients. High-contrast Material 3 neutral surfaces with WCAG AA verified contrast ratios:

| Token | Hex | Contrast / Usage |
| :--- | :--- | :--- |
| `surfaceCanvas` | `#F8FAFC` | App scaffold background |
| `surfaceCard` | `#FFFFFF` | Primary cards, master-detail panes |
| `borderSubtle` | `#E2E8F0` | 1px crisp card/table dividers |
| `inkPrimary` | `#0F172A` | Primary headings & tabular BDT figures |
| `inkSecondary` | `#475569` | Metadata, timestamps, rule descriptions |
| `emeraldPrimary` (`APPROVE` text/fill) | `#047857` | **5.22:1** on `#FFFFFF`, **4.99:1** on `#F8FAFC`, **5.48:1** with white text (`FilledButton`) |
| `emeraldAccent` (borders/icons only) | `#059669` | `>= 3:1` non-text borders/icons only (never body text or white-text button fill) |
| `emeraldBadge` | `#ECFDF5` / `#065F46` | **7.35:1** (`APPROVE` badge bg/text) |
| `amberTextFill` (`REVIEW` text/fill) | `#B45309` | **5.00:1** on `#FFFFFF`, **4.78:1** on `#F8FAFC`, **5.02:1** with white text |
| `amberAccent` (borders/icons only) | `#D97706` | `>= 3:1` non-text borders/icons only |
| `amberBadge` | `#FFFBEB` / `#92400E` | **6.87:1** (`REVIEW` badge bg/text) |
| `crimsonDanger` (`BLOCK` text/fill) | `#DC2626` | **4.83:1** on `#FFFFFF`, **4.62:1** on `#F8FAFC` |
| `crimsonBadge` | `#FEF2F2` / `#991B1B` | **7.68:1** (`BLOCK` badge bg/text) |

---

## 3. Core Screens & Responsive `go_router` Navigation

### 3.1 `go_router` Route Table (`StatefulShellRoute.indexedStack`)
- `/login` — Demo Login Gate (unauthenticated redirect target).
- Shell Tab 0 (`/queue`): Risk Queue / Dashboard.
  - `< 840dp`: Pushing `/transactions/:id` or `/cases/:caseId` opens a full-screen detail route.
  - `>= 840dp`: Selecting a row or navigating to `/transactions/:id` or `/cases/:caseId` renders the detail/case view in the right-hand master-detail pane without losing queue scroll/filter state.
- Shell Tab 1 (`/evaluate`): Transaction Evaluator.

### 3.2 Screen Details
0. **Demo Login Gate (`/login`):** 1-click `Fraud Analyst` (`FRAUD_ANALYST`) and `Ops Lead` (`OPS_LEAD`) sign-in cards calling `POST /api/v1/auth/demo-login`, with persistent role badge and 1-click role switch/logout.
1. **Risk Queue / Dashboard (`/queue`):** KPI strip (`total_transactions`, `approve_count`, `review_count`, `untriaged_review_count`, `block_count`, `open_cases_count`), filter chips (`All`, `Untriaged REVIEW`, `REVIEW`, `BLOCK`, `APPROVE`), `account_id` search, and embedded `analyst_case` status pills.
2. **Transaction Evaluator (`/evaluate`):** Validates `amount_bdt` against `^\d+(\.\d{1,2})?$` (`> 0`), `Asia/Dhaka` timestamp picker always serialized with explicit `+06:00` or `Z` offset (never bare `DateTime.toIso8601String()`), and auto-generated `idempotency_key`.
   - **Quick Test Presets:** Off-Hours preset dynamically picks the most recent past `03:15:00+06:00` (yesterday if current Dhaka time `< 03:15`, today otherwise) so it never triggers `422 FUTURE_TIMESTAMP_EXCEEDED`.
3. **Risk Verdict Detail (`/transactions/:id`):** Separated numeric `risk_score` (`0–100`) card vs. `decision` badge (`APPROVE` / `REVIEW` / `BLOCK`), tabular `amount_bdt`, `tx_timestamp_dhaka`, `triggered_rules` weight table, and RBAC-guarded `Open AnalystCase` / `View Case Workspace` CTA.
4. **Analyst Case Workspace (`/cases/:caseId`):** Guarded `OPEN -> IN_REVIEW -> RESOLVED_SAFE | RESOLVED_FRAUD` controls (`BLOCK` / `APPROVE` resolution disabled for `FRAUD_ANALYST` with `Ops Lead Required` indicator), append-only `notes` timeline, and read-only AI Copilot `EN`/`BN` card displaying `source` (`LLM` vs `Deterministic Fallback`) and disclaimer.

---

## 4. Breakpoints & Accessibility (`flutter_a11y_agent`)

- **Mobile (`< 600dp`):** Bottom `NavigationBar` (`Queue`, `Evaluate`), single-column scrollable layout, full-screen detail push routes.
- **Tablet (`600dp – 839dp`):** Compact `NavigationRail`, single-pane content (`maxWidth: 720`), full-screen detail push routes.
- **Desktop / Web (`>= 840dp`):** Extended `NavigationRail` + split master-detail pane.
- **Accessibility:** Minimum `48x48dp` touch targets, explicit `Semantics` labels on score gauges and status badges (never color alone), and keyboard/focus traversal on desktop.
