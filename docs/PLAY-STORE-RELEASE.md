# Google Play release checklist

This is the list for putting MONOVA on Google Play. Items marked **You** need your account or a decision. Items marked **Done** are already in the code.

## 1. Build (Done)
- The release workflow (`.github/workflows/offline-apk.yml`) now also builds an Android App Bundle (`.aab`) for phones. Download the artifact **`monova-play-bundle`**. Play takes the `.aab`, not the APK.
- The bundle is signed with the same permanent release key as the APK, so it is the same app signature.
- Target SDK is 36 (Flutter 3.50 default), which meets Play's current requirement.
- Package name: `com.monova.monova_app`.

## 2. Signing (**You**, critical)
- Enrol in **Play App Signing** and choose the option to **export and upload a key from a Java keystore** (the existing release key). Do not let Play generate a new app signing key. Check the exact label on the Console screen when you get there.
- Reason: phones that installed the sideloaded APK can only update from a build signed with the same key. A new key would repeat the update failures we have already seen.
- Keep the keystore file and its passwords safe. Losing them means the app cannot be updated.

## 3. Google Play Console account (**You**)
- Create a developer account (one-time registration fee and identity verification).
- Personal accounts created after November 2023 must run a closed test with at least 12 testers for 14 days before production access. Organization accounts do not have this rule.
- Start with an internal or closed test track. That shows whether the permission reviews pass before public release.

## 4. Privacy policy (**You**, then hosted on a public web address)
Play requires a privacy policy URL. It must cover at least:
- Data is stored on the phone. Optional cloud sync uses Firebase (Authentication and Firestore) for signed-in users.
- Optional Google Drive backup, encrypted with the user's passphrase.
- Crash reports (Firebase Crashlytics) contain the error, stack trace and device model. No saved records.
- Permissions and why each is needed (see section 5).
- How to delete data: Settings > erase, and uninstalling the app.
- Contact details for privacy questions.
Have someone who knows Indian data protection law (DPDP Act) review the text before publishing.

## 5. Permissions and the Data safety form (**You**, from the code)

| Permission | Used for | Declare |
|---|---|---|
| Contacts (READ_CONTACTS) | Picking a person in split bills and the customer book | Contacts; optional, only when the user picks a contact |
| Camera | Scanning bills, cards and QR codes | Photos and camera; on the user's action |
| Location (fine and coarse) | Pinning a property on the map picker | Location; only when the user chooses to pin a place |
| Microphone (RECORD_AUDIO) | Voice assistant | Audio; only while the user speaks to the assistant |
| Biometrics (USE_BIOMETRIC) | Optional face or fingerprint app lock | Not shared |
| Notifications (POST_NOTIFICATIONS) | Reminders and the morning digest | Notifications |
| Exact alarms (SCHEDULE_EXACT_ALARM) | Reminders at the chosen time | See section 6 |
| Boot completed | Restoring scheduled reminders after restart | Not shared |

Data collected: account identifiers for signed-in users, financial records entered by the user (stored on the phone, and in the cloud only when the user signs in), and crash diagnostics. Data is encrypted in transit. Users can request deletion.

## 6. Exact alarm permission (**You decide**, risk)
- Play limits exact alarms to alarm-clock and calendar apps. A reminder app may be refused unless the exact time is essential to the core feature.
- Option A: keep exact alarms and write a clear justification (bill and payment due times at a chosen time).
- Option B: switch reminders to inexact alarms. They can arrive later than the set time, which was the problem reported earlier.
- Recommendation: test with option A on the internal track first. If Play refuses it, switch to option B.

## 7. Store listing (**You**)
- Short and full description, screenshots from a phone (at least 2), a feature graphic, and an app icon.
- Content rating questionnaire.
- Financial features declaration (the app records and calculates; it does not move money).
- Target audience: adults (the app is not for children).

## 8. Before each release
- Run the phone checklist on a real device (install, PIN, dashboard, one reminder, one backup and restore).
- Bump the version in the workflow (automatic from the run number).
- Upload the `.aab` to the test track first, then promote to production.

## Employee payroll release checks

Open Staff and payroll, then Team and the shared payroll register. Expand a staff member and choose Share payslips with employee. Verify their Firebase UID with the employee and confirm their employee code. This grants all settled payslips for that record. Only grant the separate manager role to people trusted to edit the entire payroll. Employees use Team → My pay and leave with the owner UID and their employee code. They can cancel one pending request before a decision. Handle pending requests before unlinking. Update every manager client before enabling this workflow.

Statutory deductions start disabled. Confirm Indian coverage with the employer. Select the employee rate and wage basis from the applicable month. Default EPF wages are base less unpaid days. ESI and Telangana professional tax use earnings including extras less unpaid days. Enter different applicable wages for the month where needed. Rates continue until superseded. Monthly amounts and overrides do not repeat. Confirm ESI exemptions or continuing coverage each month. PT outside Telangana and employee TDS amounts require separate calculation. Never include an amount again in other deductions. No employer contributions, filing, remittances or bank transfers are performed.

Before production, verify the support mailbox and test handling an account removal request end to end. Provide https://monova-7516a.web.app/privacy.html#account-deletion in Play Console. Review retention, employee consent, cloud records and the Data safety declaration for the actual deployment. Test the signed bundle on an internal track with separate manager and employee accounts.
