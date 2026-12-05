import '../data/db/drift_ledger_repository.dart';
import '../data/db/open_db.dart';
import 'app_events.dart';
import 'attachments.dart';
import 'bill_store.dart';
import 'cloud_sync.dart';
import 'complaints.dart';
import 'credit_ledger.dart';
import 'entry_store.dart';
import 'groups_store.dart';
import 'hostel_publish.dart';
import 'ledger_activity.dart';
import 'loans.dart';
import 'local_store.dart';
import 'money_plans.dart';
import 'personal_credit_store.dart';
import 'profile_store.dart';
import 'property_store.dart';
import 'qr_store.dart';
import 'reminders.dart';
import 'sip.dart';

/// Every record kept in local storage that a backup must include. The customer book is kept in SQLite and is
/// backed up separately (see [readCustomerBook]). Passwords, cards and the PIN are backed up separately or not at all.
/// Caches of market prices and notifications are left out: they are fetched again.
const recordKeys = <String>[
  // Finance, purchases, plans and reminders.
  entriesKey,
  purchasesKey,
  groupsKey,
  billsKey,
  budgetsKey,
  goalsKey,
  recurringKey,
  loansKey,
  sipPlansKey,
  remindersKey,
  // The customer book's old key. Kept so an older backup can still be restored.
  ledgerKey,
  ledgerActivityKey,
  // Personal credit manager (money lent and borrowed).
  personalCreditKey,
  // Property module, complaints and feedback.
  propertiesKey,
  roomsKey,
  tenanciesKey,
  personsKey,
  paymentsKey,
  complaintsKey,
  feedbackKey,
  // Hindu calendar notes (one per day). Saved with the same list format as the other records.
  'panchang_notes',
  // The hostel codes printed on QR codes. Losing them would break every code already printed.
  hostelCodesKey,
  cloudPendingKey,
  invitationsKey,
  guestsKey,
  attachmentsKey,
  profileKey,
  outboxKey,
];

/// A record's identity: its id when it has one, otherwise its full content.
String recordIdentity(Map<String, dynamic> r) => r['id'] != null ? '${r['id']}' : r.toString();

/// Reads every record list from this device, keyed by storage key.
Future<Map<String, List<Map<String, dynamic>>>> readRecords() async {
  final store = await LocalStore.open();
  return {for (final key in recordKeys) key: store.readList(key)};
}

/// Writes record lists back to this device, keyed by storage key. Keys not in [recordKeys] are ignored.
Future<void> writeRecords(Map<String, List<Map<String, dynamic>>> records) async {
  final store = await LocalStore.open();
  for (final key in recordKeys) {
    final list = records[key];
    if (list != null) await store.writeList(key, list);
  }
}

/// The customer book (customers, bills, payments and their edit history) from the SQLite database, as plain maps.
Future<List<Map<String, dynamic>>> readCustomerBook() async {
  final accounts = await DriftLedgerRepository(openMonovaDatabase()).loadAll();
  return [for (final a in accounts) a.toJson()];
}

/// Writes a merged customer book to the SQLite database. Pass the full list, existing records included.
Future<void> writeCustomerBook(List<Map<String, dynamic>> book) async {
  final accounts = [for (final m in book) CreditAccount.fromJson(m)];
  await DriftLedgerRepository(openMonovaDatabase()).saveAll(accounts);
}

/// Adds the records in [incoming] that this device does not have yet. Nothing on this device is changed or removed.
/// Returns the combined lists and how many records were added.
(Map<String, List<Map<String, dynamic>>>, int) mergeRecordLists(
  Map<String, List<Map<String, dynamic>>> current,
  Map<String, List<Map<String, dynamic>>> incoming,
) {
  final out = <String, List<Map<String, dynamic>>>{};
  var added = 0;
  for (final key in {...current.keys, ...incoming.keys}) {
    final base = current[key] ?? const <Map<String, dynamic>>[];
    final extra = incoming[key] ?? const <Map<String, dynamic>>[];
    final seen = {for (final r in base) recordIdentity(r)};
    final list = [...base];
    for (final r in extra) {
      if (seen.add(recordIdentity(r))) {
        list.add(r);
        added++;
      }
    }
    out[key] = list;
  }
  return (out, added);
}
