import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/customer_book_backup.dart';
import 'package:monova_app/core/record_backup.dart';

CreditAccount customer({
  required String id,
  String name = 'Ravi',
  List<CreditBill> bills = const [],
  List<CreditPayment> payments = const [],
}) =>
    CreditAccount(
      id: id,
      name: name,
      phone: '',
      annualRatePercent: 24,
      compound: false,
      bills: bills,
      payments: payments,
    );

CreditBill bill(String id, int cents) => CreditBill(
      id: id,
      date: DateTime(2026, 1, 5),
      billerName: 'Ravi',
      description: 'Urea',
      amountCents: cents,
      finalCents: cents,
      notes: '',
      edits: const [],
    );

void main() {
  test('a customer that only the backup has is added with its bills and payments', () {
    final incoming = customer(id: 'c2', name: 'Asha', bills: [bill('b1', 500)]);
    final (merged, added) = mergeCustomerBooks([customer(id: 'c1')], [incoming]);
    expect(merged.map((a) => a.name), ['Asha', 'Ravi'], reason: 'sorted by name');
    expect(merged.firstWhere((a) => a.id == 'c2').bills.single.id, 'b1');
    expect(added, 2);
  });

  test('a customer on both sides keeps its own details and gains only the missing bills', () {
    final here = customer(id: 'c1', name: 'Ravi', bills: [bill('b1', 100)]);
    final there = customer(id: 'c1', name: 'Changed name elsewhere', bills: [bill('b1', 100), bill('b2', 200)]);
    final (merged, added) = mergeCustomerBooks([here], [there]);
    expect(merged.single.name, 'Ravi');
    expect(merged.single.bills.map((b) => b.id), ['b1', 'b2']);
    expect(added, 1);
  });

  test('merging the same backup twice adds nothing the second time', () {
    final backup = [customer(id: 'c1', bills: [bill('b1', 100)], payments: const [])];
    final (once, _) = mergeCustomerBooks(const [], backup);
    final (twice, added) = mergeCustomerBooks(once, backup);
    expect(twice.single.bills.length, 1);
    expect(added, 0);
  });

  test('nothing on this phone is removed by a merge', () {
    final here = [customer(id: 'c1', bills: [bill('b1', 100)]), customer(id: 'c9', name: 'Only here')];
    final (merged, _) = mergeCustomerBooks(here, [customer(id: 'c1', bills: [bill('b2', 50)])]);
    expect(merged.map((a) => a.id), containsAll(['c1', 'c9']));
    expect(merged.firstWhere((a) => a.id == 'c1').bills.map((b) => b.id), ['b1', 'b2']);
  });

  test('the backup covers the hostel codes, the personal credit manager and the customer book\'s legacy key', () {
    expect(recordKeys, containsAll(['monova.hostelCodes', 'monova.personal.credit', 'monova.ledger', 'monova.property.complaints', 'monova.cloud.pendingComplaints']));
  });
}
