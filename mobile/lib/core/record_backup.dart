import 'record_book.dart';
import 'fees/fee_store.dart';

import 'dart:convert';

import '../data/db/drift_ledger_repository.dart';
import 'agri/farm_sync.dart' show defaultFarmStorage;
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
import 'product_codes.dart';
import 'profile_store.dart';
import 'property_store.dart';
import 'qr_store.dart';
import 'reminders.dart';
import 'sip.dart';

/// Lists isolated per book. The customer book is kept in SQLite and is
/// backed up separately (see [readCustomerBook]). Passwords, cards and the PIN are backed up separately or not at all.
/// Caches of market prices and notifications are left out: they are fetched again.
const bookKeys = <String>[
  // Finance, purchases, plans and reminders.
  entriesKey,
  FeeStore.storageKey,
  'monova.dining.v1',
  'monova.operations.v1',
  'monova.staff.v1',
  'monova.dining.tables',
  'monova.dining.profile',
  'monova.dining.menu.v1',
  purchasesKey,
  productCodesKey,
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

  // Money accounts and their monthly net-worth history (entered by hand).
  'monova.money_accounts',
  'monova.net_worth_months',
  attachmentsKey,
];
const recordKeys = <String>[
  ...bookKeys,
  complaintsKey, feedbackKey,
  // Birthdays for the morning digest.
  'birthdays',
  // Jeweller quotes entered in Live Market.
  'monova.market.quotes',
  // World clocks chosen by the person.
  'monova.world_clocks',
  // Hindu calendar notes (one per day). Saved with the same list format as the other records.
  'panchang_notes',
  // The hostel codes printed on QR codes. Losing them would break every code already printed.
  hostelCodesKey,
  cloudPendingKey,
  invitationsKey,
  guestsKey,
  profileKey,
  outboxKey,
];

/// A record's identity: its id when it has one, otherwise its full content.
String recordIdentity(Map<String, dynamic> r) =>
    r['id'] != null ? '${r['id']}' : r.toString();

/// Reads every record list from this device, keyed by storage key.
Future<Map<String, List<Map<String, dynamic>>>> readRecords() async {
  final store = await LocalStore.open();
  return {
    for (final book in RecordBook.values)
      for (final key in book == RecordBook.original ? recordKeys : bookKeys)
        book.key(key): store.readList(
          book.key(key),
          strict: true,
          rawKey: true,
        ),
  };
}

/// Farm records. On phones they live in secure storage, not in the records above, so they are backed up separately.
/// The farm sync queue and its version records (keys starting with monova.farm.sync) are not included: restoring an
/// old queue could resend changes that were already sent.
const farmBackupKeys = <String>[
  'monova.farm.customers',
  'monova.farm.fields',
  'monova.farm.periods',
  'monova.farm.employees',
  'monova.farm.groups',
  'monova.farm.labourjobs',
  'monova.farm.trash',
  // Older farm lists, kept so a backup from before the change still carries them.
  'monova.agri.lots',
  'monova.agri.workers',
  'monova.agri.jobs',
];

/// Reads the farm records from this device's farm storage. A saved list that cannot be read stops the backup with an
/// error: it never produces a backup that silently leaves that list out.
Future<Map<String, List<Map<String, dynamic>>>> readFarmRecords() async {
  final storage = defaultFarmStorage();
  final out = <String, List<Map<String, dynamic>>>{};
  for (final key in farmBackupKeys) {
    final raw = await storage.read(key);
    if (raw == null || raw.isEmpty) {
      out[key] = const [];
      continue;
    }
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw StateError('Saved farm data under $key is not a list.');
    }
    out[key] = [for (final m in decoded) Map<String, dynamic>.from(m as Map)];
  }
  return out;
}

/// Writes merged farm records back to this device's farm storage. Keys not in [farmBackupKeys] are ignored.
Future<void> writeFarmRecords(
  Map<String, List<Map<String, dynamic>>> records,
) async {
  final storage = defaultFarmStorage();
  for (final key in farmBackupKeys) {
    final list = records[key];
    if (list != null) await storage.write(key, jsonEncode(list));
  }
}

/// Writes record lists back to this device, keyed by storage key. Keys not in [recordKeys] are ignored.
Future<void> writeRecords(
  Map<String, List<Map<String, dynamic>>> records,
) async {
  final store = await LocalStore.open();
  for (final book in RecordBook.values) {
    for (final key in book == RecordBook.original ? recordKeys : bookKeys) {
      final raw = book.key(key);
      final list = records[raw];
      if (list != null && list.isNotEmpty) {
        await store.writeList(raw, list, rawKey: true);
      }
    }
  }
}

/// The customer book (customers, bills, payments and their edit history) from the SQLite database, as plain maps.
Future<List<Map<String, dynamic>>> readCustomerBook([
  RecordBook book = RecordBook.original,
]) async {
  final accounts = await DriftLedgerRepository(openMonovaDatabase(book))
      .loadAll();
  return [for (final a in accounts) a.toJson()];
}

/// Writes a merged customer book to the SQLite database. Pass the full list, existing records included.
Future<void> writeCustomerBook(
  List<Map<String, dynamic>> book, [
  RecordBook target = RecordBook.original,
]) async {
  final accounts = [for (final m in book) CreditAccount.fromJson(m)];
  await DriftLedgerRepository(openMonovaDatabase(target)).saveAll(accounts);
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
