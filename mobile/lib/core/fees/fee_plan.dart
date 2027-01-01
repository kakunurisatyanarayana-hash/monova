import 'dart:math' as math;

import 'fee_structure.dart';

/// Fee plans (school, college and similar): students, the fees each owes, and payments from anyone.
///
/// Rules follow docs/FEE_MODEL_DESIGN.md section 5:
/// - Amounts are integer paise.
/// - Balances are derived from records, never stored as truth.
/// - Payments clear the oldest due fee first; any excess stays as credit on the payment.
/// - Credit is applied automatically to the student's open fees, oldest first.
/// - Waivers and discounts are adjustments; refunds are records. Nothing is edited in place.
/// - A refund takes money from unused credit first, then reverses the latest allocations.
///
/// Every mutating method returns a new [FeePlan]; the original is never changed.

enum FeeStatus { waived, paid, partial, overdue, unpaid }

enum FeeAdjustmentKind { waiver, discount }

class FeeStudent {
  const FeeStudent({
    required this.id,
    required this.name,
    this.contact = '',
    this.group = '',
    this.section = '',
    this.roll = '',
  });

  final String id;
  final String name;

  /// Optional. Stored only when the owner wants reminders sent to them.
  final String contact;
  final String group, section, roll;
  String get groupKey => group.trim().toLowerCase();
  String get sectionKey => section.trim().toLowerCase();
  bool belongsTo(String? classKey, String? batchKey) =>
      (classKey == null || classKey == groupKey) &&
      (batchKey == null || batchKey == sectionKey);
  String get displayName => [
    name,
    if (group.isNotEmpty) group,
    if (section.isNotEmpty) section,
    if (roll.isNotEmpty) '#$roll',
  ].join(' · ');

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'contact': contact,
    'group': group,
    if (section.isNotEmpty) 'section': section,
    'roll': roll,
  };

  factory FeeStudent.fromJson(Map<String, dynamic> j) => FeeStudent(
    id: j['id'] as String,
    name: j['name'] as String,
    group: j['group'] as String? ?? '',
    section: j['section'] as String? ?? '',
    roll: j['roll'] as String? ?? '',
    contact: (j['contact'] as String?) ?? '',
  );
}

class FeeItem {
  const FeeItem({
    required this.id,
    required this.studentId,
    required this.title,
    required this.amountPaise,
    required this.dueDate,
    this.feeTypeId,
    this.scheduleId,
    this.period,
  });

  final String id;
  final String studentId;
  final String title;
  final int amountPaise;
  final DateTime dueDate;

  /// Set for items made from a fee type (revision 2). Null for one-off fees typed by hand.
  final String? feeTypeId;
  final String? scheduleId;

  /// The period key, such as 2027-04 or AY2027-T1. Null for one-off fees.
  final String? period;

  Map<String, dynamic> toJson() => {
    'id': id,
    'studentId': studentId,
    'title': title,
    'amountPaise': amountPaise,
    'dueDate': _dayText(dueDate),
    if (feeTypeId != null) 'feeTypeId': feeTypeId,
    if (scheduleId != null) 'scheduleId': scheduleId,
    if (period != null) 'period': period,
  };

  factory FeeItem.fromJson(Map<String, dynamic> j) => FeeItem(
    id: j['id'] as String,
    studentId: j['studentId'] as String,
    title: j['title'] as String,
    amountPaise: (j['amountPaise'] as num).toInt(),
    dueDate: DateTime.parse(j['dueDate'] as String),
    feeTypeId: j['feeTypeId'] as String?,
    scheduleId: j['scheduleId'] as String?,
    period: j['period'] as String?,
  );
}

class FeeAdjustment {
  const FeeAdjustment({
    required this.id,
    required this.feeItemId,
    required this.kind,
    required this.paise,
    required this.reason,
    required this.at,
  });

  final String id;
  final String feeItemId;
  final FeeAdjustmentKind kind;
  final int paise;
  final String reason;
  final DateTime at;

  Map<String, dynamic> toJson() => {
    'id': id,
    'feeItemId': feeItemId,
    'kind': kind.name,
    'paise': paise,
    'reason': reason,
    'at': at.toIso8601String(),
  };

