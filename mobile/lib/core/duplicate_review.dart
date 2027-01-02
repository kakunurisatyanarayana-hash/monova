import 'dart:convert';

import 'business/dining.dart';
import 'business/menu.dart';
import 'business/operations.dart';
import 'business/staff.dart';
import 'credit_ledger.dart';
import 'entry_store.dart';
import 'fees/fee_store.dart';
import 'format.dart';
import 'i18n.dart';
import 'local_store.dart';
import 'property_store.dart' as stays;

String _key(String value) =>
    value.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
String _day(DateTime value) => dateOnly(value).toIso8601String();
String _amount(DateTime date, int cents) =>
    '${dayLabel(date)} · ${money(cents / 100)}';

/// A candidate is a repeated signature, never a decision to merge records.
/// Scope identifiers are kept in memory only, separate from display labels.
class ReviewSection {
  ReviewSection(this.title);
  final String title;
  final _seen = <String, String>{};
  final groups = <String, List<String>>{};
  bool failed = false;
  int checked = 0;
  void check(List<Object?> signature, String label) {
    checked++;
    final key = jsonEncode(signature);
    final previous = _seen[key];
    if (previous == null) {
      _seen[key] = label;
    } else {
      (groups[key] ??= [previous]).add(label);
    }
  }

  Future<void> read(Future<void> Function() scan) async {
    try {
      await scan();
    } catch (_) {
      failed = true;
      groups.clear();
    } finally {
      _seen.clear();
    }
  }
}

Future<List<ReviewSection>> reviewLocalRecords({
  Future<List<CreditAccount>> Function() accounts = CreditLedgerStore.load,
}) async {
  final result = <ReviewSection>[];
  Future<void> section(
    String key,
    Future<void> Function(ReviewSection) scan,
  ) async {
    final section = ReviewSection(key);
    await section.read(() => scan(section));
    result.add(section);
  }

  await section('ux_people', (r) async {
    for (final a in await accounts()) {
      final name = _key(a.name);
      final phone = a.phone.replaceAll(RegExp(r'[^0-9]'), '');
      if (name.isNotEmpty) {
        r.check(
          ['person', a.iOwe, name, phone],
          '${tr(a.iOwe ? 'ledger_led_supplier' : 'ledger_led_customer')} · ${a.name}',
        );
      }
      void history(String kind, String id, List<BillEdit> edits) {
        for (final edit in edits) {
          r.check(
            ['edit', a.id, kind, id, edit.toJson()],
            '${a.name} · ${tr('ledger_led_activity')} · ${tr(kind)} · ${dayLabel(edit.at)}',
          );
        }
      }

      for (final b in a.bills) {
        r.check(
          [
            'bill',
            a.id,
            _day(b.date),
            b.amountCents,
            b.finalCents,
            _key(b.billerName),
            _key(b.description),
            _key(b.notes),
          ],
          '${a.name} · ${tr('ledger_led_bill_word')} · ${_amount(b.date, b.finalCents)} · ${b.description}',
        );
        history('ledger_led_bill_word', b.id, b.edits);
      }
      for (final p in a.payments) {
        r.check(
          ['payment', a.id, p.billId, _day(p.date), p.cents, _key(p.note)],
          '${a.name} · ${tr('ledger_led_payment_word')} · ${_amount(p.date, p.cents)}',
        );
        history('ledger_led_payment_word', p.id, p.edits);
      }
    }
  });
  await section('money_income_spending', (r) async {
    final store = await LocalStore.open();
    for (final row in store.readList(entriesKey, strict: true)) {
      final e = MoneyEntry.fromJson(row);
      r.check([
        e.income,
        _day(e.date),
        e.cents,
        _key(e.category),
        _key(e.title),
        _key(e.notes),
      ], '${e.title} · ${e.category} · ${_amount(e.date, e.cents)}');
    }
  });
  await section('fee_title_plans', (r) async {
    for (final plan in await FeeStore.loadPlans()) {
      final names = {for (final s in plan.students) s.id: s.displayName};
      for (final s in plan.students) {
        if (s.roll.trim().isEmpty) continue;
        r.check([
          'student',
          plan.id,
          s.groupKey,
          s.sectionKey,
          _key(s.roll),
        ], '${plan.name} · ${s.displayName}');
      }
      for (final item in plan.items) {
        r.check(
          [
            'fee',
            plan.id,
            item.studentId,
            item.feeTypeId,
            item.period,
            _key(item.title),
            item.amountPaise,
            _day(item.dueDate),
          ],
          '${plan.name} · ${names[item.studentId] ?? item.studentId} · ${item.title} · ${_amount(item.dueDate, item.amountPaise)}',
        );
      }
      for (final p in plan.payments) {
        r.check(
          [
            'payment',
            plan.id,
            p.studentId,
            _day(p.date),
            p.paise,
            _key(p.payerName),
            [
              for (final a in p.allocations) [a.feeItemId, a.paise],
            ],
          ],
          '${plan.name} · ${names[p.studentId] ?? p.studentId} · ${tr('ledger_led_payment_word')} · ${_amount(p.date, p.paise)}',
        );
      }
    }
  });
  await section('trade_billing', (r) async {
    for (final t in await DiningStore.load()) {
      final serial = _key(t.serial);
      final ref = t.paymentRef.trim();
      final label = '${t.business} ${t.serial} · ${money(t.total / 100)}';
      if (serial.isNotEmpty) {
        r.check(['invoice', _key(t.business), t.gstin, serial], label);
      }
      if (ref.isNotEmpty) r.check(['reference', t.payee, ref], label);
    }
  });
  await section('trade_menu', (r) async {
    for (final l in await FoodMenuStore.load()) {
      r.check([
        _key(l.name),
        l.price,
        l.gst,
      ], '${l.name} · ${money(l.price / 100)}');
    }
  });
  await section('ledger_svc_sec_property', (r) async {
    final store = await LocalStore.open();
    final names = <String, String>{};
    for (final raw in store.readList(stays.propertiesKey, strict: true)) {
      final p = stays.Property.fromJson(raw);
      names[p.id] = p.name;
    }
    final rooms = <String, String>{};
    for (final raw in store.readList(stays.roomsKey, strict: true)) {
      final room = stays.Room.fromJson(raw);
      final label =
          '${names[room.propertyId] ?? room.propertyId} · ${tr('home_room')} ${room.number}';
      rooms[room.id] = label;
      r.check(['room', room.propertyId, room.floor, _key(room.number)], label);
    }
    for (final raw in store.readList(stays.paymentsKey, strict: true)) {
      final p = stays.Payment.fromJson(raw);
      r.check(
        [
          'payment',
          p.kind,
          p.propertyId,
          p.roomId,
          p.tenancyId,
          p.personId,
          _day(p.date),
          p.amountCents,
          p.method,
          p.periodLabel,
          p.reference,
          p.category,
          p.note,
        ],
        '${rooms[p.roomId] ?? names[p.propertyId] ?? p.propertyId} · ${_amount(p.date, p.amountCents)}',
      );
    }
  });
  await section('staff_title', (r) async {
    for (final row in await StaffStore.load()) {
      final code = _key(row['code'] as String);
      if (code.isNotEmpty) r.check([code], '${row['name']} · ${row['code']}');
    }
  });
  await section('desk_title', (r) async {
    final store = await LocalStore.open();
    for (final raw in store.readList(operationsKey, strict: true)) {
      final e = DeskEvent(raw);
      if (e.id.isNotEmpty) r.check([e.desk.name, e.id], e.label);
    }
  });
  return result;
}
