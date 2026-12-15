# MONOVA voice-to-action audit

This report covers the **published release checkout**, which implements local rules plus optional on-device Gemma. Its branch base was `eee00d7`; latest changes were pulled before editing.

A separate, older original checkout at `D:\GITSource\Monova\monova` contains uncommitted Gemini services, a floating mic widget, and route prefill work. Those files were subsequently reviewed and corrected locally, with 20 targeted tests passing. They are not part of the release commit described below. Their audit and 10-command Gemini test matrix are in that checkout at `mobile/docs/VOICE-GEMINI-AUDIT.md`. The local checkout also contains excluded unfinished security-module work and must not be published wholesale.

## Actual implementation

| Requested component | File under `mobile/` |
| --- | --- |
| Global mic buttons (mobile and desktop) | `lib/features/shell/main_shell.dart` -> `showVoiceSheet(context)` |
| Mic/transcript/preview/Confirm UI | `lib/features/voice/voice_sheet.dart` |
| Speech recognition | `lib/core/voice/voice_input.dart`, `voice_session.dart` |
| Local keywords and normalized command JSON | `lib/core/voice/voice_parser.dart` |
| Action/route registry | `lib/core/voice/app_screens.dart` |
| Rule/model dispatch | `lib/core/voice/assistant_model.dart` |
| Model JSON contract / validation | `lib/core/voice/llm_command.dart` |
| Optional Gemma engine | `lib/core/voice/edge_llm.dart`; web stub `edge_llm_stub.dart` |
| Planning and confirmed writes | `lib/core/voice/voice_actions.dart` |
| GoRouter routes | `lib/app/router.dart` |
| Spoken replies | `lib/core/voice/voice_speak.dart` |

## API key and environment findings

