# Automatic encrypted backups

Implemented on `codex/offline-entry-backup`, based on `origin/offline` at `e2ffe95`.

## User flow

Open Settings → Backup and restore → Automatic backups. Use the guided setup to choose a shared phone folder on Android and/or connect Google Drive, choose every six hours, daily, weekly or monthly, and set one recovery password. Calendar schedules include a preferred time and weekday or month date. The overview shows destination, last backup time and recent results. Save creates the first copy. Subsequent copies use the same encrypted backup format as manual export. Pausing automatic backups cancels Android periodic work and retains the recovery password for one-tap manual backups.

Phone-folder and Drive results are tracked separately. Neither is marked successful until its destination confirms the write. A failed Drive upload does not block the phone copy. Background retries skip destinations that already succeeded. Dated copies are retained; this version does not automatically prune old files.

The dashboard contains no uninstall banner. Backup settings show compact backup/restore actions; reinstall help is collapsed.

## Google configuration required before release

1. Use the existing Google Cloud/Firebase project and enable Google Drive API.
2. Configure OAuth consent for `https://www.googleapis.com/auth/drive.appdata`. This scope accesses only MONOVA's hidden app-data folder, not Gmail or unrelated Drive files.
3. Configure an Android OAuth client for `com.monova.monova_app` with the actual release signing certificate SHA-1. Include the matching `google-services.json` using the existing release workflow secret.
4. Create a Web OAuth client. Add the deployed site's exact origin and the localhost origin used for testing. Set `MONOVA_GOOGLE_WEB_CLIENT_ID` as a repository variable for the hosting build.
5. Set `MONOVA_GOOGLE_SERVER_CLIENT_ID` to the Web OAuth client ID for Android. The APK workflow passes this public client ID to Flutter. Do not embed an OAuth client secret in the app.

The code includes user-initiated Google consent, encrypted upload, listing recent backups and downloading a selected copy for password-based restore. The local preview has no OAuth client ID configured, so Drive connection/upload has not been verified against a real account. No user records were uploaded during development.

## Scheduling and recovery

- Android uses WorkManager for background execution with six-hour, daily or weekly checks. Monthly checks skip until the selected date; days beyond the end of a month use its last day. Android controls exact execution time and can delay work under power restrictions. Local folder access uses a persisted Storage Access Framework tree grant. The local monova_backup_folder Android plugin is registered automatically in foreground and WorkManager engines. It writes with applicationContext/contentResolver without requiring an Activity, and rejects Android/data and Android/obb folders that would be unsuitable for uninstall-safe copies.
- Foreground/resume checks also run overdue backups. Web only runs scheduled checks while MONOVA is open; it does not promise backups from a closed browser. The password is retained using FlutterSecureStorage: platform secure storage on Android and the plugin's browser encryption storage on web, which requires HTTPS or localhost. Clearing browser storage removes the saved key; keep the recovery password separately for reinstall.
- A shared SQLite lease serializes foreground/background automatic snapshots and restoration across isolates. A stale lease expires after 20 minutes. Schedule revisions prevent a late upload from re-enabling a disabled or changed schedule.
- Reinstall: connect the same Google account and select a backup, or open the saved `.monova` file from the phone folder. Enter the recovery password. Backup passwords, sign-in tokens and folder grants are not restored as credentials.
- Android system cloud backup/device transfer excludes FlutterSecureStorage and its wrapped-key preferences, following the installed plugin's recovery guidance. Keys remain device-bound; restore the encrypted MONOVA file with the recovery password. The XML was parsed locally; device restore remains unverified.
- Android requests the system's optional keep-data uninstall prompt. This is not an uninstall password or a backup-on-uninstall callback. Users can still remove the app and its data.

Snapshot coverage reuses the current offline branch's vault, card details, loan scenarios, calculator history, business record lists, SQLite customer book and farm records. Saved card photos are included as optional card fields, compatible with older photo-free format-5 files. The recovery test verifies an encrypted photo round trip. A backup can be larger when photos are present; browser restore checks available storage first. A damaged record list stops backup creation instead of silently omitting that data.

## Verification and remaining checks

Scheduling tests cover six-hour intervals, preferred daily times, weekly dates, monthly end-of-month/leap-year dates, disabled schedules, independent destination failures, retry behavior and no writes after a failed snapshot. Recovery tests encrypt and restore customer bills, partial payments and income entries into fresh preferences and a fresh SQLite database. Widget tests cover compact backup settings and optional interest/installment fields.

