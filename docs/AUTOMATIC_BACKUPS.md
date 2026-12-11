# Automatic encrypted backups

Implemented on `codex/offline-entry-backup`, based on `origin/offline` at `e2ffe95`.

## User flow

Open Settings → Backup and restore → Automatic backups. Use the guided setup to choose a shared phone folder on Android and/or connect Google Drive, choose every six hours, daily, weekly or monthly, and set one recovery password. Calendar schedules include a preferred time and weekday or month date. The overview shows destination, last backup time and recent results. Save creates the first copy. Subsequent copies use the same encrypted backup format as manual export. Pausing automatic backups cancels Android periodic work and retains the recovery password for one-tap manual backups.

Phone-folder and Drive results are tracked separately. Neither is marked successful until its destination confirms the write. A failed Drive upload does not block the phone copy. Background retries skip destinations that already succeeded. Dated copies are retained; this version does not automatically prune old files.

The dashboard contains no uninstall banner. Backup settings show compact backup/restore actions; reinstall help is collapsed.

## Google configuration

1. Use the existing Google Cloud/Firebase project and enable Google Drive API.
2. Configure OAuth consent for `https://www.googleapis.com/auth/drive.appdata`. This scope accesses only MONOVA's hidden app-data folder, not Gmail or unrelated Drive files.
3. Configure an Android OAuth client for `com.monova.monova_app` with the actual release signing certificate SHA-1. Include the matching `google-services.json` using the existing release workflow secret.
4. Create a Web OAuth client. Add the deployed site's exact origin and the localhost origin used for testing. Set `MONOVA_GOOGLE_WEB_CLIENT_ID` as a repository variable for the hosting build.
5. Set `MONOVA_GOOGLE_SERVER_CLIENT_ID` to the Web OAuth client ID for Android. The APK workflow passes this public client ID to Flutter. Do not embed an OAuth client secret in the app.

Google configuration was completed on December 11, 2026 in project monova-7516a. Drive API is enabled. OAuth consent uses only drive.appdata, with an External/Testing audience. The Android client MONOVA Android backups is registered for the package and permanent release certificate below. The Web client MONOVA Backup Web is configured for the two Firebase hosting origins and localhost/127.0.0.1 port 8788. Both repository OAuth variables use its public ID; no client secret is embedded. Real phone consent, uploads and reinstall recovery still require device testing.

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

The Drive-enabled signed ARM64 APK was built successfully by GitHub Actions from aade21b (run 48829176514), alongside successful web and unit-test jobs. The downloaded APK passed ZIP integrity checks and its signing certificate SHA-1 matches the permanent release key registered for Android OAuth. APK size is 83,014,101 bytes; SHA-256 is 4011dbab4c9bd952b358ac92e9314a9757b0cd897841ac007c8b4804476981c4. An Android SDK/device is unavailable locally. Physical-device verification of folder access across app/device restart, WorkManager execution with the app closed, secure-storage access from the worker, real Drive consent/token renewal, and recovery after uninstall/reinstall remains required.

## Other review findings

New customer accounts now default to zero interest; rate and calculation options are hidden until interest is enabled. Loan entry defaults to open borrowing, with fixed installments chosen explicitly and interest enabled separately. Existing saved terms remain intact when opened.

EMI payment tracking now allocates actual paid amounts to the fixed schedule, with interest first within each installment. Split receipts cannot falsely clear multiple installments; partial amounts retain their due date, and the last interest-free installment preserves rounding paise. The next payment suggestion reflects the unpaid portion. This is a scheduled principal estimate, excluding lender-specific late fees and early-settlement rebates. Open borrowings and customer-book partial payments use their actual amounts. Changing a customer's rate still applies to historical calculations; prospective/effective-dated rate changes are a separate accounting feature.

## Small-shop entry and preview

Quick customer credit entry requires only Amount, with Item or note optional and today selected initially. Scan, discounts and extra details are under More details. Interest-free entry has no interest footer. Generic ledger placeholder text no longer assumes fertilizer or pesticide purchases.

