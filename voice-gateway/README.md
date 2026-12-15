# MONOVA Gemini server setup

This separate service keeps the private Gemini key outside Android APKs and web bundles. It has no dependency on the older, unfinished security module. It accepts one command at `POST /voice`, verifies a non-anonymous Firebase ID token for the same project, limits each user to 30 requests/hour per process, and returns one allowed function call. The app independently validates the result and waits for Confirm. Stored records are searched locally.

The service is prepared for deployment; **no public endpoint has been deployed yet**. Until configured, release APKs keep local voice commands and explain that online calculator help is unavailable.

## Deploy with your existing Google Cloud tools

Keep local files and CLI configuration on D:. Set `CLOUDSDK_CONFIG=D:\MONOVA\CloudConfig` and `NPM_CONFIG_CACHE=D:\MONOVA\DevCaches\npm` before using those CLIs. Do not put the Gemini key in source, GitHub build flags, Docker build arguments or a phone APK.

1. Use project `monova-7516a`. Enable Cloud Run, Cloud Build, Artifact Registry and Secret Manager if needed. These services may require billing; review the project's quotas/budget before deploying.
2. Store the working key in Secret Manager as `monova-gemini-key`. Add only the key value, with no dotenv variable name. Grant the Cloud Run runtime service account access to that secret and Firebase Authentication user-read permission for revoked-token checks. Use a dedicated service account with the least permissions needed.
3. From this directory, deploy the source using Cloud Run with service name `monova-voice`, region `asia-south1`, **maximum one instance**, request timeout 30 seconds, and environment `GOOGLE_CLOUD_PROJECT=monova-7516a`. Attach Secret Manager's `monova-gemini-key:latest` to environment variable `GEMINI_API_KEY`.
4. Set `ALLOWED_ORIGINS=https://monova-7516a.web.app,https://monova-7516a.firebaseapp.com` for the web client. The HTTPS endpoint must be reachable by Android; application-level Firebase token checks still protect `/voice` even when Cloud Run ingress allows public requests. Never disable those checks.
5. Check `/health`, then verify `/voice` without a Firebase token returns 401. Sign into MONOVA's online account before using the configured service.
6. Set GitHub repository variable `MONOVA_VOICE_API_URL` to `https://YOUR-CLOUD-RUN-HOST/voice`, then rebuild the APK/web app. The build receives only that public URL. The private key remains in Secret Manager.

`npm ci && npm test` checks identity rejection, allowed function results, unsupported tools, size limits, rate limits and safe failure responses. Request/response bodies, user transcripts and keys are not logged. Do not enable HTTP request-body logging at the hosting layer. Model output is treated as untrusted in the app.

## Emulator verification

The Android integration test uses a **separate debug application ID** when `MONOVA_VOICE_TEST_APP=true`; the installed MONOVA app and its records remain intact. `mobile/integration_test/voice_commands_test.dart` exercises English, Hindi and Telugu recognized transcripts through Gemini response fixtures, preview, Confirm and the current GST screen. All four device checks passed on the test emulator, including actual Android speech-engine initialization with microphone permission granted.

A direct host-side check against the working Gemini credential returned HTTP 200 and a navigation function. A proposed local network relay for live emulator calls was blocked by automatic approval review. No relay was started. Live Gemini network calls from the emulator remain pending deployment of the authenticated HTTPS service. These device fixtures verify app behavior; they do not certify microphone transcription accuracy or a live cloud round trip.

## Voice coverage and server tools

The phone resolves customer and supplier drafts, reminder titles and birthday names before any cloud request. For example, "add Satya customer" opens an editable customer form. Save is still required. "Add reminder pay rent" fills the title. Pick the date and time in the form. The language picker starts with the 13 MONOVA languages. Device recognition and installed voices vary. Navigation by registered English title and translated menu labels does not imply that every screen action can be performed by speech.

The gateway uses its own tools.json. Client declarations select a subset by name only. To regenerate after editing the app registry, run the gateway_contract_test.dart Flutter test from mobile with MONOVA_EXPORT_TOOLS=1. Rerun it without the variable to verify consistency. Redeploy the server after changes to the tool definitions.
