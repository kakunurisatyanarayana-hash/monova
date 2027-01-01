import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/credit_ledger.dart';
import '../ledger_repository.dart';
import 'customer_book_changes.dart';
import 'monova_database.dart';
import 'outbox_repository.dart';

/// The customer book stored in the SQLite tables. Same behaviour as the key-value version, but relational.
/// Save replaces each row by id (upsert) and removes rows that are no longer present, in one transaction.
/// Edit history is append-only: a saved edit is never changed or removed by a save.
class DriftLedgerRepository implements LedgerRepository {
  DriftLedgerRepository(this.db);

  final MonovaDatabase db;

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  DateTime _day(String iso) => dateOnly(DateTime.parse(iso));

  @override
  Future<List<CreditAccount>> loadAll() async {
    final customers = await db.select(db.customers).get();
    final bills =
        await (db.select(db.bills)..orderBy([
              (b) => OrderingTerm.asc(b.date),
              (b) => OrderingTerm.asc(b.id),
            ]))
            .get();
    final payments =
        await (db.select(db.payments)..orderBy([
              (p) => OrderingTerm.asc(p.date),
              (p) => OrderingTerm.asc(p.id),
            ]))
            .get();
    final edits = await (db.select(
      db.edits,
    )..orderBy([(e) => OrderingTerm.asc(e.at)])).get();

    final editsByTarget = <String, List<BillEdit>>{};
    final paymentEdits = <String, List<BillEdit>>{};
    for (final e in edits) {
      final edit = BillEdit(
        at: DateTime.parse(e.at),
        reason: e.reason,
        before: e.before,
        after: e.after,
      );
      if (e.targetKind == 'bill') {
        editsByTarget.putIfAbsent(e.targetId, () => []).add(edit);
      } else {
        paymentEdits.putIfAbsent(e.targetId, () => []).add(edit);
      }
    }

    final billsByCustomer = <String, List<CreditBill>>{};
    for (final b in bills) {
      billsByCustomer
          .putIfAbsent(b.customerId, () => [])
          .add(
            CreditBill(
              id: b.id,
              date: _day(b.date),
              billerName: b.billerName,
              description: b.description,
              amountCents: b.amountCents,
              finalCents: b.finalCents,
              notes: b.notes,
              edits: editsByTarget[b.id] ?? const [],
            ),
          );
    }
    final paymentsByCustomer = <String, List<CreditPayment>>{};
    for (final p in payments) {
      paymentsByCustomer
          .putIfAbsent(p.customerId, () => [])
          .add(
            CreditPayment(
              id: p.id,
              date: _day(p.date),
              cents: p.cents,
              note: p.note,
              billId: p.billId ?? '',
              edits: paymentEdits[p.id] ?? const [],
            ),
          );
    }

    return [
      for (final c in customers)
        CreditAccount(
          id: c.id,
          name: c.name,
          phone: c.phone,
          annualRatePercent: c.annualRatePercent,
          compound: c.compound,
          iOwe: c.iOwe,
          interestMethod: c.interestMethod,
          creditMonths: c.creditMonths,
          creditDays: c.creditDays,
          partyType: c.partyType,
          noteBase64: c.noteBase64,
          noteCaption: c.noteCaption,
          bills: billsByCustomer[c.id] ?? const [],
          payments: paymentsByCustomer[c.id] ?? const [],
        ),
    ];
  }

  /// A null original inserts, a null replacement deletes. Refuse stale forms
  /// and preserve other accounts changed while the editor was open.
  Future<List<CreditAccount>?> changeAccount(
    CreditAccount? original,
    CreditAccount? replacement,
  ) async {
    final id = original?.id ?? replacement?.id;
    if (id == null || (replacement != null && replacement.id != id)) {
      throw ArgumentError('Invalid customer identity');
    }
    return db.transaction(() async {
      final rows = await loadAll();
      final index = rows.indexWhere((row) => row.id == id);
      if (original == null) {
        if (index >= 0) return null;
        rows.add(replacement!);
      } else {
        if (index < 0 ||
            jsonEncode(rows[index].toJson()) != jsonEncode(original.toJson())) {
          return null;
        }
        if (replacement == null) {
          rows.removeAt(index);
        } else {
          rows[index] = replacement;
        }
      }
      await saveAll(rows);
      return loadAll();
    });
  }

