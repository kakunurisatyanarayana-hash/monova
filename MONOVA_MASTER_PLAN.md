# MONOVA Master Plan

Written for: the developer and product owner, to decide what to build next.

## Current position
- The shipped release (offline build, `ui-redesign-aurora`) is on-device only: no accounts, no server, no sync. Data lives in the phone's SQLite database and optional encrypted Drive backup.
- Cloud, Google account, OTP and online voice are built but switched off (`accountCardEnabled = false`, `kOnlineVoiceEnabled = false`, `MONOVA_SYNC_URL` empty).

## Phases

| Phase | Scope | Status |
|---|---|---|
| 0 | Audit: feature inventory and gap matrix | Partly done: `FEATURE_INVENTORY.md`, `IMPLEMENTATION_GAPS.md` |
| 1 | Deterministic intelligence core on device: cash-flow forecast, what-if simulation, expense outliers, due and collection watch. Pure Dart, no AI, no paid services | Done (not yet shown on screens) |
| 2 | Show Phase 1 insights on Home as "needs attention today", with a "why" line and a next step | Next |
| 3 | Per-account data split (guest vs signed-in), then cloud sync | Blocked on your decision: see `IMPLEMENTATION_GAPS.md` |
| 4 | Workspaces, consolidated view, double-count prevention for internal transfers | After Phase 3 |
| 5 | Smart input: receipts, statements, natural language with confirmation screen | After Phase 2; uses existing bill scanner and voice code |
| 6 | AI agents and approval workflow | Not started. Needs cost approval and a design review first |

## Ground rules (from the brief, applied)
- No payments, transfers or external commitments are executed by any agent without explicit user approval at that step.
- Deterministic rules come first. An AI model is used only where language understanding adds real value, with a budget set by the owner.
- Every insight says why it was raised and whether its numbers are verified or estimated (`lib/core/intelligence/insight.dart`).
- Nothing is invented: a balance, price or record is shown only if it is stored.

## Not yet decided (owner input needed)
1. Whether cloud sync is needed before or after the Play release.
2. Which store holds cloud data (Firestore on the free Spark plan is the practical option; PostgreSQL server is built but not deployed).
3. Whether AI calls are allowed, and the monthly budget if so.
