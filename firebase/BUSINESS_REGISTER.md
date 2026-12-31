# Business register

Open All services → Business register. Use the business type selector on Home to change shortcuts. The register starts on this device. Local events are included in record backups.

- Stock tracks whole units. Enter the total purchase or sale amount for the quantity. Open a product for a sale, receipt, customer return or vendor return. Cash purchases and customer refunds reduce net cash.
- Fees use a unique class, section and roll number per student. Enter a charge, then collect part or all of it. Refunds reopen that amount due.
- Table orders use a table or takeaway code. Add items and their total, mark served, then settle once. Use the detailed billing screen for itemized taxes and charges.
- Reception uses one current booking per room or bed code. Record booking dates in the note. Check in from the reservation or use Walk-in guest. This is not a future availability calendar.
- Select a date to review activity and net movements by payment type. Compare counted cash with register movements after excluding any opening float.

## Sharing

Team access requires a connected, verified Firebase account. Give the owner your account ID. The owner selects one section and assigns viewer or operator access. Join using the owner's ID. The owner can change the assignment or revoke it from the employee list. Operators can add transactions and reversals. Viewers can read the section including activity and notes.

Shared records are stored in Firestore under businessDesks. Use reference codes and keep sensitive details out of labels and notes. Activity contains the operator account ID and server time. Local records are separate. Selecting a saved item or student pre-fills a local draft only. Do not post a payment in both the original screen and the register. Register entries do not automatically update existing plans, invoices, tenancies or personal balances.

## Rule checks

Start the Firestore emulator on 127.0.0.1 port 8796 with project demo-monova and firebase/firestore.rules. Run node firebase/test-register.cjs from the repository root using Node 18 or later. It only targets localhost.
