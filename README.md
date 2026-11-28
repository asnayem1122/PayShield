# PayShield (Precision Sentinel)

An internal financial operations and transaction fraud-triage console built with **FastAPI** (Python 3.15, async SQLAlchemy 2.0, SQLite) and **Flutter 3.50 / Dart 3.14** (MVVM + `go_router`).

> `HEURISTIC_RULES_V1` is a deterministic, rule-based scoring engine (not an ML model). The optional AI Copilot is strictly read-only with a deterministic local EN/BN template fallback and never computes BDT math or alters `risk_score` or `decision`.

---

## Architecture & Locked Invariants

1. **Deterministic Scoring Engine (`HEURISTIC_RULES_V1`, `0–100`):** Owned strictly by FastAPI (`backend/app/engine/rules_v1.py`), implementing 9 explainable rules with `min(100, sum)` capping and server-side history lookup (`VELOCITY_10M`, cold-start guarded `NEW_DEVICE` & `NEW_COUNTERPARTY`).
2. **Separated Score vs. Decision Thresholds:** `0–39` = `APPROVE`, `40–74` = `REVIEW`, `75–100` = `BLOCK` (`risk_score` and `decision` are separate fields).
3. **Exact BDT Monetary Math (Zero `float` / `double`):** Python `Decimal` in the engine and Pydantic schemas (`amount_bdt` 2-dp JSON strings), `BdtPaisaType` (`INTEGER` paisa) in SQLite, and pure string/integer formatting with `FontFeature.tabularFigures()` in Flutter.
4. **Timezone & Off-Hours Signal:** All timestamps normalize to `Asia/Dhaka` (`UTC+06:00`, `tzdata` pinned); `[02:00:00, 05:00:00)` (`OFF_HOURS_DHAKA`, `+20`) is a weighted signal, never a standalone block.
5. **Case Cardinality & RBAC:** `Transaction 1 — 0..1 AnalystCase` enforced at the DB level (`UNIQUE(transaction_id)` -> `409 Conflict`). Strict transitions `OPEN -> IN_REVIEW -> RESOLVED_SAFE | RESOLVED_FRAUD` with `FRAUD_ANALYST` vs. `OPS_LEAD` permissions.
6. **Precision Sentinel UI:** Material 3 high-contrast neutral surfaces with WCAG AA tokens (`#047857` Emerald, `#B45309` Amber, `#DC2626` Crimson) and zero neon-glass styling.

---

## Local Setup & Run Commands

### Backend (Windows `py -3.15` / `backend/.venv`)
> Never invoke bare `python` on Windows if the Store alias is active; always use `py -3.15` or `backend/.venv/Scripts/python.exe`.

```powershell
cd backend
py -3.15 -m venv .venv
.\.venv\Scripts\python.exe -m pip install --only-binary=:all: -r requirements.txt

# Configure local dev environment (set PAYSHIELD_DEMO_MODE=true for demo-login)
copy .env.example .env

# Run Alembic migrations & idempotent demo seed (9 historical BDT transactions + 1 IN_REVIEW case)
.\.venv\Scripts\alembic.exe upgrade head
.\.venv\Scripts\python.exe -m app.seed

# Start FastAPI
$env:PAYSHIELD_DEMO_MODE="true"
.\.venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8000

# Run backend tests
.\.venv\Scripts\python.exe -m pytest -v
```

### Frontend (`mobile/` — Flutter 3.50 / Dart 3.14)
```powershell
cd mobile
flutter pub get
flutter analyze
flutter test

# Run on Web / Windows (default http://127.0.0.1:8000) or Android emulator (http://10.0.2.2:8000)
flutter run -d chrome --dart-define=PAYSHIELD_API_BASE_URL=http://127.0.0.1:8000
```

---

## Specifications & Verification
- **Design Specs:** [01-risk-engine-and-api.md](docs/designs/01-risk-engine-and-api.md), [02-data-and-analyst-case.md](docs/designs/02-data-and-analyst-case.md), [03-precision-sentinel-ui.md](docs/designs/03-precision-sentinel-ui.md)
- **Audit & Drift:** [REVIEW_REPORT.md](docs/designs/REVIEW_REPORT.md) (`resolved`), [2026-11-28_DRIFT_REPORT.md](docs/designs/2026-11-28_DRIFT_REPORT.md) (`0 unresolved drift items`)
- **Verified Suites:** Backend `pytest -v` (`16 passed`), Frontend `flutter analyze` (`No issues found!`) and `flutter test` (`9 passed`), plus `flutter build web`.
