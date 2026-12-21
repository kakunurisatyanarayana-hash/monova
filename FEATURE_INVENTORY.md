# Feature Inventory

Written for: the developer, to see what exists and how far each part is verified.
Status key: **Working** = built and tested by unit or live tests; **Built, not verified** = code exists, not tested with populated data; **Off** = built but disabled in the release; **Missing** = not built.

Scope of this audit: the Flutter app (`mobile/lib`) routes, the on-device stores, and the existing backend folders. Not every screen was exercised with real data. Live sweep covered all 76 routes with empty data only.

| Area | Feature | Status | Where |
|---|---|---|---|
| Money | Ledger: income and expenses, categories, monthly summary | Working (empty-data sweep); needs populated test | `lib/core/entry_store.dart`, `lib/features/money/` |
| Money | Money accounts and movements | Built, not verified | `lib/features/money/money_accounts_screen.dart` |
| Money | Credit cards and card rules | Built, not verified | `lib/core/card_*.dart` |
| Money | Loans and EMI schedule | Working (calculator tested); loan list needs populated test | `lib/core/finance_calc.dart`, `lib/features/loans/` |
| Money | Credit and receivables ledger | Built, not verified | `lib/core/credit_ledger.dart` |
| Money | Budget, goals, recurring items | Built, not verified | `lib/features/money/` |
| Property | Properties, rooms, tenants, stays | Built; rent payment fixed this session with tenant selection test | `lib/features/property/` |
| Property | Rent status and paid-up date | Working (tested) | `lib/core/rent_status.dart` |
| Property | Complaints and attention items | Built, not verified | `lib/core/complaints.dart`, `lib/core/attention.dart` |
| Property | Hostel publishing | Off in offline build | `lib/core/hostel_publish.dart` |
| Farm | Farm records, hierarchy, reports | Built; agri tests exist | `lib/core/agri/` |
| Groups | Local group expenses and balances | Built, not verified | `lib/core/groups_store.dart`, `lib/features/groups_local/` |
| Tools | Calculators (EMI, interest, percentage, tax, date) | Working (tested) | `lib/core/calculator_engine.dart`, `lib/core/income_tax.dart` |
| Vault | Documents and attachments | Built, not verified | `lib/features/vault/`, `lib/core/attachments.dart` |
| Bills | Bill scanner (device OCR) and parser | Built; parser tests exist | `lib/core/bill_*.dart` |
| Voice | On-device voice entry | Built, not verified on phone | `lib/features/voice/`, `lib/core/voice/` |
| Voice | Online voice help (Gemini) | Off | `kOnlineVoiceEnabled = false` in `lib/core/cloud.dart` |
| Security | PIN and biometric lock | Working (PIN hash moved off UI thread this session); device check pending | `lib/core/app_lock.dart` |
| Backup | Encrypted backup (AES-256-GCM) and restore | Working (codec tests exist) | `lib/core/backup_codec.dart` |
| Backup | Google Drive app-data backup | Built; Android device check pending | `lib/core/drive_backup.dart` |
| Accounts | Google account sign-in | Off (hidden card) | `lib/core/google_account.dart` |
| Accounts | Phone OTP login | Off in offline build; backend routes exist but are not deployed | `backend/` |
| Cloud | Customer-book sync to PostgreSQL | Built on server; not deployed; phone outbox not connected | `server/`, `lib/data/db/outbox_repository.dart` |
| Intelligence | Cash-flow forecast, what-if, expense outliers, due and collection watch | Working (12 unit tests); not yet on screens | `lib/core/intelligence/` |
| Intelligence | Daily "needs attention" on Home | Working (unit-tested): forecast shortfall, EMI dues, expense outliers now listed with property items | `lib/features/home/attention_card.dart`, `lib/core/intelligence/home_insights.dart` |
| Intelligence | Recommendations and anomaly explanations beyond Phase 1 | Missing | — |
| Intelligence | AI agents, approvals | Missing | — |
| Reconciliation | Cross-workspace reconciliation, shared transfers | Missing (no workspaces exist yet) | — |
| Reports | Monthly report, separate and consolidated | Monthly report built, not verified; consolidated missing | `lib/core/` report code |
| Smart input | Receipt scan, natural-language entry with confirmation | Partly (receipt scan and voice exist; no confirmation screen for mixed input) | `lib/core/bill_scanner.dart`, `lib/core/voice/` |
| Statements | Bank statement import | Missing | — |
