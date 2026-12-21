# Implementation Progress

Written for: the developer, to track each phase.

## Phase 0: Audit (partly done)
- Completed: `FEATURE_INVENTORY.md`, `IMPLEMENTATION_GAPS.md`, `MONOVA_MASTER_PLAN.md`.
- Not yet: full audit of vendor invoices, labour, and populated-data behaviour of each screen.

## Phase 1: Deterministic intelligence core (done)
**Completed**
- `lib/core/intelligence/insight.dart`: insight model with severity, why, verified flag, next step.
- `lib/core/intelligence/cash_flow_forecast.dart`: 30-day forecast, shortfall detection, what-if simulation, spending estimate.
- `lib/core/intelligence/anomaly_detector.dart`: category outlier detection.
- `lib/core/intelligence/due_watch.dart`: overdue and due-soon review.

**Modified files**: the four files above (new). No existing file changed in this phase.

**Tests**
- `test/core/intelligence/intelligence_test.dart`: 12 tests, all passing (`flutter test`).
- `flutter analyze lib/core/intelligence test/core/intelligence`: no issues.

**Outstanding**
- Not shown on any screen yet (Phase 2).
- Spending estimate includes loan repayments if they are recorded as expenses (see `IMPLEMENTATION_GAPS.md` item 10).
- English-only insight text.

**External dependencies**: none. No paid service, no network, no model call.

**Next tasks**
1. Confirm how loan repayments are categorised; exclude them from the spending estimate if needed.
2. Phase 2: feed insights into the Home attention list, with a Why line and a next-step action.

## Phase 2: Insights on Home (done, not device-tested)
**Completed**
- `lib/core/intelligence/home_insights.dart`: pure builder `buildHomeInsights` and loader `HomeInsights.load`. Inputs: entries, money accounts, EMI loans. Outputs insights sorted urgent, watch, info.
- Opening balance = bank, savings and cash accounts as recorded. Forecast runs only when the user has recorded at least one asset balance.
- Scheduled outflows = the next unpaid instalment of each EMI loan (verified).
- Daily spending estimate excludes `Loan repayment` entries (resolves the Phase 1 open question).
- `lib/features/home/attention_card.dart`: insights listed after complaints, before property and reminder items. Insight failures are isolated and cannot hide other items.
- Estimated insights show "(includes an estimate)" on the row.

**Modified files**
- `lib/features/home/attention_card.dart` (wiring, isolated try)
- `lib/core/intelligence/insight.dart`, `due_watch.dart`, `cash_flow_forecast.dart`, `anomaly_detector.dart`: optional `route` field
- New: `lib/core/intelligence/home_insights.dart`, `test/core/intelligence/home_insights_test.dart`

**Tests**
- `flutter test test/core/intelligence test/core/attention_test.dart`: 21 of 21 pass.
- `flutter analyze` on changed files: no errors. Remaining info-level notices are the existing deprecated `material.dart` import and existing braces style in that file.

**Outstanding**
- Not checked in the browser or on a phone with real data.
- Only the next instalment of each EMI loan is scheduled; later overdue instalments are not added to the forecast (they do appear through the overdue item).
- Not in the forecast yet: credit-card bills, open (non-EMI) loans, money lent to others.
- Insight text is English only.

## Phases 3 to 6: not started (see `MONOVA_MASTER_PLAN.md`).

## Fee model, Phase 1 (local rules and storage)
**Completed**: `lib/core/fees/fee_plan.dart` (students, fee items, adjustments, payments, refunds, credit), `lib/core/fees/fee_store.dart`. Follows `docs/FEE_MODEL_DESIGN.md` section 5.
**Tests**: `test/core/fees/fee_plan_test.dart`, 12 passing. Analyzer clean.
**Outstanding**: screens (plan, students, fees, payments, statement), reminders, sharing, sync. Cloud hosting undecided.

## Business profile, Phase 1 (model and storage)
**Completed**: `lib/core/business/business_profile.dart` (six profiles, module priority, built flag, saved choice, default Personal).
**Tests**: `test/core/business/business_profile_test.dart`, 5 passing. Analyzer clean.
**Outstanding**: profile chooser and Home filtering (Phase 2), billing, stock, tables.
