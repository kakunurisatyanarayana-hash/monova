# MONOVA: Setup and Release Guide

This guide lists everything needed to set up MONOVA in a new environment, from an empty laptop to a Play Store release. Keep secrets out of Git. Passwords, keystores and tokens go in a password manager and in GitHub secrets only.

Status key: **Done** = in the repo and tested; **Manual** = a step a person must do in a web console; **Gap** = not ready yet.

---

## 1. Accounts and access you need first

| Account | Used for | Notes |
|---|---|---|
| GitHub (repo owner) | Code, CI builds, secrets | Secrets and variables are under Settings → Secrets and variables → Actions |
| Google account | Firebase, Google Play Console | Play Console has a one-time registration fee |
| Firebase project `monova-7516a` | Sign-in, Firestore, Hosting | Spark (free) plan only. No billing, no Cloud Functions |
| Render | Test backend (`backend/`) | Free tier, testing only |
| Twilio, Mailtrap, SendGrid | Test messages and sign-up codes | Trial accounts. Trial rules limit what they can send (see section 7) |

Rotate any secret that was pasted into chat or a document. The Twilio Auth Token was pasted once and must be rotated.

---

## 2. Tools on the build machine

| Tool | Version | Check |
|---|---|---|
| Git | current | `git --version` |
| Flutter SDK | 3.50.1 (same as CI) | `flutter --version` |
| Dart | bundled with Flutter | `dart --version` |
| Android Studio + Android SDK | compileSdk 37 (see `mobile/android/app/build.gradle.kts`) | `flutter doctor` shows Android toolchain OK |
| Java JDK | 17 | `java -version` |
| Node.js | 18 or newer (backend has no packages) | `node --version` |
| Firebase CLI | 15 or newer | `firebase --version` |
| GitHub CLI (optional) | current | `gh --version` |
| PostgreSQL | 16 (for the server, later) | `psql --version` |

Windows notes:
- Turn on Developer Mode (`start ms-settings:developers`). Without it, `flutter test` and plugins fail.
- Use `C:\dev\flutter\bin\flutter.bat` in PowerShell, or put Flutter on PATH.
- Dart analyzer: `dart analyze lib test`.
- Format only the files you changed (`dart format <file>`). Formatting whole folders rewrites unrelated files.

---

## 3. Get the code and run it locally

```
git clone <repo url>
cd monova-publish
git checkout phase1-local-db        # current working branch
cd mobile
flutter pub get
dart analyze lib test               # expect no errors or warnings (info messages are normal)
flutter test                        # runs the unit tests
```

Local web build (offline tools, Drift database):

```
flutter build web --pwa-strategy=none --dart-define=MONOVA_OFFLINE=true --dart-define=PUBLIC_BASE_URL=http://localhost:3041
```

Serve `mobile/build/web` on port 3041 (use an absolute Windows path with a small static server; the app needs SPA fallback to `index.html`). Open http://localhost:3041.

Phone run:

```
flutter run                         # with a phone connected in developer mode
```

Local builds without the `FIREBASE_*` defines stay offline: no sign-in, no shared store, no room list sync. This is expected for local work.

Local database check: the customer book is in SQLite (Drift). Native: a file in app storage. Web: SQLite in the browser (needs `mobile/web/sqlite3.wasm` and `mobile/web/drift_worker.js`, both committed).

---

## 4. Firebase setup (once per project)

**Manual**
1. Firebase console → project `monova-7516a` (Spark plan).
2. Authentication → Sign-in method → enable **Email/Password**. Turn on email verification in the sign-up flow (the app requires a verified email before QR complaints are turned on).
3. Firestore → create database (production mode). The rules file is `firebase/firestore.rules`.
4. Add an **Android app** with package name `com.monova.monova_app`. Download `google-services.json`. Also add the SHA-1 and SHA-256 fingerprints of the upload key (from section 6) and of the Play App Signing key (from Play Console after the first upload).
5. Add a **Web app**. Copy its config values for the `FIREBASE_*` variables in section 5.
6. Hosting → set up (the site is `monova-7516a.web.app`).