Run the release web preview with `python tool/serve_web.py --port 8788` from mobile. This explicitly serves SQLite WebAssembly as application/wasm; Firebase hosting also sets the MIME header and the database worker matches locked Drift 2.35.4 with versioned asset URLs to avoid older cached responses; the system Python default MIME caused the customer book to remain loading. No customer records were cleared to resolve it.

## Drive-enabled test build configuration

The new build is from aade21b on codex/offline-entry-backup, based on origin/offline e2ffe95. GitHub Actions run: https://github.com/kakunurisatyanarayana-hash/monova/actions/runs/48829176514 . It was dispatched with require_drive_backup=true, which fails if the server client ID is absent.

Public Web/server client ID: 262306391266-juh88g32j3fa8s58sdtrv6i1t8tm1j3g.apps.googleusercontent.com
Android client ID: 262306391266-r6j02vu5q3401kvj3b315daoirmc4oek.apps.googleusercontent.com
Android package: com.monova.monova_app
Release certificate SHA-1: 0B:AD:E3:DC:23:BF:00:58:AC:81:18:DA:E4:E8:84:98:D5:37:1E:75

The Firebase config predates these clients, so its androidClients report is empty. The Android registration is present in Google Cloud, and the explicit public server client ID is passed to GoogleSignIn.initialize. No updated Firebase secret is required for that explicit-ID flow.

OAuth remains in Testing. Google test authorizations can expire after seven days, requiring reconnection; this is not a promise of unattended production backups indefinitely. Before general customer release, finish branding/privacy-policy requirements and move OAuth to the appropriate production state. Reference: https://support.google.com/cloud/answer/15549945 .

Choose a shared Documents/MONOVA Backups folder using Android's folder picker. Do not use app-private storage, Android/data or Android/obb. Shared documents and Drive backups survive ordinary APK uninstall, but not explicit deletion of those files, a device reset without another copy, or removal of MONOVA's stored data from Drive. Folder permission and saved recovery password must be configured again after reinstall. Reference: https://developers.google.com/workspace/drive/api/guides/appdata .

Device test: connect the same approved Google test account, enable Drive and phone folder, choose Daily and a preferred time, and keep the recovery password separately. Use Back up now and verify success for both destinations before uninstalling a disposable test installation. Restore once from Drive and once from the phone file in separate clean-install tests. Confirm balances, entries and photos. Wait for a scheduled backup with the app normally closed; Android may delay it under power restrictions. Force-stop prevents background jobs until reopening.
## Follow-up gap review (December 12, 2026)

Backup failures now preserve the last successful destination timestamp and show recovery guidance, direct folder selection, Drive reconnection, or password unlocking as appropriate. Drive stays selected while reconnecting; it no longer has to be removed first. Returning to the backup page from another app refreshes status, and a refresh action is available. Damaged settings show recovery controls rather than an endless loader; damaged diagnostic history rows cannot block recovery.

Drive restore follows all API pages, with no 30-file visibility limit. Overlapping entries are deduplicated, repeating page tokens stop with an error, and a later-page failure does not present an incomplete list as complete. No old backup files are automatically deleted.

An unreadable saved vault now stops backup creation and restore merging instead of being treated as empty. Vault entry creation remains disabled when loading failed, protecting the unreadable source from overwrite. Browser card/vault writes and the restore space probe now reject false storage results instead of claiming success. Enabling automatic backups without a saved recovery password is rejected. Secure-store failures are recorded in backup history as requiring unlock.

Regression checks cover multi-page Drive lists, duplicate/repeated pages, offline pagination, damaged vault snapshots, missing backup password, malformed diagnostic history/settings, visible failure guidance/last successful timestamps, and refused storage writes. Existing scheduling, encrypted reinstall recovery, simple credit entry and language completeness checks are also included in verification. Physical-device background execution and uninstall/reinstall recovery still require the phone tests documented above.