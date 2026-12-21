# Implementation Gaps

Written for: the developer, to choose the next work item. Each gap lists what blocks it.

| # | Brief item | Gap | Blocker | Next step |
|---|---|---|---|---|
| 1 | Data isolation and privacy between guest and signed-in users | Local DB and stores have no owner field; logout keeps local data | Design decision: per-install guest, per-account stores | Owner decision, then split (1 DB, 41 LocalStore users, 13 prefs stores, 11 secure-storage stores) |
| 2 | Cross-workspace reconciliation and no double-counting | No workspaces exist | Phase 3 and 4 | Define workspace model after sync decision |
| 3 | Commercial credit and collections | Credit ledger exists; overdue collection shown via watch only for receivables with dates | Receivables without dates are not raised | Add date check in review |
| 4 | Vendor invoices and settlements | Not audited in this pass | — | Audit in Phase 2 |
| 5 | Agricultural profitability | Farm records and reports exist; profitability not verified with data | Populated-data test | Add test data run |
| 6 | Labour attendance, wages, advances | Not audited in this pass | — | Audit in Phase 2 |
| 7 | Consolidated reports | Missing | Workspaces | After Phase 4 |
| 8 | Daily "needs attention" experience | Insights (forecast, dues, outliers) now on Home; no screen yet for "what changed" or "what money is available" | Phase 2 partly done | Add the other daily sections |
| 9 | Expected receipts in forecast | Forecast accepts unverified receipts; no screen supplies them yet | Phase 2 data | Mark as unverified when shown |
| 10 | Spending estimate includes loan repayments | Resolved in Phase 2: `Loan repayment` entries are excluded from the daily spending estimate, because EMIs are scheduled separately | — | Revisit when open (non-EMI) loans get schedules |
| 11 | AI agents, recommendations, approvals | Not built | Cost approval, design review | Owner decision |
| 12 | Bank statement import | Not built | Format decision per bank | Later phase |
| 13 | Notifications for recurring obligations | Reminders exist for purchases and birthdays; not forecast-based | Phase 2 | Use `DueWatch` output |
| 14 | Accessibility and multilingual readiness of new text | New insight strings are English only | Translation review | Add to i18n files after wording settles |
