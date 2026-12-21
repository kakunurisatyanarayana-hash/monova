# Known Issues

Written for: the developer, to triage.

1. **Forecast leaves out open loans, credit-card bills and money lent to others** (no dated schedule in the records). Effect: a shortfall warning can be missed or come late. Owner: later phase.
2. **Insight text is English only**, including "(includes an estimate)" on Home rows. Effect: non-English users see English there. Owner: translation pass before wide release.
3. **Phone checks pending:** lock-screen delay (10 to 20 seconds, fix not device-verified), Drive backup on Android, exact-alarm reminders on Android 12+.
4. **Cosmetic items from the screen sweep:** Monthly review label overlaps its border; Farm Records tab row indent; Documents "Choose picture" wraps; Income tax long labels truncate; Market chip clipped on scroll.
5. **Machine-written translations** for several recent keys await native review (e.g. `fin_loans_overdue_count`, `prop_pay_rent_from`, `acct_*`, `follow_insta_*`, `rate_app_*`).
6. **Privacy page says "no ads".** Must be updated before any ad SDK is added.
7. **Architecture, AI agent registry and security docs not yet written.** Planned with the phases that need them.
8. **Business-profile strings (`bp_*`) are machine-written** in 13 languages and await native review.
9. **Fee plan strings are machine-translated** (13 languages, `mobile/lib/core/i18n_fees.dart`) and await native review. The fee model's validation messages (for example "Fee must be more than zero.") are still English.
10. **`voice-gateway/tools.json` changed** (new `/fees` route). The gateway must be redeployed with this file for the voice tool list to match the app.
11. **Fee screens not checked on device or browser yet.**