  @override
  Future<void> saveAll(List<CreditAccount> accounts) async {
    await db.transaction(() async {
      // Work out what changed before writing, so every change is queued for the server in the same transaction.
      final before = await loadAll();
      final versions = <String, int>{
        for (final c in await db.select(db.customers).get()) 'customer|${c.id}': c.version,
        for (final b in await db.select(db.bills).get()) 'bill|${b.id}': b.version,
        for (final p in await db.select(db.payments).get()) 'payment|${p.id}': p.version,
      };
      final editIds = <String, String>{};
      final changes = diffCustomerBook(
        before: before,
        after: accounts,
        versions: versions,
        newId: () => newEventId(),
        editIds: editIds,
      );

      final customerIds = <String>{};
      final billIds = <String>{};
      final paymentIds = <String>{};

      for (final a in accounts) {
        customerIds.add(a.id);
        await db
            .into(db.customers)
            .insertOnConflictUpdate(
              CustomersCompanion(
                id: Value(a.id),
                name: Value(a.name),
                phone: Value(a.phone),
                annualRatePercent: Value(a.annualRatePercent),
                interestMethod: Value(a.interestMethod),
                creditMonths: Value(a.creditMonths),
                creditDays: Value(a.creditDays),
                partyType: Value(a.partyType),
                noteBase64: Value(a.noteBase64),
                noteCaption: Value(a.noteCaption),
                iOwe: Value(a.iOwe),
                compound: Value(a.compound),
              ),
            );

        for (final b in a.bills) {
          billIds.add(b.id);
          await db
              .into(db.bills)
              .insertOnConflictUpdate(
                BillsCompanion(
                  id: Value(b.id),
                  customerId: Value(a.id),
                  date: Value(_iso(b.date)),
                  billerName: Value(b.billerName),
                  description: Value(b.description),
                  amountCents: Value(b.amountCents),
                  finalCents: Value(b.finalCents),
                  notes: Value(b.notes),
                ),
              );
          for (var i = 0; i < b.edits.length; i++) {
            // Existing edits already have durable IDs. Re-inserting them
            // with positional IDs duplicates history on unrelated saves.
            final editId = editIds['bill|${b.id}|$i'];
            if (editId == null) continue;
            final e = b.edits[i];
            await db
                .into(db.edits)
                .insertOnConflictUpdate(
                  EditsCompanion(
                    id: Value(editId),
                    targetKind: const Value('bill'),
                    targetId: Value(b.id),
                    at: Value(e.at.toIso8601String()),
                    reason: Value(e.reason),
                    before: Value(e.before),
                    after: Value(e.after),
                  ),
                );
          }
        }

        for (final p in a.payments) {
          paymentIds.add(p.id);
          await db
              .into(db.payments)
              .insertOnConflictUpdate(
                PaymentsCompanion(
                  id: Value(p.id),
                  customerId: Value(a.id),
                  billId: Value(p.billId.isEmpty ? null : p.billId),
                  date: Value(_iso(p.date)),
                  cents: Value(p.cents),
                  note: Value(p.note),
                ),
              );
          for (var i = 0; i < p.edits.length; i++) {
            // Existing edits already have durable IDs. Re-inserting them
            // with positional IDs duplicates history on unrelated saves.
            final editId = editIds['payment|${p.id}|$i'];
            if (editId == null) continue;
            final e = p.edits[i];
            await db
                .into(db.edits)
                .insertOnConflictUpdate(
                  EditsCompanion(
                    id: Value(editId),
                    targetKind: const Value('payment'),
                    targetId: Value(p.id),
                    at: Value(e.at.toIso8601String()),
                    reason: Value(e.reason),
                    before: Value(e.before),
                    after: Value(e.after),
                  ),
                );
          }
        }
      }

      // Remove rows that are no longer in the list. Payments and bills are removed, edit history is kept.
      await (db.delete(
        db.payments,
      )..where((p) => p.id.isNotIn(paymentIds.toList()))).go();
      await (db.delete(
        db.bills,
      )..where((b) => b.id.isNotIn(billIds.toList()))).go();
      await (db.delete(
        db.customers,
      )..where((c) => c.id.isNotIn(customerIds.toList()))).go();

      // Queue the changes for the server. They go in the same transaction, so nothing is saved without being queued.
      final outbox = OutboxRepository(db);
      for (final c in changes) {
        await outbox.add(
          entity: c.entity,
          recordId: c.recordId,
          baseVersion: c.baseVersion,
          payload: c.payload,
          deleted: c.deleted,
        );
      }
    });
  }
}
