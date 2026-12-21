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

## Business profile, Phase 2 (chooser and services order, not yet committed)
**Completed**: Settings row "Business type" (`features/settings/business_type_row.dart`); All services lists the profile's built modules first (`prioritizeSections` in `features/services/services_screen.dart`); `routePrefix` per module; 13-language strings in `core/i18n_business.dart` (machine-written, awaiting native review).
**Tests**: `test/features/services/service_priority_test.dart` (4), `test/core/business` (5), i18n tests (3 files) pass. Full suite: 1211 passed.
**Outstanding**: first-run profile choice; Home ordering; widget test for the chooser sheet; device and browser check.

## Business profile, Phase 2 continued (Home)
**Completed**: `features/home/business_tools_card.dart` shows the profile's built modules as shortcuts on both Home layouts, with a prompt to choose a type when none is saved. Labels reuse existing translated keys, so no new strings.
**Tests**: `test/features/home/business_tools_labels_test.dart`, and a `isChosen` test in `test/core/business`. Full suite: 1213 passed.
**Outstanding**: first-run screen (replaced by the Home prompt for now); device and browser check of Home.

## Fee plans, local screens (not yet committed)
**Completed**: `/fees` (plans list), `/fees/:id` (students with outstanding and overdue amounts), `/fees/:id/student/:sid` (fees with status, waive, discount, payments, refunds). Shared forms and flows in `features/fees/fee_forms.dart`. `FeeStore.update` loads, applies a rule, saves. Fee module is now built, so it appears in the organisation profile and Services.
**Also changed**: route added to the voice catalogue (`core/voice/app_screens.dart`); `voice-gateway/tools.json` regenerated (one new route in the enum) with `MONOVA_EXPORT_TOOLS=1`.
**Tests**: `test/core/fees/fee_store_test.dart` (3), `test/features/fees/fee_forms_test.dart` (3), updated business and services tests. Full suite: 1219 passed.
**Outstanding**: screen labels are English only (not in the 13-language tables); no browser or phone check; reminders, sharing and sync not built.

## Fee structure, revision 2 (local model, not yet committed)
**Completed**: `lib/core/fees/fee_structure.dart` (fee types, schedules, assignments, deposits, deductions, deposit refunds, instalment periods: monthly, per term, once); `lib/core/fees/fee_plan.dart` extended: `addFeeType`, `addSchedule`, `assignSchedule` (many students, idempotent instalments, ids built from student, type and period), deposits kept out of fee balances, `totalsByFeeType`, academic year start month (default April). Revision 1 plans still load.
**Defaults used for open questions**: groups are class, route and block; academic year starts in April; mid-month joiners get the full instalment; the admin decides deductions; no refund receipts yet.
**Tests**: `test/core/fees/fee_structure_test.dart` (16). Full suite: 1235 passed.
**Outstanding**: screens for fee types, schedules, deposits and per-type reports (the existing fee screens still use the flat entries).