  factory FeeAdjustment.fromJson(Map<String, dynamic> j) => FeeAdjustment(
    id: j['id'] as String,
    feeItemId: j['feeItemId'] as String,
    kind: FeeAdjustmentKind.values.firstWhere((k) => k.name == j['kind']),
    paise: (j['paise'] as num).toInt(),
    reason: (j['reason'] as String?) ?? '',
    at: DateTime.parse(j['at'] as String),
  );
}

/// Money from one payment applied to one fee.
class FeeAllocation {
  const FeeAllocation({required this.feeItemId, required this.paise});

  final String feeItemId;
  final int paise;

  Map<String, dynamic> toJson() => {'feeItemId': feeItemId, 'paise': paise};

  factory FeeAllocation.fromJson(Map<String, dynamic> j) => FeeAllocation(
    feeItemId: j['feeItemId'] as String,
    paise: (j['paise'] as num).toInt(),
  );
}

class FeePayment {
  const FeePayment({
    required this.id,
    required this.studentId,
    required this.payerName,
    required this.paise,
    required this.date,
    required this.allocations,
    required this.at,
  });

  final String id;
  final String studentId;

  /// Who paid: the student, a parent or a sponsor.
  final String payerName;
  final int paise;
  final DateTime date;

  /// Set when the payment was recorded. Never changed afterwards.
  final List<FeeAllocation> allocations;
  final DateTime at;

  Map<String, dynamic> toJson() => {
    'id': id,
    'studentId': studentId,
    'payerName': payerName,
    'paise': paise,
    'date': _dayText(date),
    'allocations': [for (final a in allocations) a.toJson()],
    'at': at.toIso8601String(),
  };

  factory FeePayment.fromJson(Map<String, dynamic> j) => FeePayment(
    id: j['id'] as String,
    studentId: j['studentId'] as String,
    payerName: (j['payerName'] as String?) ?? '',
    paise: (j['paise'] as num).toInt(),
    date: DateTime.parse(j['date'] as String),
    allocations: [
      for (final a in (j['allocations'] as List? ?? const []))
        FeeAllocation.fromJson(Map<String, dynamic>.from(a as Map)),
    ],
    at: DateTime.parse(j['at'] as String),
  );
}

class FeeRefund {
  const FeeRefund({
    required this.id,
    required this.paymentId,
    required this.paise,
    required this.reason,
    required this.at,
  });

  final String id;
  final String paymentId;
  final int paise;
  final String reason;
  final DateTime at;

  Map<String, dynamic> toJson() => {
    'id': id,
    'paymentId': paymentId,
    'paise': paise,
    'reason': reason,
    'at': at.toIso8601String(),
  };

  factory FeeRefund.fromJson(Map<String, dynamic> j) => FeeRefund(
    id: j['id'] as String,
    paymentId: j['paymentId'] as String,
    paise: (j['paise'] as num).toInt(),
    reason: (j['reason'] as String?) ?? '',
    at: DateTime.parse(j['at'] as String),
  );
}

/// Credit from an earlier payment applied to a fee added later.
class FeeCreditUse {
  const FeeCreditUse({
    required this.id,
    required this.paymentId,
    required this.feeItemId,
    required this.paise,
    required this.at,
  });

  final String id;
  final String paymentId;
  final String feeItemId;
  final int paise;
  final DateTime at;

  Map<String, dynamic> toJson() => {
    'id': id,
    'paymentId': paymentId,
    'feeItemId': feeItemId,
    'paise': paise,
    'at': at.toIso8601String(),
  };

  factory FeeCreditUse.fromJson(Map<String, dynamic> j) => FeeCreditUse(
    id: j['id'] as String,
    paymentId: j['paymentId'] as String,
    feeItemId: j['feeItemId'] as String,
    paise: (j['paise'] as num).toInt(),
    at: DateTime.parse(j['at'] as String),
  );
}

/// Sum each student's own balance. One student's advance must never
/// offset another student's outstanding fees.
class FeeTotals {
  FeeTotals(Iterable<FeeStudentSummary> students) {
    for (final s in students) {
      due += s.duePaise;
      paid += s.paidPaise;
      remaining += s.outstandingPaise;
      overdue += s.overduePaise;
      advance += s.creditPaise;
    }
  }
  int due = 0, paid = 0, remaining = 0, overdue = 0, advance = 0;
}

class FeeStudentSummary {
  const FeeStudentSummary({
    required this.duePaise,
    required this.paidPaise,
    required this.outstandingPaise,
    required this.overduePaise,
    required this.creditPaise,
  });

