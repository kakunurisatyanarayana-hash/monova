import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/data/db/customer_book_changes.dart';
import 'package:monova_app/data/db/drift_ledger_repository.dart';
import 'package:monova_app/data/db/monova_database.dart';
import 'package:monova_app/data/db/outbox_repository.dart';

CreditAccount account({
  String id = 'c1',
  String name = 'Ravi',
  List<CreditBill> bills = const [],
  List<CreditPayment> payments = const [],
}) =>
    CreditAccount(id: id, name: name, phone: '', annualRatePercent: 24, compound: false, bills: bills, payments: payments);

CreditBill bill({String id = 'b1', int cents = 100000, List<BillEdit> edits = const []}) => CreditBill(
      id: id,
      date: DateTime(2026, 1, 5),
      billerName: 'Ravi',
      description: 'Urea',
      amountCents: cents,
      finalCents: cents,
      notes: '',
      edits: edits,
    );

CreditPayment payment({String id = 'p1', String billId = 'b1', List<BillEdit> edits = const []}) => CreditPayment(
      id: id,
      date: DateTime(2026, 2, 1),
      cents: 30000,
      note: 'Part',
      billId: billId,
      edits: edits,
    );

BillEdit edit(String reason) => BillEdit(at: DateTime.utc(2026, 1, 6, 10), reason: reason, before: 'old', after: 'new');

List<BookChange> diff({
  List<CreditAccount> before = const [],
  required List<CreditAccount> after,
  Map<String, int> versions = const {},
  Map<String, String>? editIds,
}) {
  var n = 0;
  return diffCustomerBook(
    before: before,
    after: after,
    versions: versions,
    newId: () => 'edit-${++n}',
    editIds: editIds ?? <String, String>{},
  );
}

void main() {
  test('a new customer with a bill is queued as a customer then a bill, both new', () {
    final changes = diff(after: [account(bills: [bill()])]);
    expect(changes.map((c) => c.entity), ['customer', 'bill']);
    expect(changes.every((c) => c.baseVersion == 0), isTrue);
    expect(changes.last.payload['amountPaise'], 100000);
    expect(changes.last.payload['date'], '2026-01-05');
  });

  test('saving the same book again queues nothing', () {
    final book = [account(bills: [bill()], payments: [payment()])];
    expect(diff(before: book, after: book), isEmpty);
  });

  test('a changed customer carries the version the phone last saw', () {
    final changes = diff(
      before: [account(name: 'Ravi')],
      after: [account(name: 'Ravi K')],
      versions: {'customer|c1': 3},
    );
    expect(changes.single.entity, 'customer');
    expect(changes.single.baseVersion, 3);
    expect(changes.single.payload['name'], 'Ravi K');
  });

  test('a removed customer queues its bills and payments as deletes before the customer', () {
    final changes = diff(
      before: [account(bills: [bill()], payments: [payment()])],
      after: const [],
      versions: {'bill|b1': 2, 'payment|p1': 1, 'customer|c1': 4},
    );
    expect(changes.map((c) => '${c.entity}:${c.deleted}'), ['bill:true', 'payment:true', 'customer:true']);
    expect(changes.last.baseVersion, 4);
  });

  test('a new edit on an existing bill is queued once, with its own id', () {
    final before = [account(bills: [bill(edits: [edit('First change here')])])];
    final after = [account(bills: [bill(edits: [edit('First change here'), edit('Second change here')])])];
    final ids = <String, String>{};
    final changes = diff(before: before, after: after, versions: {'bill|b1': 1}, editIds: ids);
    expect(changes.single.entity, 'edit');
    expect(changes.single.baseVersion, 0);
    expect(changes.single.payload['reason'], 'Second change here');
    expect(ids['bill|b1|1'], changes.single.recordId);
  });

  test('a payment without a bill is sent with no bill id', () {
    final changes = diff(after: [account(payments: [payment(billId: '')])]);
    final p = changes.firstWhere((c) => c.entity == 'payment');
    expect(p.payload['billId'], isNull);
  });

  outboxOnSave();
}

void outboxOnSave() {
  late MonovaDatabase db;
  late DriftLedgerRepository repo;

  setUp(() {
    db = MonovaDatabase(NativeDatabase.memory());
    repo = DriftLedgerRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('a save queues the new customer and bill; saving again with no change queues nothing more', () async {
    await repo.saveAll([account(bills: [bill()])]);
    expect(await OutboxRepository(db).pendingCount(), 2);

    await repo.saveAll([account(bills: [bill()])]);
    expect(await OutboxRepository(db).pendingCount(), 2);
  });

  test('a new payment and a new edit are queued on the next save', () async {
    await repo.saveAll([account(bills: [bill()])]);
    await repo.saveAll([
      account(
        bills: [bill(edits: [edit('Wrong amount written')])],
        payments: [payment()],
      ),
    ]);
    final rows = await OutboxRepository(db).pending();
    expect(rows.map((r) => r.entity), containsAll(['customer', 'bill', 'payment', 'edit']));
    expect(rows.where((r) => r.entity == 'edit').single.recordId, matches(RegExp(r'^[0-9a-f-]{36}$')));
  });
}
