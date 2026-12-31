# Business register

Open All services → Business register. Use the business type selector on Home to change shortcuts. The register starts on this device. Local events are included in record backups.

- Stock tracks whole units. Enter the total purchase or sale amount for the quantity. Open a product for a sale, receipt, customer return or vendor return. Cash purchases and customer refunds reduce net cash.
- Fees use a unique class, section and roll number per student. Enter a charge, then collect part or all of it. Refunds reopen that amount due.
- Table orders use a table or takeaway code. Add items and their total, mark served, then settle once. Use the detailed billing screen for itemized taxes and charges.
- Reception uses one current booking per room or bed code. Record booking dates in the note. Check in from the reservation or use Walk-in guest. This is not a future availability calendar.
- Select a date to review activity and net movements by payment type. Compare counted cash with register movements after excluding any opening float.

## Sharing

Team access requires a connected, verified Firebase account. Give the owner your account ID. The owner selects one section and assigns viewer or operator access. Join using the owner's ID. The owner can change the assignment or revoke it from the employee list. Operators can add transactions and reversals. Viewers can read the section including activity and notes.

Shared records are stored under businessDesks in Firestore. Everyone with section access can see the labels, notes and amounts. Use reference codes where possible. Staff cannot publish device data or remove a link.

## Linking existing records

Open your own shared register, choose a section and use Link existing records. Nothing uploads on opening the page. There are two distinct operations.

1. Select purchases, student balances, room availability or dining tickets to share a read-only snapshot. Review the names and amounts first. The source ID stays the same across edits. Run the action again after changes and select the changed rows to refresh them. Removing the shared link does not delete the original. Deleting a local record does not unpublish its snapshot. Snapshots never increment cash or inventory. This avoids treating an old bill or payment as a new sale.
2. Expand This device only to review and transfer local register activity. This adds the section's history to shared totals using the original dates. It is permanent. A retry skips previously uploaded event IDs. Conflicting IDs or divergent balances stop the transfer. Earlier successful writes are retained. Use the shared register for future entries after transferring. Local copies remain available.

In summary mode, a new manual entry has a different ID. Do not re-enter a payment already recorded in another screen. Staff transactions do not change local fee plans, warranty records, dining tickets or tenancy records. The owner chooses when to refresh the shared snapshot.

## Rule checks

Start the Firestore emulator on 127.0.0.1 port 8796 with project demo-monova and firebase/firestore.rules. Run node firebase/test-register.cjs from the repository root using Node 18 or later. It only targets localhost.

## Live records

Select the shared section and choose Live sync. The owner can start empty or copy that section from the current device once. Check the source carefully before sharing. This uploads all selected module rows, including any personal details in them. Give full record access only to trusted accounts. A viewer can read the section. An operator can replace or delete any records in it.

While connected, opening the corresponding original screen uses the same shared revision as the register. Reopen the latest version before retrying a conflicting edit. Choose device mode to leave, and reconnect explicitly after restarting. Local originals remain separate. This is not a background merge. Manual register events and snapshots remain independent history.

Supported data includes purchases, fee plans and students, dining orders and tables, and properties with rooms, tenancies, contacts and payments. Personal ledgers, menus, separate attachments and staff payroll are outside live sync. Each section must fit within 800,000 UTF-8 bytes of JSON. Use a small trial section first.

## Team and academic records

Staff and payroll is a separate local register. Enter monthly pay and the applicable unpaid day amount, review leave dates, additions and deductions, and confirm only after paying. It records payment and does not transfer funds. Staff records do not grant sign-in access.

Use a fee plan for a program, add individual fee types and combine them into schedules for the relevant group. Select the applicable schedule during admission or preview a group assignment before applying it. Keep the same fee type for the same charge across overlapping schedules.
