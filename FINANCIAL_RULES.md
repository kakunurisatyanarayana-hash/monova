# Financial Rules

Written for: developers and reviewers checking the calculations.

## Money
- Amounts are integer paise (`cents` fields). Display converts to rupees with `money()` from `lib/core/format.dart`.
- Amounts are never negative in storage. Direction comes from `income` (ledger) or `isInflow` (forecast).

## Cash-flow forecast (`lib/core/intelligence/cash_flow_forecast.dart`)
1. Start from the opening balance (recorded accounts only).
2. Each day, subtract the estimated daily spending (if any), then apply each scheduled flow dated that day.
3. Flows dated before today are unpaid and are applied on day one.
4. Shortfall day is the first day the balance is below zero.
5. Insight is **verified** only when no estimate was applied and every flow used on or before the shortfall day is verified.
6. Estimated daily spending = total recorded expenses in the 30 days before today, divided by 30, rounded to the paisa. Income entries are excluded.

## Expense outliers (`lib/core/intelligence/anomaly_detector.dart`)
- Only expenses (not income) in the last 180 days, grouped by category.
- Each expense is compared with the other expenses in its category (so it cannot hide itself).
- Flagged when there are at least 5 other entries, the amount is above mean + 3 standard deviations, and at least 1.5 times the mean.
- Always verified, because it uses recorded amounts only.

## Dues and collections (`lib/core/intelligence/due_watch.dart`)
- Overdue payments are urgent. Overdue collections are watch-level. Payments due within 7 days are watch-level.
- Only open (unpaid) items may be passed in. Paid items are excluded by the caller.
- Dates compare by calendar day, not time of day.

## What the rules do not do
- They do not move money, pay bills or change records.
- They do not estimate balances from market data.
