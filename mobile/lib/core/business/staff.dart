import 'dart:math';

import '../local_store.dart';
import 'operations.dart';

const staffKey = 'monova.staff.v1';
String monthKey(DateTime day) =>
    '${day.year}-${day.month.toString().padLeft(2, '0')}';
String leaveDay(DateTime day) =>
    '${monthKey(day)}-${day.day.toString().padLeft(2, '0')}';

/// All amounts are in paise. Leave has one entry per calendar day.
/// Rates and deductions are entered by the employer, never inferred from law.
class PayMonth {
  PayMonth(this.staff, this.date);
  final RowData staff;
  final DateTime date;
  String get key => monthKey(date);
  RowData get data => staff['months']?[key] ?? <String, dynamic>{};
  bool get closed => data['paidAt'] != null;
  int get base => data['base'] ?? staff['base'];
  int get rate => data['rate'] ?? staff['rate'];
  int get bonus => data['bonus'] ?? 0;
  int get cut => data['cut'] ?? 0;
  RowData get leave => data['leave'] ?? <String, dynamic>{};
  int get unpaid => leave.values.where((v) => v['paid'] == false).length;
  int get deduction => cut + rate * unpaid;
  int get net => base + bonus - deduction;
  RowData change(RowData fields, {bool settle = false}) {
    if (closed) throw StateError('paid');
    final next = {'base': base, 'rate': rate, ...data, ...fields};
    final months = <String, dynamic>{...?staff['months'], key: next};
    final updated = {...staff, 'months': months};
    final pay = PayMonth(updated, date);
    if ([pay.base, pay.rate, pay.cut, pay.bonus].any((v) => v < 0)) {
      throw StateError('amount');
    }
    if (settle) {
      if (pay.pending.isNotEmpty || pay.net < 0) throw StateError('amount');
      next['paidAt'] = DateTime.now().toIso8601String();
      next['paid'] = pay.net;
    }
    return updated;
  }

  List<RowData> get corrections =>
      List<RowData>.from(data['corrections'] ?? []);
  RowData correct({required int paid, required String reason}) {
    final prior = data['paid'];
    if (!closed ||
        prior is! int ||
        paid < 0 ||
        paid > 9007199254740991 ||
        paid == prior ||
        reason.trim().isEmpty) {
      throw StateError('amount');
    }
    final updated = {
      ...data,
      'paid': paid,
      'corrections': [
        ...corrections,
        {
          'before': prior,
          'after': paid,
          'reason': reason.trim(),
          'at': DateTime.now().toIso8601String(),
        },
      ],
    };
    return {
      ...staff,
      'months': <String, dynamic>{...staff['months'], key: updated},
    };
  }

  int get recorded => closed ? data['paid'] ?? net : net;
  List<RowData> get requests => List<RowData>.from(data['requests'] ?? []);
  Iterable<RowData> get pending =>
      requests.where((r) => r['status'] == 'pending');
  RowData request(
    DateTime from,
    DateTime to,
    bool paid,
    String reason,
    String actor,
  ) {
    final days = <String>[];
    if (monthKey(from) != key ||
        monthKey(to) != key ||
        to.isBefore(from) ||
        reason.trim().isEmpty) {
      throw StateError('date');
    }
    for (var i = from.day; i <= to.day; i++) {
      final d = leaveDay(DateTime(from.year, from.month, i));
      if (leave.containsKey(d) || pending.any((r) => r['days'].contains(d))) {
        throw StateError('duplicate');
      }
      days.add(d);
    }
    return change({
      'requests': [
        ...requests,
        {
          'days': days,
          'paid': paid,
          'reason': reason.trim(),
          'by': actor,
          'status': 'pending',
          'at': DateTime.now().toIso8601String(),
        },
      ],
    });
  }

  RowData decide(int index, bool approved, String actor) {
    final list = requests;
    final r = list[index];
    if (r['status'] != 'pending' ||
        actor.isEmpty ||
        (actor != 'local' && actor == r['by'])) {
      throw StateError('stale');
    }
    final days = {...leave};
    if (approved) {
      for (final d in r['days']) {
        if (days.containsKey(d)) {
          throw StateError('duplicate');
        }
        days[d] = {'paid': r['paid'], 'note': r['reason'], 'approvedBy': actor};
      }
    }
    list[index] = {
      ...r,
      'status': approved ? 'approved' : 'rejected',
      'decisionBy': actor,
      'decisionAt': DateTime.now().toIso8601String(),
    };
    return change({'requests': list, 'leave': days});
  }

  RowData setLeave(DateTime day, {bool? paid, String note = ''}) {
    if (monthKey(day) != key) throw StateError('date');
    if (pending.any((r) => r['days'].contains(leaveDay(day)))) {
      throw StateError('duplicate');
    }
    final days = {...leave};
    if (paid == null) {
      days.remove(leaveDay(day));
    } else {
      days[leaveDay(day)] = {'paid': paid, 'note': note.trim()};
    }
    return change({'leave': days});
  }
}

class StaffStore {
  static bool _writing = false;
  static Future<List<RowData>> load() async =>
      (await LocalStore.open()).readList(staffKey, strict: true);
  static Future<void> save(RowData row) async {
    if (_writing) throw StateError('busy');
    _writing = true;
    try {
      final store = await LocalStore.open();
      final all = store.readList(staffKey, strict: true);
      final i = all.indexWhere((r) => r['id'] == row['id']);
      if ((i < 0 ? 0 : all[i]['rev']) != (row['rev'] ?? 0)) {
        throw StateError('stale');
      }
      final code = row['code'].toString().trim().toLowerCase();
      if (code.isEmpty ||
          row['name'].toString().trim().isEmpty ||
          all.any(
            (r) =>
                r['id'] != row['id'] &&
                r['code'].toString().trim().toLowerCase() == code,
          )) {
        throw StateError('duplicate');
      }
      final next = {
        ...row,
        'rev': (row['rev'] ?? 0) + 1,
        'id':
            row['id'] ??
            '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}',
      };
      if (i < 0) {
        all.add(next);
      } else {
        all[i] = next;
      }
      await store.writeList(staffKey, all);
    } finally {
      _writing = false;
    }
  }
}