  /// Fees after waivers.
  final int duePaise;
  final int paidPaise;

  /// Still to pay on all fees.
  final int outstandingPaise;

  /// The part of [outstandingPaise] whose due date has passed.
  final int overduePaise;

  /// Money paid that is not yet applied to any fee.
  final int creditPaise;
}

class FeePlan {
  const FeePlan({
    required this.id,
    required this.name,
    this.students = const [],
    this.items = const [],
    this.adjustments = const [],
    this.payments = const [],
    this.refunds = const [],
    this.creditUses = const [],
    this.feeTypes = const [],
    this.schedules = const [],
    this.assignments = const [],
    this.deposits = const [],
    this.depositDeductions = const [],
    this.depositRefunds = const [],
    this.academicYearStartMonth = 4,
    this.termDates = const {},
    this.events = const {},
  });

  final String id;
  final String name;
  final List<FeeStudent> students;
  final List<FeeItem> items;
  final List<FeeAdjustment> adjustments;
  final List<FeePayment> payments;
  final List<FeeRefund> refunds;
  final List<FeeCreditUse> creditUses;

  /// Revision 2. Fee types and schedules are defined once per plan.
  final List<FeeType> feeTypes;
  final List<FeeSchedule> schedules;
  final List<FeeAssignment> assignments;

  /// Deposits are kept apart from fees: they are not in outstanding amounts or totals.
  final List<FeeDeposit> deposits;
  final List<FeeDepositDeduction> depositDeductions;
  final List<FeeDepositRefund> depositRefunds;

  /// Month number (1 to 12) the school year starts in. Used for terms and yearly periods.
  final int academicYearStartMonth;
  // ISO dates are local calendar days. Once used, a term cannot be silently reissued.
  final Map<String, String> termDates;
  final Map<String, Map<String, String>> events;
  FeePlan event(String id, Map<String, String>? value) {
    final next = {...events};
    if (value == null) {
      next.remove(id);
    } else {
      final from = DateTime.parse(value['from']!),
          to = DateTime.parse(value['to']!);
      if (to.isBefore(from) ||
          value['name']!.trim().isEmpty ||
          next.entries.any(
            (e) =>
                e.key != id &&
                e.value['from'] == value['from'] &&
                e.value['name']!.toLowerCase() ==
                    value['name']!.trim().toLowerCase() &&
                e.value['group'] == value['group'],
          )) {
        throw ArgumentError('Check dates and duplicate events.');
      }
      next[id] = {...value};
    }
    return _copy(events: next);
  }

  FeePlan setTerm(DateTime date, String? name) {
    final key = DateTime(
      date.year,
      date.month,
      date.day,
    ).toIso8601String().substring(0, 10);
    final terms = {...termDates};
    if (name == null) {
      if (items.any((i) => i.period == 'term-$key')) {
        throw ArgumentError('An issued term cannot be removed.');
      }
      terms.remove(key);
      if (terms.isEmpty &&
          items.any((i) => i.period.toString().startsWith('term-'))) {
        throw ArgumentError('An issued term cannot be removed.');
      }
    } else {
      final label = name.trim();
      if (label.isEmpty ||
          terms.entries.any(
            (e) => e.key != key && e.value.toLowerCase() == label.toLowerCase(),
          )) {
        throw ArgumentError('Use a unique term name, including the year.');
      }
      terms[key] = label;
    }
    return _copy(termDates: terms);
  }

  Iterable<FeePeriod> _periods(
    FeeFrequency frequency,
    DateTime from,
    int months,
  ) {
    if (frequency != FeeFrequency.perTerm || termDates.isEmpty) {
      return instalmentPeriods(
        frequency: frequency,
        from: from,
        months: months,
        academicStartMonth: academicYearStartMonth,
      );
    }
    final start = DateTime(from.year, from.month),
        end = DateTime(from.year, from.month + months);
    return [
      for (final key in termDates.keys.toList()..sort())
        if (!DateTime.parse(key).isBefore(start) &&
            DateTime.parse(key).isBefore(end))
          FeePeriod(
            key: 'term-$key',
            label: termDates[key]!,
            start: DateTime.parse(key),
          ),
    ];
  }