**Deploy rules and hosting from the laptop (Done in repo)**

```
firebase login
firebase deploy --only firestore:rules --project monova-7516a
firebase deploy --only hosting --project monova-7516a      # after a web build
```

`firebase.json` at the repo root points Hosting at `mobile/build/web`, and Firestore at `firebase/firestore.rules`.

Automatic hosting deploy: `.github/workflows/firebase-hosting-merge.yml` runs on pushes to `property-module` and deploys hosting and rules. It needs the `FIREBASE_SERVICE_ACCOUNT_MONOVA_7516A` secret. The branch `phase1-local-db` does not trigger it, so deploy from the laptop or merge to `property-module` after review.

---

## 5. GitHub secrets and variables

Set these under **Settings → Secrets and variables → Actions**.

**Secrets**

| Name | What it is |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | The release keystore file, base64 encoded (section 6) |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_PASSWORD` | Key password |
| `ANDROID_KEY_ALIAS` | Key alias |
| `GOOGLE_SERVICES_JSON_BASE64` | `google-services.json`, base64 encoded |
| `TEST_BACKEND_TOKEN` | Token for the test server. **Test builds only** (see gap G2) |
| `FIREBASE_SERVICE_ACCOUNT_MONOVA_7516A` | Service account JSON for the hosting deploy workflow |

**Variables**

| Name | Value |
|---|---|
| `FIREBASE_PROJECT_ID` | `monova-7516a` |
| `FIREBASE_SENDER_ID` | from the Firebase web config |
| `FIREBASE_API_KEY` | from the Firebase web config |
| `FIREBASE_AUTH_DOMAIN` | `monova-7516a.firebaseapp.com` |
| `FIREBASE_WEB_APP_ID` | from the Firebase web config |
| `FIREBASE_ANDROID_APP_ID` | from the Firebase Android app |

The Firebase API key in the web config is not a secret, but keep it in variables so every environment uses the same values.

Check `TEST_BACKEND_URL` in the `offline-apk.yml` env block (it is passed to the build) and set it as a variable if it is missing.

---

## 6. Release signing key (once, then keep it safe)

1. GitHub → Actions → **Make release signing key (run once)** → Run workflow.
2. Download the artifact `release-signing-key`. Store the keystore, its passwords and the alias in a password manager.
3. Add the base64 of the keystore and the three passwords as secrets (section 5).
4. Delete the artifact from GitHub after download.

**If the keystore is lost, existing installs cannot be updated.** Keep at least two backup copies. Google Play App Signing (section 8) reduces this risk because Google holds the app signing key, but the upload key still must be kept.

The release build reads the keystore from `ANDROID_KEYSTORE_PATH` (set by the workflow). Gradle is in `mobile/android/app/build.gradle.kts`.

---

## 7. Test backend (Render) and test providers

Testing only. Do not use these providers for a production launch.

**Render**
1. New → Blueprint, or a Web Service from `backend/` (see `backend/render.yaml`: root `backend`, build `npm install`, start `npm start`, health check `/health`, free plan).
2. Environment → `TEST_TOKEN` (secret). Add the provider variables you need:
   - Email: `MAIL_PROVIDER` (`twilio`, `sendgrid`), `MAILTRAP_MODE`, `MAILTRAP_*`, `SENDGRID_API_KEY`, `SENDGRID_FROM`, `TWILIO_EMAIL_FROM`, `TWILIO_EMAIL_TEMPLATE`
   - SMS and WhatsApp: `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, `TWILIO_FROM`, `TWILIO_TO`, `TWILIO_WA_FROM`, `TWILIO_WA_TO`, `TWILIO_SMS_TEMPLATE`
   - Codes: `OTP_TEST_MODE=on` only in test environments (it returns the code in the response)
3. Check `https://<service>.onrender.com/health`. The free tier sleeps after idle, so the first call can be slow.

