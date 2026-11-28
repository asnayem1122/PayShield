# 03 — Precision Sentinel Flutter MVVM & UX Specification

* **Status:** Draft (Quest 2)
* **Author:** MD. Ahnaf Shahryar Nayem
* **Scope:** Flutter 3.50 / Dart 3.14 MVVM architecture, zero-float BDT formatting, Precision Sentinel Material 3 tokens, 4 core screens + Demo Login Gate, and responsive breakpoints.

---

## 1. Architecture & Zero-Float Frontend Rule

- **Pattern:** Official Flutter MVVM:
  - `lib/models/`: Immutable typed DTOs (`AuthSession`, `TransactionVerdict`, `TriggeredRule`, `AnalystCase`, `CaseNote`, `CopilotSummary`, `DashboardSummary`).
  - `lib/repositories/`: API clients over `package:http` with JWT bearer injection and structured `ApiException` parsing.
  - `lib/viewmodels/`: `ChangeNotifier` ViewModels (`AuthViewModel`, `QueueViewModel`, `EvaluatorViewModel`, `VerdictDetailViewModel`, `CaseWorkspaceViewModel`).
  - `lib/routing/`: `go_router` with `refreshListenable: authViewModel` redirect guard (unauthenticated -> `/login`).
- **Zero-Float BDT Rule:** Never parse or store BDT amounts in Dart `double`. Keep `amountBdt` as `String` (e.g., `"49000.00"`) or `int amountPaisa` and render with `FontFeature.tabularFigures()` for aligned financial columns.

---

## 2. Precision Sentinel Design System (No Neon-Glass)

Strictly **no** glassmorphism, backdrop blur cards, neon glows, or dark-cyberpunk gradients. High-contrast Material 3 neutral surfaces with semantic status tokens meeting WCAG AA (`>= 4.5:1` text contrast):

| Token | Hex | Usage |
| :--- | :--- | :--- |
| `surfaceCanvas` | `#F8FAFC` | App scaffold background |
| `surfaceCard` | `#FFFFFF` | Primary cards, master-detail panes |
| `borderSubtle` | `#E2E8F0` | 1px crisp card/table dividers |
| `inkPrimary` | `#0F172A` | Primary headings & tabular BDT figures |
| `inkSecondary` | `#475569` | Metadata, timestamps, rule descriptions |
| `emeraldPrimary` (`APPROVE`) | `#059669` | Primary brand accent, `APPROVE` badge (`#ECFDF5` bg, `#065F46` text) |
| `amberWarning` (`REVIEW`) | `#D97706` | `REVIEW` badge & untriaged alert (`#FFFBEB` bg, `#92400E` text) |
| `crimsonDanger` (`BLOCK`) | `#DC2626` | `BLOCK` badge & destructive actions (`#FEF2F2` bg, `#991B1B` text) |

---

## 3. Core Screens & Navigation

### 0. Demo Login Gate (`/login`)
- 1-click sign-in cards for **`Fraud Analyst`** and **`Ops Lead`** calling `POST /api/v1/auth/demo-login`.
- Displays active role badge (`FRAUD ANALYST` / `OPS LEAD`) in the persistent app bar / navigation rail with a 1-click role switch / logout action.

### 1. Risk Queue / Dashboard (`/queue`)
- **Top KPI Strip:** Total Evaluated, `APPROVE` (Emerald), `REVIEW` (Amber, with **Untriaged `REVIEW`** count badge), `BLOCK` (Crimson), Open Cases.
- **Exception-First Triage List:** Filter chips (`All`, `Untriaged REVIEW`, `REVIEW`, `BLOCK`, `APPROVE`) + account search. Shows `transaction_id`, `account_id`, tabular `BDT` amount, `Asia/Dhaka` timestamp, `risk_score`, `decision` badge, and `0..1` case status pill.

### 2. Transaction Evaluator (`/evaluate`)
- Form fields: `account_id`, `device_id`, `counterparty_id`, `amount` (validated `^\d+(\.\d{1,2})?$` > 0), `Asia/Dhaka` timestamp picker (defaults to current Dhaka time), and auto-generated/editable `idempotency_key`.
- **Quick Test Presets:** One-click fill buttons for seeded scenarios (e.g., *Off-Hours Alone (APPROVE)*, *Structuring + New Device (REVIEW)*, *High Amount + Velocity (BLOCK)*).
- On submit, navigates directly to `/transactions/:id`.

### 3. Risk Verdict Detail (`/transactions/:id`)
- **Separated Verdict Header:** Distinct numeric `risk_score` card (`0–100`) alongside the `decision` badge (`APPROVE` / `REVIEW` / `BLOCK`)—never merged into one label.
- **Evidence Breakdown:** Table of `triggered_rules` (`rule_code`, `+weight`, reason), `Asia/Dhaka` timestamp, and tabular BDT amount.
- **0..1 Case CTA:**
  - If case exists: `Open Case Workspace` button.
  - If no case exists: `Open AnalystCase` button (for `APPROVE`, enabled only for `OPS_LEAD` with mandatory `escalation_reason` dialog; disabled with tooltip for `FRAUD_ANALYST`).

### 4. Analyst Case Workspace (`/cases/:caseId`)
- **Guarded State Controls:** `OPEN` -> `Start Review (IN_REVIEW)` -> `Resolve Safe` / `Resolve Fraud` (with mandatory `resolution_rationale` modal; `BLOCK` and `APPROVE` resolution disabled for `FRAUD_ANALYST` with clear `Ops Lead Required` indicator).
- **Append-Only Notes Timeline:** Chronological `CaseNote` feed + composer.
- **Read-Only AI Copilot Card:** `EN` / `BN` toggle + `Generate Summary` button. Displays structured summary, verification checklist, a visible `Deterministic Fallback` or `LLM` source badge, and the read-only disclaimer.

---

## 4. Responsive Breakpoints & Accessibility

- **Mobile (`< 600dp`):** Bottom `NavigationBar` (`Queue`, `Evaluate`), single-column scrollable layouts, full-screen detail push routes.
- **Tablet (`600dp – 839dp`):** Compact `NavigationRail`, single-pane content with wider form/card constraints (`maxWidth: 720`).
- **Desktop / Web (`>= 840dp`):** Extended `NavigationRail` + split master-detail on Risk Queue (queue list on left, Verdict Detail / Case Workspace on right).
- **Accessibility (`flutter_a11y_agent`):** Minimum `48x48dp` touch targets, explicit `Semantics` labels on score gauges and status badges (never rely on color alone), and keyboard/focus traversal on desktop.
