# Test Results

Written for: the developer, to see what has been run and what passed.

## Phase 1 (intelligence core)
| Command | Result |
|---|---|
| `flutter test test/core/intelligence/intelligence_test.dart` | Pass: 12 of 12 |
| `flutter analyze lib/core/intelligence test/core/intelligence` | No issues |

First run: 11 of 12 passed. The failure was overdue collections sorting ahead of overdue payments. Fixed in `due_watch.dart` (payments rank first). Re-run: all pass.

## Phase 2 (insights on Home)
| Command | Result |
|---|---|
| `flutter test test/core/intelligence test/core/attention_test.dart` | Pass: 21 of 21 |
| `flutter analyze` on changed files | No errors |

Failure found and fixed during Phase 2: a `final` variable assigned in both try and catch in `attention_card.dart`.
Not run: browser or phone check of Home with real data.

## Earlier this release cycle (from session)
- Full-route empty-data sweep: all 76 routes, no page errors.
- Widget test for rent payment tenant selection: pass.
- Full test suite: pass (exit 0).

## Not run
- Populated-data screens and interactions.
- Android device checks: lock-screen speed, Drive backup, notification permissions.
- Web live check of the new intelligence module (not on screens yet).

## Fee model and business profile, Phase 1
| Command | Result |
|---|---|
| `flutter test test/core/fees` | Pass: 12 of 12 |
| `flutter test test/core/business` | Pass: 5 of 5 |
| `flutter analyze` on the new folders | No issues |

Failures during the build, all fixed: `firstOrNull` (not in core Dart, replaced with a loop); a `const` call with a non-constant date; two credit tests that expected credit on a payment that exactly covered the fees; and profile modules listed in enum order instead of priority order.

## Business profile, Phase 2
| Command | Result |
|---|---|
| `flutter test test/features/services test/core/business` | Pass |
| `flutter test test/core/i18n_complete_test.dart test/core/i18n_screens_test.dart test/core/i18n_test.dart` | Pass (after adding all 13 languages to the new keys) |
| `flutter test` (full suite) | Pass: 1211 passed, 1 skipped |

Failure found: the i18n guard requires every table key in all 13 languages. The first version had English only and was rejected; fixed by adding the translations.
Not run: the chooser sheet in the browser or on a phone.

## Business profile, Home card
| Command | Result |
|---|---|
| `flutter test` (full suite) | Pass: 1213 passed, 1 skipped |
Not run: Home in the browser or on a phone.

## Fee plan screens
| Command | Result |
|---|---|
| `flutter test` (full suite) | Pass: 1219 passed, 1 skipped |

Failures found and fixed: the voice catalogue test (new route missing from `app_screens.dart`) and the gateway contract test (`voice-gateway/tools.json` needed regenerating with `MONOVA_EXPORT_TOOLS=1`).
Not run: the fee screens in the browser or on a phone.

## Fee structure, revision 2 (local model)
| Command | Result |
|---|---|
| `flutter test` (full suite) | Pass: 1235 passed, 1 skipped |
| `flutter analyze lib/core/fees test/core/fees` | No errors |

Failures found and fixed: a term calculation bug for ranges starting in January (it missed the same year's April terms), and one wrong expected split where two fees share a due date (ties go by id; the test now states the rule).

