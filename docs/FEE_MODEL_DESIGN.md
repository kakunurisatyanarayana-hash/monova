# Fee Model Design (school, college and multi-payer fees)

Status: Phase 1 built (local rules and storage, `mobile/lib/core/fees/`, 12 tests passing). Screens and cloud choices are still open (see section 10).
Written for: the product owner and developers, to approve the model before building.

## 1. Problem
A school or college has many students. Each student owes a set of fees (tuition, transport, exam, hostel). Payments arrive in parts, from the student, a parent or a sponsor, and the amount still owed must drop with each payment. Today MONOVA has no such model:
- Rent (`lib/core/rent_status.dart`) tracks one tenant per stay, not many fee types per student.
- Local groups (`lib/core/groups_store.dart`) split expenses between members, not fees owed to one payee.
- Nothing is shared between phones. Someone who adds a student or parent as a customer cannot see the same record on their own phone.

## 2. Goals
- Create a fee plan (for example "Class 5, Term 2") with a list of students and fee items.
- Record payments against a student, from any payer, in any amount, and see the balance fall immediately.
- Show what is due, overdue, paid and waived, per student and per plan.
- Let several people see the same plan with different rights (admin, payer, viewer).
- Work offline on the phone; sync when online.
- Send due and overdue reminders.

## 3. Non-goals (first release)
- Moving money. The app records payments; it never collects them.
- Receipts or tax invoices that meet a legal format. This needs review before launch.
- Fee collection by SMS or WhatsApp.
- A school-wide dashboard across many plans (later phase).

## 4. Core concepts
| Concept | Meaning |
|---|---|
| Fee plan | A named set of fees for a group, term or year. Owned by one admin. |
| Student | A person in a plan. Has an id, name and optional contact. Not necessarily a user of the app. |
| Fee item | One charge for a student, such as "Tuition, Term 2, ₹12,000, due 10 Jan". Belongs to one student. |
| Payer | Whoever pays (the student, a parent, a sponsor). Recorded on each payment, not a fixed link. |
| Payment | Money received for a student, from a payer, on a date. Immutable once saved. |
| Adjustment | A waiver, discount or correction to a fee item, with a reason. Immutable once saved. |
| Refund | Money returned on a payment. Recorded as its own entry. Immutable once saved. |
| Member | A person with access to a plan, with a role. |

## 5. Balance rules
1. **Money is integer paise** everywhere, as in the rest of the ledger.
2. **Balances are derived, never stored as the truth.** A student's balance = sum of fee items − sum of adjustments − sum of payments + sum of refunds. Stored totals are caches that can be rebuilt.
3. **Allocation order:** a payment reduces the oldest unpaid fee item first, then the next. The allocation is recorded on the payment so the statement can show which fee it cleared.
4. **Partial payment:** the rest stays due, with its original date.
5. **Overpayment:** the excess becomes a credit on the student and is applied to the next fee item when it is created, or on request.
6. **Waiver or discount:** an adjustment with a reason and the user who made it. It reduces the amount due, never deletes the fee item.
7. **Refund:** a new refund entry linked to the payment. The payment is not edited.
8. **Corrections** are made by adding an adjustment or refund, not by editing history. Mistakes are visible in the audit trail.

## 6. Data model (sketch)
```
Plan(id, name, ownerId, createdAt)
Student(id, planId, name, contact?, createdAt)
FeeItem(id, studentId, title, amountPaise, dueDate, createdAt)
Payment(id, studentId, payerName, payerContact?, amountPaise, date, allocations[{feeItemId, paise}], clientId, createdAt)
Adjustment(id, feeItemId, kind: waiver|discount|correction, amountPaise, reason, createdBy, createdAt)
Refund(id, paymentId, amountPaise, reason, createdAt)
Member(planId, userId, role: admin|payer|viewer)
Invite(id, planId, role, tokenHash, expiresAt, usedBy?)
AuditEvent(id, planId, actorId, action, targetId, at)
```
- Payments, adjustments and refunds are **append-only**. Each has a client-generated `id` (UUID), which makes offline retries safe: a repeated upload with the same id is ignored.
- Allocations are stored on the payment, so a later fee item does not change what an old payment cleared.

## 7. Roles and access
| Action | Admin | Payer | Viewer |
|---|---|---|---|
| Create and edit plan, students, fee items | Yes | No | No |
| Record payment, refund | Yes | Yes, for own students only | No |
| Waive or discount a fee item | Yes | No | No |
| See all students in plan | Yes | Own students only | Yes |
| Invite members | Yes | No | No |

- Access is checked on the server (or in security rules) for every read and write, not only in the app.
- A student's **own** data is visible to that student's linked payer, and to admins.
- Removing a member stops access on the next sync. Their past entries stay in the audit trail.

## 8. Sync and offline
- The phone keeps its own copy and works fully offline.
- Changes are sent as events (payments, adjustments, refunds, new items). The server accepts each event once, by its id.
- Balances are recomputed from events on both sides, so two phones recording different payments do not overwrite each other.
- Conflicts are limited to plan details (name, due date). The rule: last edit wins, with the previous value kept in the audit trail.
- Until the account split is done (see `IMPLEMENTATION_GAPS.md` item 1), a signed-in user's shared plans must be kept apart from guest data.

## 9. Reminders and notifications
- A daily job, run once a day (for example at 8 am local time), finds fee items that are due in 3 days, due today, or overdue.
- It sends one notification per payer per student, not per fee item, to avoid flooding people.
- Reminders stop once the balance for that item is zero.
- Users can change the time, or turn reminders off per plan.
- Delivery: Firebase Cloud Messaging to the app; email or SMS only if the owner decides to pay for it.
- The job runs on a free schedule (GitHub Actions cron) at first. Timing can be late by some minutes; this is acceptable for daily reminders.

## 10. Hosting options (open decision)
| Option | What it means | Cost to start |
|---|---|---|
| A. Firestore + Cloud Functions | Serverless store, reminders run as functions | Free quota; Blaze plan needed for functions |
| B. Neon Postgres + own API | Relational data, API we run | Free tier with waking delay |
| C. Local only, shared later | No cloud until users need it | $0 |

Recommendation: start with **C** for the design and first test group, then decide between A and B once sharing is proven. The data model above works on either.

## 11. Privacy
- Students are often minors. Collect only name and an optional contact. Do not store dates of birth, addresses or identity numbers in this model.
- Store a payer's contact only if the payer asks for reminders.
- Every plan can be deleted by its admin. Deleting removes students, payments and reminders from the server, and the phone copy is erased on the next sync.
- The privacy page must be updated before this ships, because it will then describe a server.

## 12. Open questions (owner)
1. Hosting: option A, B or C for the first version?
2. Who can be admin: anyone with the app, or only a verified school/college account?
3. Should payers see the full plan, or only their own students?
4. Receipts: is a simple receipt enough at first, or is a legal tax format needed? (Needs review before this is offered to schools.)
5. Reminder channel: app notification only, or also email/SMS (which costs money)?

## 13. Build phases (after approval)
1. **Local model:** plans, students, fee items, payments, allocations, balance and statement screens. Offline only. Tests for every rule in section 5.
2. **Account split:** per-account data separation (`IMPLEMENTATION_GAPS.md` item 1).
3. **Sharing:** members, roles, invites. Server or Firestore per the decision in section 10.
4. **Sync:** event upload with ids, retry, audit trail.
5. **Reminders:** daily job, notification delivery, user settings.
6. **Review:** privacy page, receipts review, device and browser testing.

Each phase is tested with unit tests for the balance rules and manual tests on phone and web before the next phase starts.