**Test trial limits (from our testing)**
- Twilio Email trial sends only approved template content. Sign-up codes by email need an approved template or Mailtrap Sending with a verified domain.
- SMS to Indian numbers is blocked on the trial (DLT rule). Use WhatsApp sandbox instead, and each tester must message the sandbox first (24-hour session).

**Tests for the backend (no packages needed):**
```
cd backend
node --test test/server.test.js test/messages.test.js test/mailer.test.js test/real_mailer.test.js test/sendgrid.test.js test/twilio_email.test.js test/sms.test.js test/otp_delivery.test.js test/whatsapp_code.test.js
```

**Important:** the test server stores events and messages in `queue.json`. On the free tier this is erased on each redeploy. It is not a database.

---

## 8. Build the Android app

**Current state:** `offline-apk.yml` publishes separate APKs for each phone processor type. The Play Store needs an **app bundle (AAB)**, which the repo does not build yet (gap G1).

For a phone or tablet, select the `offline` branch, enable **Require Drive backup**, and leave **Emulator ONLY** unchecked. Download **monova-offline-apk**, extract its ZIP and install `MONOVA-phone-64bit.apk`. Older 32-bit ARM devices use **monova-phone-32bit-apk** and `MONOVA-phone-32bit.apk`. Each download contains one APK, `INSTALL.txt`, and the verified checksum/version/signing details. Install only the APK matching the device. Android 7 or later is required.

Checking **Emulator ONLY** instead publishes `MONOVA-emulator-x64.apk` under **monova-offline-apk**. It is intended for the x86-64 test emulator.

The workflow verifies each APK's cryptographic signature against the permanent release certificate, package ID, version code, processor type and 16 KB ZIP alignment before uploading it. Phone builds no longer bundle both ARM architectures in a single large download.

The public permanent signing fingerprint is pinned in `mobile/tool/prepare_android_apks.py`. Replacing the signing secret with a different key fails validation; existing users need a planned key migration rather than an accidental key replacement.

For sideloaded updates, CI uses `100000 + 100 * workflow_run_number + run_attempt`, above the historical Flutter per-ABI codes. `force-version-code-ignoring-abi=true` keeps that release code identical across architectures. This prevents an older split build (for example, code 2004) rejecting a newer universal release (for example, code 68) as a downgrade. A retry receives a higher code within its run; rebuilding an older source run still has a lower code than a later release.

Local release APK (test):

```
flutter build apk --release --split-per-abi --target-platform android-arm,android-arm64 --build-number=NEXT_HIGHER_VERSION_CODE --dart-define=MONOVA_OFFLINE=true --dart-define=FIREBASE_PROJECT_ID=... --dart-define=FIREBASE_SENDER_ID=... --dart-define=FIREBASE_API_KEY=... --dart-define=FIREBASE_AUTH_DOMAIN=... --dart-define=FIREBASE_ANDROID_APP_ID=... --dart-define=FIREBASE_WEB_APP_ID=...
```

Bump the version before every upload. In `mobile/pubspec.yaml`, `version: 1.0.3+100000` means name `1.0.3`, code `100000`; CI overrides the code as described above. Local releases must use the same permanent key and a code higher than the installed release. The Play Console rejects a code it has seen before, so use a higher code for each upload.

If an update fails, retain the installed app while diagnosing it. Confirm that the ZIP was extracted, the APK matches the device architecture, Android is at least version 7, and the existing app uses the same signing certificate. Android's specific Package Manager error distinguishes a downgrade, signer mismatch, unsupported architecture, damaged APK and storage failure. A new version number cannot repair a different signing key. Verify an encrypted backup before considering an uninstall.

---

## 9. Google Play Console (once, then each release)

