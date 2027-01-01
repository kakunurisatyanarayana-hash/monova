import 'dart:math';

import '../local_store.dart';
import 'operations.dart';
import 'salary_tax.dart';

const staffKey = 'monova.staff.v1';
String monthKey(DateTime day) =>
    '${day.year}-${day.month.toString().padLeft(2, '0')}';
String leaveDay(DateTime day) =>
    '${monthKey(day)}-${day.day.toString().padLeft(2, '0')}';

/// All amounts are in paise. Leave has one entry per calendar day.
/// An employer elects coverage from a specific pay month.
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
  RowData get policy {
    if (data['policy'] != null) return data['policy'];
    if (closed) return {};
    final rules = Map<String, dynamic>.from(staff['policies'] ?? {});
    final keys = rules.keys.where((k) => k.compareTo(key) <= 0).toList()
      ..sort();
    return keys.isEmpty ? {} : rules[keys.last];
  }

  RowData configure(RowData settings, RowData monthly) {
    if (closed) throw StateError('paid');
    final changed = change({'wages': monthly});
    return {
      ...changed,
      'policies': <String, dynamic>{...?staff['policies'], key: settings},
    };
  }

  int get earned => max(0, base - rate * unpaid);
  int get gross => max(0, base + bonus - rate * unpaid);
  int wage(String field, int fallback) => data['wages']?[field] ?? fallback;
  // Rates are basis points. Calculate in integer paise and round once.
  static int contribution(int paise, int bp, int offset) {
    final n =
        (BigInt.from(paise) * BigInt.from(bp) + BigInt.from(offset)) ~/
        BigInt.from(1000000);
    return n.toInt() * 100;
  }

  Map<String, int> get lines {
    if (data['statutory'] != null) {
      return Map<String, int>.from(data['statutory']);
    }
    final pf = policy['pf'] ?? 'off';
    final capped = pf == '12' || pf == '10';
    final pfBase = wage('pf', earned);
    final pt = wage('pt', gross);
    return {
      if (pf != 'off')
        'EPF': contribution(
          capped ? min(1500000, pfBase) : pfBase,
          pf == '10' || pf == '10full' ? 1000 : 1200,
          500000,
        ),
      if (policy['esi'] == 'yes')
        'ESI': contribution(wage('esi', gross), 75, 999999),
      if (policy['esi'] == 'exempt') 'ESI': 0,
      if ((policy['pt'] ?? 'off') != 'off')
        'PT': SalaryTax.profession(policy['pt'], pt, date)
      else if (wage('manual', 0) > 0)
        'PT': wage('manual', 0),
      if (automatic)
        'TDS': SalaryTax.installment(
          taxPlan['annual'],
          withheld,
          SalaryTax.months(date),
        )
      else if (wage('tds', 0) > 0)
        'TDS': wage('tds', 0),
    };
  }

  int get taxYear => SalaryTax.year(date);
  RowData get taxPlan =>
      policy['tax']?['year'] == taxYear ? policy['tax'] : <String, dynamic>{};
  int get withheld {
    if (data['priorTax'] != null) return data['priorTax'];
    int total = taxPlan['outside'] ?? 0;
    for (final item in Map<String, dynamic>.from(
      staff['months'] ?? {},
    ).entries) {
      if (item.key.compareTo(key) < 0 &&
          item.value['paidAt'] != null &&
          SalaryTax.year(DateTime.parse('${item.key}-01')) == taxYear) {
        total +=
            (item.value['statutory']?['TDS'] ??
                    item.value['wages']?['tds'] ??
                    0)
                as int;
      }
    }
    return total;
  }

  bool get automatic => taxPlan['annual'] != null;
  bool get expired => policy['tax'] != null && !automatic;
  bool get laterPaid =>
      Map<String, dynamic>.from(staff['months'] ?? {}).entries.any(
        (e) =>
            e.key.compareTo(key) > 0 &&
            e.value['paidAt'] != null &&
            SalaryTax.year(DateTime.parse('${e.key}-01')) == taxYear,
      );
  bool get needsReview =>
      !closed && (expired || automatic && (laterPaid || wage('tds', 0) > 0));
  Map<String, int> get employer {
    if (data['employer'] != null) {
      return Map<String, int>.from(data['employer']);
    }
    if (closed) return {};
    final pf = policy['companyPf'] ?? 'off';
    final basis = wage('pf', earned);
    return {
      if (pf != 'off')
        'EPF + EPS': contribution(
          pf == '10' || pf == '12' ? min(1500000, basis) : basis,
          pf == '10' || pf == '10full' ? 1000 : 1200,
          500000,
        ),
      if (policy['insurance'] == 'yes')
        'EDLI': contribution(min(1500000, basis), 50, 500000),
      if (policy['companyEsi'] == 'yes')
        'ESI': contribution(wage('esi', gross), 325, 999999),
    };
  }

  int get companyTotal => employer.values.fold<int>(0, (a, b) => a + b);

  int get deduction =>
      cut + rate * unpaid + lines.values.fold<int>(0, (a, b) => a + b);
  RowData get slip => {
    'month': key,
    'base': base,
    'bonus': bonus,
    'unpaid': rate * unpaid,
    'cut': cut,
    'lines': lines,
    'net': net,
    'paid': recorded,
    'paidAt': data['paidAt'],
  };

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
      if (pay.needsReview || pay.pending.isNotEmpty || pay.net < 0) {
        throw StateError('amount');
      }
      next['employer'] = pay.employer;
      next['priorTax'] = pay.withheld;
      next['policy'] = pay.policy;
      next['statutory'] = pay.lines;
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

/// Only publish settled totals. Never copy personal or manager notes, IDs,
/// future pay or audit history into the employee's document.
RowData employeeSummary(RowData row) {
  final months = Map<String, dynamic>.from(row['months'] ?? {});
  return {
    'name': row['name'],
    'code': row['code'],
    'slips': {
      for (final k in months.keys)
        if (months[k]['paidAt'] != null)
          k: PayMonth(row, DateTime.parse('$k-01')).slip,
    },
  };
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
