import 'dart:convert';

import '../../core/credit_ledger.dart';

/// One change to send to the server, worked out from a save of the customer book.
class BookChange {
  const BookChange({
    required this.entity,
    required this.recordId,
    required this.baseVersion,
    required this.payload,
    this.deleted = false,
  });

  final String entity; // customer, bill, payment or edit
  final String recordId;
  final int baseVersion;
  final Map<String, dynamic> payload;
  final bool deleted;
}

String _day(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The fields the server keeps for a customer (names match server/src/MonovaServer/Sync.cs).
Map<String, dynamic> customerPayload(CreditAccount a) => {
      'name': a.name,
      'phone': a.phone,
      'annualRatePercent': a.annualRatePercent,
      'interestMethod': a.interestMethod,
      'creditMonths': a.creditMonths,
      'creditDays': a.creditDays,
      'partyType': a.partyType,
      'iOwe': a.iOwe,
      'compound': a.compound,
      'noteBase64': a.noteBase64,
      'noteCaption': a.noteCaption,
    };

Map<String, dynamic> billPayload(CreditBill b, String customerId) => {
      'customerId': customerId,
      'date': _day(b.date),
      'billerName': b.billerName,
      'description': b.description,
      'amountPaise': b.amountCents,
      'finalPaise': b.finalCents,
      'notes': b.notes,
    };

Map<String, dynamic> paymentPayload(CreditPayment p, String customerId) => {
      'customerId': customerId,
      'billId': p.billId.isEmpty ? null : p.billId,
      'date': _day(p.date),
      'paise': p.cents,
      'note': p.note,
    };

Map<String, dynamic> editPayload(BillEdit e, String targetKind, String targetId) => {
      'targetKind': targetKind,
      'targetId': targetId,
      'at': e.at.toUtc().toIso8601String(),
      'reason': e.reason,
      'before': e.before,
      'after': e.after,
    };

bool _same(Map<String, dynamic> a, Map<String, dynamic> b) => jsonEncode(a) == jsonEncode(b);

/// Compares the customer book before and after a save and returns what to queue, in the order the server must apply it
/// (customers before their bills and payments; deletes of bills and payments before their customer).
///
/// [versions] holds the version the phone last saw for each record, keyed "entity|id" (missing means 0).
/// [editIds] receives the new id for each new edit, keyed "kind|targetId|index". Edits are only ever added.
List<BookChange> diffCustomerBook({
  required List<CreditAccount> before,
  required List<CreditAccount> after,
  required Map<String, int> versions,
  required String Function() newId,
  required Map<String, String> editIds,
}) {
  int versionOf(String entity, String id) => versions['$entity|$id'] ?? 0;
  final changes = <BookChange>[];

  final oldById = {for (final a in before) a.id: a};
  final newIds = {for (final a in after) a.id};

  // Customers removed from the book: their bills and payments first, then the customer.
  for (final old in before) {
    if (newIds.contains(old.id)) continue;
    for (final b in old.bills) {
      changes.add(BookChange(entity: 'bill', recordId: b.id, baseVersion: versionOf('bill', b.id), payload: const {}, deleted: true));
    }
    for (final p in old.payments) {
      changes.add(BookChange(entity: 'payment', recordId: p.id, baseVersion: versionOf('payment', p.id), payload: const {}, deleted: true));
    }
    changes.add(BookChange(entity: 'customer', recordId: old.id, baseVersion: versionOf('customer', old.id), payload: const {}, deleted: true));
  }

  for (final a in after) {
    final old = oldById[a.id];

    final cp = customerPayload(a);
    if (old == null || !_same(customerPayload(old), cp)) {
      changes.add(BookChange(entity: 'customer', recordId: a.id, baseVersion: old == null ? 0 : versionOf('customer', a.id), payload: cp));
    }

    final oldBills = {for (final b in old?.bills ?? const <CreditBill>[]) b.id: b};
    final newBillIds = {for (final b in a.bills) b.id};
    for (final b in a.bills) {
      final ob = oldBills[b.id];
      final bp = billPayload(b, a.id);
      if (ob == null || !_same(billPayload(ob, a.id), bp)) {
        changes.add(BookChange(entity: 'bill', recordId: b.id, baseVersion: ob == null ? 0 : versionOf('bill', b.id), payload: bp));
      }
    }
    for (final ob in oldBills.values) {
      if (!newBillIds.contains(ob.id)) {
        changes.add(BookChange(entity: 'bill', recordId: ob.id, baseVersion: versionOf('bill', ob.id), payload: const {}, deleted: true));
      }
    }

    final oldPayments = {for (final p in old?.payments ?? const <CreditPayment>[]) p.id: p};
    final newPaymentIds = {for (final p in a.payments) p.id};
    for (final p in a.payments) {
      final op = oldPayments[p.id];
      final pp = paymentPayload(p, a.id);
      if (op == null || !_same(paymentPayload(op, a.id), pp)) {
        changes.add(BookChange(entity: 'payment', recordId: p.id, baseVersion: op == null ? 0 : versionOf('payment', p.id), payload: pp));
      }
    }
    for (final op in oldPayments.values) {
      if (!newPaymentIds.contains(op.id)) {
        changes.add(BookChange(entity: 'payment', recordId: op.id, baseVersion: versionOf('payment', op.id), payload: const {}, deleted: true));
      }
    }

    // History: only the edits that were not there before are new.
    for (final b in a.bills) {
      final oldCount = oldBills[b.id]?.edits.length ?? 0;
      for (var i = oldCount; i < b.edits.length; i++) {
        final id = newId();
        editIds['bill|${b.id}|$i'] = id;
        changes.add(BookChange(entity: 'edit', recordId: id, baseVersion: 0, payload: editPayload(b.edits[i], 'bill', b.id)));
      }
    }
    for (final p in a.payments) {
      final oldCount = oldPayments[p.id]?.edits.length ?? 0;
      for (var i = oldCount; i < p.edits.length; i++) {
        final id = newId();
        editIds['payment|${p.id}|$i'] = id;
        changes.add(BookChange(entity: 'edit', recordId: id, baseVersion: 0, payload: editPayload(p.edits[i], 'payment', p.id)));
      }
    }
  }
  return changes;
}