**Manual**
1. Create a developer account (one-time fee) and an app with package `com.monova.monova_app`.
2. Turn on **Play App Signing** (the first upload sets it up).
3. Store listing: name, short and full description, screenshots, feature graphic, app icon (512×512).
4. **Privacy policy URL** (required: the app handles personal and financial records). The page must describe what is stored on the device, what is sent to the shared store (complaints only), and how to delete data.
5. **Data safety** form: declare personal info (names, phone numbers, addresses of residents), financial info (customer bills, payments), and that data is stored on the device and in Firebase.
6. **Account deletion:** the app lets a user create an owner account (Firebase sign-in). Google Play requires an in-app way to delete the account and its data, plus a web link to request deletion. This is gap G5.
7. **App content:** target audience, content rating questionnaire, ads (none), and **financial features**. The app records lending and borrowing and customer credit. Check the Play financial features policy and declare what applies.
8. **Permissions declarations:** the app asks for contacts (`READ_CONTACTS`), camera (`CAMERA`) and location (`ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`). Each needs a user-facing reason in the app, and Play may ask for a declaration.
9. Testing: upload the AAB to **Internal testing** first, add testers, then promote to production.

**Each release:** build the AAB with a higher version code, upload to the track, fill release notes, review, roll out.

---

## 10. Release readiness: gaps to close before a Play upload

| # | Gap | Why it blocks | Fix |
|---|---|---|---|
| G1 | Done: `offline-apk.yml` builds and uploads `app-release.aab` (artifact `monova-play-bundle`) | Play requires an app bundle | None. Check the artifact after each run |
| G2 | Done: no workflow passes `TEST_BACKEND_URL` or `TEST_BACKEND_TOKEN`, so release builds have no test server | The token would be inside the app file, where anyone can read it | None. Keep test builds in a separate workflow |
| G3 | Decided: first Play release uses offline mode (`MONOVA_OFFLINE=true`) | Offline mode turns off sign-in and shared features | Revisit when sign-in and the cloud copy are ready and tested |
| G4 | No server database; customer and money records exist only on the phone | Lost phone or cleared data means lost records | Backup file is in place (version 4). Server database and sync are the next build step (decision needed: host and money data on the server) |
| G5 | No in-app account deletion | Required by Play for apps with account creation | Add "Delete my account and data" in Settings, and a web page for the request |
| G6 | Draft done: `mobile/web/privacy.html`, served at `https://monova-7516a.web.app/privacy.html`, linked from Settings. Needs legal review, a date and a support email before upload | Required | Fill the two placeholders, review the text, then link the URL in Play Console |
| G7 | Drift database not yet verified on a phone or in the browser | Data could fail to save | Run "Offline tools APK" on the branch and test on a phone and in the browser |
| G8 | Test providers (Twilio trial, Mailtrap sandbox) | Sign-up codes and messages will not reach real users | Use approved production providers, with approval and verified sender domains |
| G9 | Target SDK and Play policy | Play rejects uploads below the required target SDK | Check the current requirement in Play Console when you upload; update `flutter` target settings if needed |

**Answer to "will it work on the Play Store?"** The Android project is set up correctly (package name, signing hooks, Firebase plugin, permissions). It is not ready to upload yet: G1, G2, G5 and G6 must be fixed first, and G3 and G4 need decisions. After those, the upload steps in section 9 apply.

---

## 11. Checklist for a new environment

1. Accounts (section 1) and tools (section 2) installed.
2. Clone the repo, `flutter pub get`, `dart analyze`, `flutter test`.
3. Firebase project and console settings (section 4); deploy rules.
4. GitHub secrets and variables (section 5).
5. Release keystore created once and backed up (section 6).
6. Render test backend and its environment variables (section 7), if testing messages and sign-up.
7. Run "Offline tools APK" on the branch; download and install the APK on a phone.
8. Build and test the web app.
9. Fix gaps G1–G9 (section 10) before any Play upload.
10. Play Console setup and internal testing (section 9).

---

## 12. Things to check after each change

- `dart analyze lib test` has no errors or warnings.
- `flutter test` passes (or the CI run passes).
- Only the intended files changed (`git status`).
- Firestore rules are deployed if `firestore.rules` changed.
- Backup and restore still work (customer book included).
- The version code is higher than the last Play upload.
