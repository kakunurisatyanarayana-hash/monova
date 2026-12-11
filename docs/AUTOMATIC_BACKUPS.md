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

- Android uses WorkManager for background execution with six-hour, daily or weekly checks. Monthly checks skip until the selected date; days beyond the end of a month use its last day. Android controls exact execution time and can delay work under power restrictions. Local folder access uses a persisted Storage Access Framework tree grant. The file-writing plugin is registered in background engines.
- Foreground/resume checks also run overdue backups. Web only runs scheduled checks while MONOVA is open; it does not promise backups from a closed browser. The password is retained using FlutterSecureStorage: platform secure storage on Android and the plugin's browser encryption storage on web, which requires HTTPS or localhost. Clearing browser storage removes the saved key; keep the recovery password separately for reinstall.
- A shared SQLite lease serializes foreground/background automatic snapshots and restoration across isolates. A stale lease expires after 20 minutes. Schedule revisions prevent a late upload from re-enabling a disabled or changed schedule.
- Reinstall: connect the same Google account and select a backup, or open the saved `.monova` file from the phone folder. Enter the recovery password. Backup passwords, sign-in tokens and folder grants are not restored as credentials.
- Android system cloud backup/device transfer excludes FlutterSecureStorage and its wrapped-key preferences, following the installed plugin's recovery guidance. Keys remain device-bound; restore the encrypted MONOVA file with the recovery password. The XML was parsed locally; device restore remains unverified.
- Android requests the system's optional keep-data uninstall prompt. This is not an uninstall password or a backup-on-uninstall callback. Users can still remove the app and its data.

Snapshot coverage reuses the current offline branch's vault, card details, loan scenarios, calculator history, business record lists, SQLite customer book and farm records. Saved card photos are included as optional card fields, compatible with older photo-free format-5 files. The recovery test verifies an encrypted photo round trip. A backup can be larger when photos are present; browser restore checks available storage first. A damaged record list stops backup creation instead of silently omitting that data.

## Verification and remaining checks

Scheduling tests cover six-hour intervals, preferred daily times, weekly dates, monthly end-of-month/leap-year dates, disabled schedules, independent destination failures, retry behavior and no writes after a failed snapshot. Recovery tests encrypt and restore customer bills, partial payments and income entries into fresh preferences and a fresh SQLite database. Widget tests cover compact backup settings and optional interest/installment fields.

An Android SDK/device is unavailable on this machine. Before release, build the APK and verify folder access across app/device restart, WorkManager execution with the app closed, secure-storage access from the worker, Drive consent/token renewal, and recovery after uninstall/reinstall on a test device. Real Drive round-trip verification requires the OAuth configuration above.

## Other review findings

New customer accounts now default to zero interest; rate and calculation options are hidden until interest is enabled. Loan entry defaults to open borrowing, with fixed installments chosen explicitly and interest enabled separately. Existing saved terms remain intact when opened.

EMI payment tracking now allocates actual paid amounts to the fixed schedule, with interest first within each installment. Split receipts cannot falsely clear multiple installments; partial amounts retain their due date, and the last interest-free installment preserves rounding paise. The next payment suggestion reflects the unpaid portion. This is a scheduled principal estimate, excluding lender-specific late fees and early-settlement rebates. Open borrowings and customer-book partial payments use their actual amounts. Changing a customer's rate still applies to historical calculations; prospective/effective-dated rate changes are a separate accounting feature.

## Small-shop entry and preview

Quick customer credit entry requires only Amount, with Item or note optional and today selected initially. Scan, discounts and extra details are under More details. Interest-free entry has no interest footer. Generic ledger placeholder text no longer assumes fertilizer or pesticide purchases.

Run the release web preview with `python tool/serve_web.py --port 8788` from mobile. This explicitly serves SQLite WebAssembly as application/wasm; Firebase hosting also sets the MIME header and the database worker matches locked Drift 2.35.4 with versioned asset URLs to avoid older cached responses; the system Python default MIME caused the customer book to remain loading. No customer records were cleared to resolve it.