- In this published release checkout, `GEMINI_API_KEY` is not read. The separate local Gemini service does read it with `String.fromEnvironment`; its audit describes the debug-only key handling and production proxy requirement.
- The installed Flutter tool supports dotenv and JSON inputs to `--dart-define-from-file`. A real compiler test using a temporary `.env` and `const String.fromEnvironment('GEMINI_API_KEY')` passed with a dummy value. The temporary test and `.env` were removed. No real API request or key was used.
- Current tracked text files contained no Google API-key literals or Hugging Face token literals in the scan. No `.env` files were tracked, and the checked `.env` history paths had no commits. This is not a forensic scan of every historical binary.
- `.env`, `.env.local`, `.env.production` and other `.env.*` variants are now ignored. Safe `.env.example` / `.env.sample` templates remain addable.
- Release CI previously passed the shared `HUGGINGFACE_TOKEN` through `--dart-define` into both APKs and app bundles. That injection is removed. The repository has that secret configured, and the inspected existing arm64 APK contains one 37-character Hugging Face token-shaped value, repeated twice in `libapp.so`. No value was printed and token validity was not tested. Revoke/rotate the configured token unless already revoked; a rebuild cannot remove it from old APK copies. Installed Gemma models still run; normal rules need no token. A new production gated-model download needs user-specific authorization or an approved backend download flow.
- A compile-time define is configuration, **not secret storage**. Do not distribute a Gemini private key in an APK or web bundle. A production Gemini fallback would require a separately implemented, authenticated server-side integration. See [Google API-key security guidance](https://ai.google.dev/gemini-api/docs/api-key#security).

The development-only probe used the same compiler flag as `flutter run`:

```dart
const key = String.fromEnvironment('GEMINI_API_KEY');
expect(key, 'MONOVA_DUMMY_NOT_A_REAL_KEY');
```

```text
flutter test --dart-define-from-file=.env test/core/voice/_local_define_probe_test.dart
```

## End-to-end flow after the fixes

```mermaid
flowchart TD
    A[Toolbar mic opens voice sheet] --> B[Sheet mic: device speech recognizer]
    B --> C[Editable transcript]
    B --> E[Permission/network error: type instead]
    E --> C
    C --> D[Check: freeze transcript and stop capture]
    D --> F[Local rules first]
    F -->|Known or incomplete command| H[Validate and plan]
    F -->|Unknown, valid input| G[Optional installed Gemma: 12-second total budget]
    G --> H
    G -->|Unavailable/error/timeout| I[Local unknown-command help]
    H --> J[Allowlisted screen: GoRouter + spoken opening reply]
    H --> K[Read-only answer + optional TTS]
    H --> L[Preview / clarification]
    L -->|Confirm only| M[Reload current records and save]
    M --> N[Visible and optional spoken confirmation]
```

The first toolbar tap opens the sheet; the sheet's mic starts recording. Text entry is always available. The floating plus button is a separate quick-entry control.

Navigation commands open registered list/tool pages. Data commands **prefill a confirmation preview and commit directly after Confirm**; they do not navigate to a form through undocumented GoRouter query parameters. ID-based pages require selecting the saved record rather than trusting a model-supplied ID or query string.

`GoRouter` and `Navigator` are obtained while mounted; UI/navigation work is checked again after asynchronous planning. If no router exists, the sheet remains open and shows an error. A navigation reply is not stopped merely because its sheet was disposed.

## Concrete fixes

- Rules now run before the optional model. Known commands and missing fields do not wait for AI or allow it to invent missing values. Empty/invalid numeric input never reaches the model.
- Model availability/inference errors and timeout return to safe local behavior; the total optional-model budget is 12 seconds.
- Model prompt and JSON parsing now include spending, income, money questions, customer bills and customer balances. Routes are allowlisted; nonfinite/out-of-range money is rejected; category/description/query fields are preserved.
- Decimal money and native Indic digits preserve exact paise. Invalid negative/over-precision/malformed grouped amounts cannot silently become positive entries.
- A harvest query without a date asks for one instead of dereferencing null.
- Customer credit bills retain an explicitly spoken day. Customer/tenant ambiguity blocks saving.
- Mic startup exceptions recover to editable text. Device errors retain actionable permission/network messages. Final speech is delivered once; late callbacks cannot overwrite a new transcript or a manual edit. Leaving the app stops capture.
- Navigation bypasses unrelated property-store maintenance; planning no longer invokes retention cleanup.
- Busy checks block duplicate submissions and editing during planning. Save retries for money, customer bills and rent reuse IDs instead of duplicating records. Rent confirmation reloads current property data rather than overwriting intervening receipts from a preview snapshot.
- TTS failures are nonfatal. Stop/newer replies invalidate pending speech so an old answer cannot start after closing the sheet or after another reply. Missing voices fall back to English when the engine reports language availability.
- Diagnostics log only a stage and error type, never transcripts, model replies, names, amounts, tokens or exception text.

## Ten-command Android test matrix

Freeze the device/test date to **16 December 2026** to reproduce the exact `day` values below. On other dates, "yesterday" resolves to the previous device-local calendar date. Currency JSON is **integer paise**. Null fields are omitted. These are `VoiceCommand.toJson()` payloads, **not Gemini network function calls**.

Use a saved, uniquely named, zero-interest customer **Ravi** for row 7. In a real account, its configured interest rules remain in force. Use the mic language matching the spoken phrase; typed transcripts can be used to distinguish recognition problems from parser problems. For every write, verify that nothing changes before Confirm.

| # | Language / mode | Command | Exact normalized action JSON | Expected behavior |
| --- | --- | --- | --- | --- |
| 1 | English | open customers | `{"action":"openScreen","route":"/ledger"}` | Open Customers & suppliers (`/ledger`); save nothing. |
| 2 | Telugu | సెట్టింగ్స్ తెరువు | `{"action":"openScreen","route":"/settings"}` | Open Settings; save nothing. |
| 3 | Hindi | बैकअप खोलो | `{"action":"openScreen","route":"/backup"}` | Open Backup and restore; save nothing. |
| 4 | English | spent 125.50 on food | `{"action":"addSpending","amount_paise":12550,"category":"Food","description":"Food"}` | Preview Food spending of Rs 125.50. Confirm saves once; Edit/close saves nothing. |
| 5 | Telugu + native digits | నిన్న తిండి ౫౦ ఖర్చు | `{"action":"addSpending","amount_paise":5000,"day":"2026-12-15","category":"Food","description":"తిండి"}` | Preview Food spending of Rs 50 dated yesterday. Confirm saves once. |
| 6 | Hindi + native digits | खर्च २५० दवाई | `{"action":"addSpending","amount_paise":25000,"category":"Healthcare","description":"दवाई"}` | Preview Healthcare spending of Rs 250, dated today. Confirm saves once. |
| 7 | Telugu/English code-switch | Ravi ki ninna 500 add cheyyi | `{"action":"addCustomerBill","customer":"Ravi","amount_paise":50000,"day":"2026-12-15"}` | Find the saved customer Ravi, preview a Rs 500 credit bill dated yesterday. Confirm saves once. Missing/ambiguous customer blocks saving. |
| 8 | English / missing field | show harvest | `{"action":"harvestQuery"}` | Ask "Is it today or yesterday?" No query execution, navigation or save until clarified. |
| 9 | Invalid input | spent -500 on food | `{"action":"unknown"}` | Show unknown-command help. No model reinterpretation, navigation or save. |
| 10 | Offline / typed fallback | open rooms | `{"action":"openScreen","route":"/property"}` | Offline: typed text still opens Properties. Spoken input works only if the device recognizer supports that language offline; otherwise show a network error and offer typing. |

## Validation and limits

- Local voice regression suite: **160 tests passed**, plus a separate dummy dotenv compiler probe. Coverage: local rules, model failure/timeout/JSON validation, route registry vs GoRouter, exact 10-case matrix, numeric precision, native digits, preview/Confirm behavior, date preservation and idempotent saves.
- Widget flow: mic failure, edit-vs-late-speech race, missing router, real GoRouter navigation, navigation TTS lifetime, background/disposal callbacks, preview and Confirm.
- TTS engine fakes: delayed locale lookup, cancellation, newer reply wins, unavailable language, engine error.
- Security checks: release flags cannot reintroduce shared private AI tokens; dotenv variants are ignored.
- Live device speech recognition accuracy and actual Telugu/Hindi TTS voices require the Android manual matrix. Automated tests inject transcripts and TTS callbacks; they do not prove live microphone accuracy. No live Gemini call or installed Gemma inference was tested.
- Most business previews and answers are still English strings. Choosing Hindi/Telugu speech/TTS locale does not translate those answers. The matrix validates actions and saved values, not fully translated business replies.

## Corrected code excerpts

The complete changes are in the source files above. Local-first, bounded fallback:

```dart
Future<VoiceCommand> understandVoice(
  String text, {
  required DateTime today,
  AssistantModel model = const NoAssistantModel(),
  Duration modelTimeout = const Duration(seconds: 12),
}) async {
  final local = parseVoice(text, today: today);
  if (text.trim().isEmpty ||
      local.action != VoiceAction.unknown ||
      hasInvalidVoiceNumbers(text))
    return local;
  Future<VoiceCommand?> askModel() async {
    if (!await model.available()) return null;
    return model.understand(text, today);
  }

  try {
    final fromModel = await askModel().timeout(modelTimeout);
    if (fromModel != null && fromModel.action != VoiceAction.unknown)
      return fromModel;
  } catch (error) {
    voiceFailure('optional model; using local rules', error);
  }
  return local;
}
```

Confirmed customer-bill date and retry guard:

```dart
final date = dateOnly(c.day ?? today);
// During confirmation, after reloading the selected account:
if (fresh[i].bills.any((b) => b.id == bill.id)) return null;
```