The signed ARM64 APK was built successfully by GitHub Actions from f462d31 (run 48819083557), alongside successful web and unit-test jobs. The downloaded APK passed ZIP integrity checks and its signing certificate SHA-1 matches the permanent release key. An Android SDK/device is unavailable locally. Device verification of folder access across app/device restart, WorkManager execution with the app closed, secure-storage access from the worker and recovery after uninstall/reinstall remains required. Real Drive consent/token renewal and round-trip recovery require the OAuth configuration above.

## Other review findings

New customer accounts now default to zero interest; rate and calculation options are hidden until interest is enabled. Loan entry defaults to open borrowing, with fixed installments chosen explicitly and interest enabled separately. Existing saved terms remain intact when opened.

EMI payment tracking now allocates actual paid amounts to the fixed schedule, with interest first within each installment. Split receipts cannot falsely clear multiple installments; partial amounts retain their due date, and the last interest-free installment preserves rounding paise. The next payment suggestion reflects the unpaid portion. This is a scheduled principal estimate, excluding lender-specific late fees and early-settlement rebates. Open borrowings and customer-book partial payments use their actual amounts. Changing a customer's rate still applies to historical calculations; prospective/effective-dated rate changes are a separate accounting feature.

## Small-shop entry and preview

Quick customer credit entry requires only Amount, with Item or note optional and today selected initially. Scan, discounts and extra details are under More details. Interest-free entry has no interest footer. Generic ledger placeholder text no longer assumes fertilizer or pesticide purchases.

Run the release web preview with `python tool/serve_web.py --port 8788` from mobile. This explicitly serves SQLite WebAssembly as application/wasm; Firebase hosting also sets the MIME header and the database worker matches locked Drift 2.35.4 with versioned asset URLs to avoid older cached responses; the system Python default MIME caused the customer book to remain loading. No customer records were cleared to resolve it.

## Android test build and Google account prerequisite

The GitHub build uses the existing permanent release signing key. tool/prepare_google_backup.py reads only public OAuth identifiers from the existing Firebase config and emits a public build report; it never exports the Firebase config or private signing key. If a Web OAuth client is present it supplies the Android server client ID automatically.

The configured Firebase Android file currently contains no OAuth clients. Google Cloud console currently blocks access until the owner enables 2-step verification. Drive cannot be activated until that account step and OAuth client registration are complete.

Android OAuth package: com.monova.monova_app. Release certificate SHA-1: 0B:AD:E3:DC:23:BF:00:58:AC:81:18:DA:E4:E8:84:98:D5:37:1E:75. Register the Android client with that fingerprint and create the matching Web client for the same project. Enable Drive API and drive.appdata consent.

Phone test: choose a Documents/MONOVA Backups shared folder, select Daily and a preferred time, and keep the recovery password. Back up now and verify the .monova file is present. After a successful backup, uninstall only on a disposable test installation, reinstall the same signed APK, select Open backup file, and enter that recovery password. The saved folder grant and password must be selected again after reinstall. Verify customer balances and partial payments. Repeat using Google Drive once OAuth is configured. Swiping the app away and reopening are useful background checks; Android force-stop deliberately prevents scheduled jobs until the app is opened again. Android may delay the preferred time under power restrictions.

Build verification: APK SHA-256 917b4dab462f72aa9b6c3fffabffc012d8d3bb1b065fcd60a2eadca7b6467393; size 83,014,101 bytes. CI: https://github.com/kakunurisatyanarayana-hash/monova/actions/runs/48819083557 . The test APK supports setting up phone-folder backups; Google Drive remains unconfigured because the account MFA prerequisite blocks OAuth registration.

## Current Google setup blocker after 2-step verification

The owner reports that 2-step verification is now enabled, and Google Cloud no longer shows the MFA block. The console instead denies the currently signed-in account access to monova-7516a, with resourcemanager.projects.get missing. Sign in with the account that owns or administers that existing project before configuring Drive API, consent, and the Android/Web OAuth clients. Do not create a different project or request broader IAM grants as a substitute. No access-request message was sent.

The APK workflow now has require_drive_backup. Use true for the requested dual-destination test build; it rejects a build with no Google client ID, so a folder-only APK cannot be mistaken for the Drive-enabled rebuild. After OAuth configuration, dispatch the workflow on codex/offline-entry-backup with that input enabled and verify both destinations on a phone. The existing f462d31 APK remains the phone-folder-only test build.
