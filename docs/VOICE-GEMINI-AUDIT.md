# Integrated Gemini voice actions

The reviewed Gemini resolver is now integrated into the latest voice sheet. No files from the older security module are included. The existing microphone, local financial parser, preview/Confirm flow, language selector and TTS remain the entry point. There is no second mic overlay.

## Behavior

- Local financial entries continue through their existing reviewed planner. Gemini resolves complex calculator requests and unrecognized utility commands only after the user enables online help.
- Tool output is validated against the current route catalogue, required fields, numeric bounds, dates and supported enums. A Gemini reply never navigates, saves data or speaks by itself.
- The voice sheet previews extracted values. Confirm closes the modal and dispatches once using the captured GoRouter, forwarding every parameter to the current calculator screens. Errors never claim a save succeeded.
- EMI, interest, GST, arithmetic, splitting, age and rent receive their spoken parameters. Zero interest is retained. Interest supports months/years and monthly/quarterly/yearly compounding. Unspoken loan fees and rent increases default to zero.
- Search reads saved customer/supplier names, entry titles, vault titles and service labels on the device. Stored records and passwords are not sent to Gemini. Private credential commands are directed to the local editor.
- Cancellation/disposal blocks late results. TTS failures do not block actions. Native speech input uses the latest existing voice session safeguards.

## Cloud security and setup

`String.fromEnvironment('GEMINI_API_KEY')` remains supported for private debug development. It is disabled for release builds. Neither APK nor web release CI receives a private Gemini key.

The default release uses Firebase AI Logic with the Gemini Developer API on Spark, without a billing account. Leave MONOVA_VOICE_API_URL unset. Setting it selects the optional HTTPS gateway, which requires Firebase sign-in. The default Firebase path uses App Check providers. Web uses MONOVA_RECAPTCHA_SITE_KEY, phone builds use Play Integrity, and the separate emulator build uses the device-generated debug provider. Keep debug tokens out of builds and source control. Use only the phone builds for distribution.

Online voice help starts off. With it enabled, the Firebase path accepts a restricted vocabulary of menu terms and generic calculator requests. Keep personal information out of online requests. The app checks function names, arguments and routes and asks for confirmation. Quotas, the connection and device speech services can affect availability. The offline parser handles supported local entries and drafts separately.

## Firebase validation

- Tested all 59 registered screen names with each of the 13 language-specific opening phrases. These tests combine English screen names with translated verbs. They do not certify every translation or action.
- A live web test submitted a synthetic GST request through the voice sheet. Firebase returned calculate_gst with amount 1000, rate 18 and exclusive mode. Confirm opened the calculator showing 1180.

## Earlier pre-Firebase validation

- 184 targeted voice checks passed (183 regressions plus the new Android service-visibility guard), including three English/Hindi/Telugu transcript → Gemini fixture → preview → Confirm → actual GST UI cases.
- Five gateway tests passed: Firebase identity checks, function output, unsupported input, limits and sanitized errors.
- A direct live Gemini credential check returned HTTP 200 and the expected navigation tool for synthetic input.
- Local Android build encountered a missing NDK 28.2.13676358 on D:. Android APK builds use the existing GitHub runner toolchain.
- Android instrumentation passed on `emulator-5554`: English, Hindi and Telugu transcript/Gemini-fixture/preview/Confirm/GST flows, plus actual Android speech-engine initialization (`nativeSpeechAvailable: true`). Four functional checks passed. The temporary `.voicetest` app preserved the installed app and records.
- The signed release APK updated the existing emulator installation successfully. Saved profile/balances remained unchanged. The actual release UI opened Backup through the voice text fallback and returned local customer/vendor/entry/service search matches after Confirm.
- ARM64 and 32-bit phone APKs were built successfully in run `49641666617` (app source `16de359`). The emulator release was built from `77a4ed6`; instrumentation used `b682e5d`. App sources (`mobile/lib`, `mobile/android`, pubspec/lock) are identical across those commits; later changes only corrected CI configuration. Both phone APKs use version code 110401 and the existing permanent signing certificate.
- ZIP/signature/16 KB alignment checks passed. Binary scans found neither the private Gemini key nor Hugging Face token literals. Local output: `D:\MONOVA\Releases\2026-12-16-voice`.
- Automatic approval review blocked starting a local relay, returning only “blocked by policy.” No relay was started. A live cloud round trip from the emulator remains unverified until the authenticated HTTPS endpoint is deployed. Device fixtures and native recognition initialization are reported separately.

## Device command matrix

JSON below is the resolver's action contract. Cloud rows are fixture expectations; live model output must still pass validation and user confirmation.

| Command | Expected JSON | Behavior |
|---|---|---|
| open backup | `{"name":"navigate_to_screen","args":{"route":"/backup"}}` | Open Backup locally. |
| సెట్టింగ్స్ తెరువు | `{"name":"navigate_to_screen","args":{"route":"/settings"}}` | Open Settings locally. |
| बैकअप खोलो | `{"name":"navigate_to_screen","args":{"route":"/backup"}}` | Open Backup locally. |
| dinner 1200 ni 4 people ki split cheyyi | `{"name":"split_bill","args":{"amount":1200,"people":4}}` | Review; Confirm opens split form. Nothing saved. |
| EMI 500000 at 10 for 24 months | `{"name":"calculate_emi","args":{"principal":500000,"rate":10,"tenure":24,"termUnit":"months"}}` | Review exact values; Confirm opens EMI, with unspoken fees zero. |
| 5000 మీద 0 సాధారణ వడ్డీ 2 సంవత్సరాలు | `{"name":"calculate_interest","args":{"principal":5000,"rate":0,"tenure":2,"termUnit":"years","compounding":"simple"}}` | Review; interest remains zero. |
| 1000 पर 18 प्रतिशत जीएसटी जोड़ो | `{"name":"calculate_gst","args":{"amount":1000,"gstRate":18,"mode":"exclusive"}}` | Review; Confirm shows total ₹1,180. |
| search invoice 123 | `{"name":"search_app","args":{"query":"invoice 123","scope":"all"}}` | Review; Confirm opens local search results. |
| cashback, cloud disabled | `{"type":"unknown"}` | Stay on screen; never trigger Back. |
| EMI with parameters, offline/unconfigured | `{"type":"unknown"}` | Explain online help is unavailable; no default calculator navigation/save. |

Offline intent parsing is independent of offline speech recognition. The latter depends on Android's installed speech service and language packs. The emulator tests inject recognized transcripts and initialize the native engine; they do not certify acoustic transcription accuracy.