  FeeType? feeTypeById(String id) {
    for (final t in feeTypes) {
      if (t.id == id) return t;
    }
    return null;
  }

  FeeSchedule? scheduleById(String id) {
    for (final s in schedules) {
      if (s.id == id) return s;
    }
    return null;
  }

  FeeDeposit? depositById(String id) {
    for (final d in deposits) {
      if (d.id == id) return d;
    }
    return null;
  }

  FeeStudent? studentById(String id) {
    for (final s in students) {
      if (s.id == id) return s;
    }
    return null;
  }

  FeeItem? itemById(String id) {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  /// Fee after waivers and discounts.
  int dueOf(FeeItem item) =>
      item.amountPaise -
      adjustments
          .where((a) => a.feeItemId == item.id)
          .fold<int>(0, (s, a) => s + a.paise);

  int refundedFor(String paymentId) => refunds
      .where((r) => r.paymentId == paymentId)
      .fold<int>(0, (s, r) => s + r.paise);

  /// Everything a payment has been applied to: its own allocations, then credit applied later.
  List<FeeAllocation> _consumptionOf(FeePayment p) => [
    ...p.allocations,
    for (final u in creditUses)
      if (u.paymentId == p.id)
        FeeAllocation(feeItemId: u.feeItemId, paise: u.paise),
  ];

  /// Money each fee has received after refunds. A refund takes unused credit first, then reverses the latest allocations.
  Map<String, int> paidByItem() {
    final paid = <String, int>{};
    for (final p in payments) {
      var cap = p.paise - refundedFor(p.id);
      for (final c in _consumptionOf(p)) {
        if (cap <= 0) break;
        final take = math.min(c.paise, cap);
        paid[c.feeItemId] = (paid[c.feeItemId] ?? 0) + take;
        cap -= take;
      }
    }
    return paid;
  }

  /// Money from this payment not applied to any fee yet.
  int unusedCreditOf(FeePayment p) {
    var cap = p.paise - refundedFor(p.id);
    for (final c in _consumptionOf(p)) {
      if (cap <= 0) break;
      cap -= math.min(c.paise, cap);
    }
    return cap;
  }

  FeeStatus statusOf(FeeItem item, DateTime today, {Map<String, int>? paid}) {
    final received = (paid ?? paidByItem())[item.id] ?? 0;
    final due = dueOf(item);
    if (due == 0) return FeeStatus.waived;
    if (received >= due) return FeeStatus.paid;
    if (_day(item.dueDate).isBefore(_day(today))) return FeeStatus.overdue;
    return received > 0 ? FeeStatus.partial : FeeStatus.unpaid;
  }

  FeeStudentSummary summaryFor(String studentId, DateTime today) =>
      _summary(studentId, today, paidByItem(), items, payments);

  /// Build each index once for a class list, instead of scanning the entire
  /// school's payment history for every student.
  Map<String, FeeStudentSummary> summariesFor(DateTime today) {
    final paid = paidByItem();
    final charges = <String, List<FeeItem>>{};
    final receipts = <String, List<FeePayment>>{};
    for (final i in items) {
      (charges[i.studentId] ??= []).add(i);
    }
    for (final p in payments) {
      (receipts[p.studentId] ??= []).add(p);
    }
    return {
      for (final s in students)
        s.id: _summary(
          s.id,
          today,
          paid,
          charges[s.id] ?? const [],
          receipts[s.id] ?? const [],
        ),
    };
  }

  FeeStudentSummary _summary(
    String studentId,
    DateTime today,
    Map<String, int> paid,
    List<FeeItem> items,
    List<FeePayment> payments,
  ) {
    var due = 0, received = 0, outstanding = 0, overdue = 0;
    for (final item in items) {
      if (item.studentId != studentId) continue;
      final d = dueOf(item);
      final r = paid[item.id] ?? 0;
      due += d;
      received += r;
      final bal = d - r;
      if (bal > 0) {
        outstanding += bal;
        if (_day(item.dueDate).isBefore(_day(today))) overdue += bal;
      }
    }
    var credit = 0;
    for (final p in payments) {
      if (p.studentId == studentId) credit += unusedCreditOf(p);
    }
    return FeeStudentSummary(
      duePaise: due,
      paidPaise: received,
      outstandingPaise: outstanding,
      overduePaise: overdue,
      creditPaise: credit,
    );
  }

  /// Open fees for a student, oldest due first, then by id so the order is stable.
  List<FeeItem> _openItemsOf(String studentId, Map<String, int> paid) {
    final open = [
      for (final i in items)
        if (i.studentId == studentId && dueOf(i) - (paid[i.id] ?? 0) > 0) i,
    ];
    open.sort((a, b) {
      final c = a.dueDate.compareTo(b.dueDate);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    return open;
  }

  FeePayment? _firstPaymentWithCredit(String studentId) {
    final list =
        [
          for (final p in payments)
            if (p.studentId == studentId) p,
        ]..sort((a, b) {
          final c = a.date.compareTo(b.date);
          return c != 0 ? c : a.at.compareTo(b.at);
        });
    for (final p in list) {
      if (unusedCreditOf(p) > 0) return p;
    }
    return null;
  }

  /// Applies unused credit of the student's payments to their open fees.
  FeePlan _applyCredit(String studentId) {
    var current = this;
    while (true) {
      final paid = current.paidByItem();
      final open = current._openItemsOf(studentId, paid);
      final pay = current._firstPaymentWithCredit(studentId);
      if (open.isEmpty || pay == null) return current;
      final item = open.first;
      final balance = current.dueOf(item) - (paid[item.id] ?? 0);
      final take = math.min(balance, current.unusedCreditOf(pay));
      current = current._copy(
        creditUses: [
          ...current.creditUses,
          FeeCreditUse(
            id: 'cu-${pay.id}-${item.id}-${current.creditUses.length}',
            paymentId: pay.id,
            feeItemId: item.id,
            paise: take,
            at: pay.at,
          ),
        ],
      );
    }
  }

  FeePlan addStudent(FeeStudent student) {
    if (studentById(student.id) != null) {
      throw ArgumentError('Student already in this plan.');
    }
    _checkRoll(student);
    return _copy(students: [...students, student]);
  }

  FeePlan editStudent(FeeStudent student) {
    if (studentById(student.id) == null) {
      throw ArgumentError('Student not found.');
    }
    _checkRoll(student);
    return _copy(
      students: [for (final s in students) s.id == student.id ? student : s],
    );
  }

  void _checkRoll(FeeStudent student) {
    if (student.roll.isNotEmpty &&
        students.any(
          (s) =>
              s.id != student.id &&
              s.belongsTo(student.groupKey, student.sectionKey) &&
              s.roll.trim().toLowerCase() == student.roll.trim().toLowerCase(),
        )) {
      throw ArgumentError('This roll number is already in this group.');
    }
  }

  /// Adds a fee and applies any credit the student already has.
  FeePlan addItem(FeeItem item) {
    if (item.amountPaise <= 0) {
      throw ArgumentError('Fee must be more than zero.');
    }
    if (studentById(item.studentId) == null) {
      throw ArgumentError('Unknown student.');
    }
    if (itemById(item.id) != null) throw ArgumentError('Fee already exists.');
    return _copy(items: [...items, item])._applyCredit(item.studentId);
  }

  /// Waiver or discount. It cannot reduce the fee below what has already been paid.
  FeePlan addAdjustment(FeeAdjustment adjustment) {
    final item = itemById(adjustment.feeItemId);
    if (item == null) throw ArgumentError('Unknown fee.');
    if (adjustment.paise <= 0) {
      throw ArgumentError('Adjustment must be more than zero.');
    }
    final newDue = dueOf(item) - adjustment.paise;
    if (newDue < 0) {
      throw ArgumentError('Adjustment is more than the amount still due.');
    }
    if (newDue < (paidByItem()[item.id] ?? 0)) {
      throw ArgumentError(
        'This would leave less than has been paid. Refund the payment first.',
      );
    }
    return _copy(adjustments: [...adjustments, adjustment]);
  }

  /// Records money from anyone. It clears the oldest open fees first; any excess stays as credit.
  FeePlan recordPayment({
    required String id,
    required String studentId,
    required String payerName,
    required int paise,
    required DateTime date,
    required DateTime at,
  }) {
    if (paise <= 0) throw ArgumentError('Payment must be more than zero.');
    if (studentById(studentId) == null) throw ArgumentError('Unknown student.');
    final paid = paidByItem();
    var remaining = paise;
    final allocations = <FeeAllocation>[];
    for (final item in _openItemsOf(studentId, paid)) {
      if (remaining <= 0) break;
      final balance = dueOf(item) - (paid[item.id] ?? 0);
      final take = math.min(balance, remaining);
      allocations.add(FeeAllocation(feeItemId: item.id, paise: take));
      remaining -= take;
    }
    final payment = FeePayment(
      id: id,
      studentId: studentId,
      payerName: payerName,
      paise: paise,
      date: date,
      allocations: allocations,
      at: at,
    );
    return _copy(payments: [...payments, payment])._applyCredit(studentId);
  }

  /// Returns money from a payment. The refund cannot be more than the payment has left.
  FeePlan addRefund({
    required String id,
    required String paymentId,
    required int paise,
    required String reason,
    required DateTime at,
  }) {
    FeePayment? payment;
    for (final p in payments) {
      if (p.id == paymentId) payment = p;
    }
    if (payment == null) throw ArgumentError('Unknown payment.');
    if (paise <= 0) throw ArgumentError('Refund must be more than zero.');
    final left = payment.paise - refundedFor(paymentId);
    if (paise > left) {
      throw ArgumentError('Refund is more than this payment has left.');
    }
    return _copy(
      refunds: [
        ...refunds,
        FeeRefund(
          id: id,
          paymentId: paymentId,
          paise: paise,
          reason: reason,
          at: at,
        ),
      ],
    );
  }

  /// Adds a fee type. Names must be unique within the plan.
  FeePlan addFeeType(FeeType type) {
    if (type.name.trim().isEmpty) throw ArgumentError('Give the fee a name.');
    if (type.defaultPaise < 0) {
      throw ArgumentError('Default amount cannot be negative.');
    }
    if (feeTypeById(type.id) != null) {
      throw ArgumentError('This fee type already exists.');
    }
    final lower = type.name.trim().toLowerCase();
    if (feeTypes.any((t) => t.name.trim().toLowerCase() == lower)) {
      throw ArgumentError('A fee type named "${type.name}" already exists.');
    }
    return _copy(feeTypes: [...feeTypes, type]);
  }

  /// Adds a schedule: the fee types for one group, each with its amount.
  FeePlan addSchedule(FeeSchedule schedule) {
    if (schedule.name.trim().isEmpty) {
      throw ArgumentError('Give the schedule a name.');
    }
    if (schedule.lines.isEmpty) {
      throw ArgumentError('A schedule needs at least one fee.');
    }
    if (scheduleById(schedule.id) != null) {
      throw ArgumentError('This schedule already exists.');
    }
    for (final line in schedule.lines) {
      if (feeTypeById(line.feeTypeId) == null) {
        throw ArgumentError('A fee in this schedule is not in the fee types.');
      }
      if (line.paise <= 0) {
        throw ArgumentError('Schedule amounts must be more than zero.');
      }
    }
    return _copy(schedules: [...schedules, schedule]);
  }

  /// Gives a schedule to several students and creates their instalments for [months] months from [from].
  /// Instalments that already exist are skipped, so running this twice creates nothing new.
  /// [dueDay] is the day of the month each instalment is due (1 to 28).
  FeePlan assignSchedule({
    required List<String> studentIds,
    required String scheduleId,
    required DateTime from,
    required int months,
    required DateTime at,
    int dueDay = 10,
  }) {
    final schedule = scheduleById(scheduleId);
    if (schedule == null) throw ArgumentError('Choose a schedule first.');
    if (months < 1 || months > 24) {
      throw ArgumentError('Choose between 1 and 24 months.');
    }
    if (studentIds.isEmpty) throw ArgumentError('Choose at least one student.');
    final day = dueDay.clamp(1, 28);
    var plan = this;
    for (final sid in studentIds) {
      if (plan.studentById(sid) == null) {
        throw ArgumentError('A selected student is not in this plan.');
      }
      final newItems = <FeeItem>[];
      for (final line in schedule.lines) {
        final type = plan.feeTypeById(line.feeTypeId)!;
        for (final period in plan._periods(type.frequency, from, months)) {
          if (period.key.startsWith('term-') &&
              plan.items.any(
                (i) =>
                    i.feeTypeId == type.id &&
                    i.studentId == sid &&
                    i.period.toString().startsWith('AY') &&
                    i.dueDate.year == period.start.year &&
                    i.dueDate.month == period.start.month,
              )) {
            continue;
          }
          final id = 'inst-$sid-${type.id}-${period.key}';
          if (plan.itemById(id) != null || newItems.any((i) => i.id == id)) {
            continue;
          }
          newItems.add(
            FeeItem(
              id: id,
              studentId: sid,
              title: '${type.name} ${period.label}',
              amountPaise: line.paise,
              dueDate: period.key.startsWith('term-')
                  ? period.start
                  : DateTime(period.start.year, period.start.month, day),
              feeTypeId: type.id,
              scheduleId: schedule.id,
              period: period.key,
            ),
          );
        }
      }
      final hasAssignment = plan.assignments.any(
        (a) => a.studentId == sid && a.scheduleId == scheduleId,
      );
      plan = plan._copy(
        items: [...plan.items, ...newItems],
        assignments: hasAssignment
            ? plan.assignments
            : [
                ...plan.assignments,
                FeeAssignment(studentId: sid, scheduleId: scheduleId, at: at),
              ],
      );
      plan = plan._applyCredit(sid);
    }
    return plan;
  }

  /// Month (1 to 12) in which the academic year starts. Used to work out term dates for new instalments.
  /// Existing instalments keep their dates and ids.
  FeePlan setAcademicYearStartMonth(int month) {
    if (month < 1 || month > 12) {
      throw ArgumentError('Choose a month from January to December.');
    }
    return _copy(academicYearStartMonth: month);
  }

  /// Money held for a student. Not a fee, so it does not change any fee balance.
  FeePlan addDeposit(FeeDeposit deposit) {
    if (deposit.paise <= 0) {
      throw ArgumentError('Deposit must be more than zero.');
    }
    if (studentById(deposit.studentId) == null) {
      throw ArgumentError('Unknown student.');
    }
    if (depositById(deposit.id) != null) {
      throw ArgumentError('This deposit already exists.');
    }
    return _copy(deposits: [...deposits, deposit]);
  }

  /// Money still held from a deposit: received, less deductions and refunds.
  int depositBalanceOf(String depositId) {
    final d = depositById(depositId);
    if (d == null) throw ArgumentError('Unknown deposit.');
    final deducted = depositDeductions
        .where((x) => x.depositId == depositId)
        .fold<int>(0, (s, x) => s + x.paise);
    final returned = depositRefunds
        .where((x) => x.depositId == depositId)
        .fold<int>(0, (s, x) => s + x.paise);
    return d.paise - deducted - returned;
  }

  /// Keeps part of a deposit, with a reason. Cannot be more than the deposit still holds.
  FeePlan addDepositDeduction(FeeDepositDeduction deduction) {
    if (deduction.reason.trim().isEmpty) {
      throw ArgumentError('Give a reason for the deduction.');
    }
    if (deduction.paise <= 0) {
      throw ArgumentError('Deduction must be more than zero.');
    }
    if (deduction.paise > depositBalanceOf(deduction.depositId)) {
      throw ArgumentError('More than this deposit has left.');
    }
    return _copy(depositDeductions: [...depositDeductions, deduction]);
  }

  /// Gives back part or all of what the deposit still holds.
  FeePlan addDepositRefund(FeeDepositRefund refund) {
    if (refund.payeeName.trim().isEmpty) {
      throw ArgumentError('Who receives the refund?');
    }
    if (refund.paise <= 0) {
      throw ArgumentError('Refund must be more than zero.');
    }
    if (refund.paise > depositBalanceOf(refund.depositId)) {
      throw ArgumentError('More than this deposit has left.');
    }
    return _copy(depositRefunds: [...depositRefunds, refund]);
  }

  /// Due and paid for each fee type across the plan. Fees made by hand are grouped as "Other fees".
  List<FeeTypeTotals> totalsByFeeType({String otherLabel = 'Other fees'}) {
    final paid = paidByItem();
    final due = <String, int>{};
    final got = <String, int>{};
    for (final item in items) {
      final key = item.feeTypeId ?? '';
      due[key] = (due[key] ?? 0) + dueOf(item);
      got[key] = (got[key] ?? 0) + (paid[item.id] ?? 0);
    }
    final out = [
      for (final key in due.keys)
        FeeTypeTotals(
          name: feeTypeById(key)?.name ?? otherLabel,
          duePaise: due[key]!,
          paidPaise: got[key] ?? 0,
        ),
    ];
    out.sort((a, b) => a.name.compareTo(b.name));
    return out;
  }

  FeePlan _copy({
    List<FeeStudent>? students,
    List<FeeItem>? items,
    List<FeeAdjustment>? adjustments,
    List<FeePayment>? payments,
    List<FeeRefund>? refunds,
    List<FeeCreditUse>? creditUses,
    List<FeeType>? feeTypes,
    List<FeeSchedule>? schedules,
    List<FeeAssignment>? assignments,
    List<FeeDeposit>? deposits,
    List<FeeDepositDeduction>? depositDeductions,
    List<FeeDepositRefund>? depositRefunds,
    int? academicYearStartMonth,
    Map<String, String>? termDates,
    Map<String, Map<String, String>>? events,
  }) => FeePlan(
    id: id,
    name: name,
    students: students ?? this.students,
    items: items ?? this.items,
    adjustments: adjustments ?? this.adjustments,
    payments: payments ?? this.payments,
    refunds: refunds ?? this.refunds,
    creditUses: creditUses ?? this.creditUses,
    feeTypes: feeTypes ?? this.feeTypes,
    schedules: schedules ?? this.schedules,
    assignments: assignments ?? this.assignments,
    deposits: deposits ?? this.deposits,
    depositDeductions: depositDeductions ?? this.depositDeductions,
    depositRefunds: depositRefunds ?? this.depositRefunds,
    termDates: termDates ?? this.termDates,
    events: events ?? this.events,
    academicYearStartMonth:
        academicYearStartMonth ?? this.academicYearStartMonth,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'students': [for (final s in students) s.toJson()],
    'items': [for (final i in items) i.toJson()],
    'adjustments': [for (final a in adjustments) a.toJson()],
    'payments': [for (final p in payments) p.toJson()],
    'refunds': [for (final r in refunds) r.toJson()],
    'creditUses': [for (final u in creditUses) u.toJson()],
    'academicYearStartMonth': academicYearStartMonth,
    if (termDates.isNotEmpty) 'termDates': termDates,
    if (events.isNotEmpty) 'events': events,
    'feeTypes': [for (final t in feeTypes) t.toJson()],
    'schedules': [for (final s in schedules) s.toJson()],
    'assignments': [for (final a in assignments) a.toJson()],
    'deposits': [for (final d in deposits) d.toJson()],
    'depositDeductions': [for (final x in depositDeductions) x.toJson()],
    'depositRefunds': [for (final x in depositRefunds) x.toJson()],
  };

  factory FeePlan.fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> maps(String key) => [
      for (final m in (j[key] as List? ?? const []))
        Map<String, dynamic>.from(m as Map),
    ];
    return FeePlan(
      id: j['id'] as String,
      name: j['name'] as String,
      students: [for (final m in maps('students')) FeeStudent.fromJson(m)],
      items: [for (final m in maps('items')) FeeItem.fromJson(m)],
      adjustments: [
        for (final m in maps('adjustments')) FeeAdjustment.fromJson(m),
      ],
      payments: [for (final m in maps('payments')) FeePayment.fromJson(m)],
      refunds: [for (final m in maps('refunds')) FeeRefund.fromJson(m)],
      creditUses: [
        for (final m in maps('creditUses')) FeeCreditUse.fromJson(m),
      ],
      events: {
        for (final e in (j['events'] as Map? ?? {}).entries)
          e.key: Map<String, String>.from(e.value),
      },
      termDates: Map<String, String>.from(j['termDates'] ?? {}),
      academicYearStartMonth:
          (j['academicYearStartMonth'] as num?)?.toInt() ?? 4,
      feeTypes: [for (final m in maps('feeTypes')) FeeType.fromJson(m)],
      schedules: [for (final m in maps('schedules')) FeeSchedule.fromJson(m)],
      assignments: [
        for (final m in maps('assignments')) FeeAssignment.fromJson(m),
      ],
      deposits: [for (final m in maps('deposits')) FeeDeposit.fromJson(m)],
      depositDeductions: [
        for (final m in maps('depositDeductions'))
          FeeDepositDeduction.fromJson(m),
      ],
      depositRefunds: [
        for (final m in maps('depositRefunds')) FeeDepositRefund.fromJson(m),
      ],
    );
  }
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

String _dayText(DateTime d) {
  final day = _day(d);
  return '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
}
