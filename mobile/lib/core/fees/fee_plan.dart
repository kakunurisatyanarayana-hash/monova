import 'dart:math' as math;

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
  const FeeStudent({required this.id, required this.name, this.contact = ''});

  final String id;
  final String name;

  /// Optional. Stored only when the owner wants reminders sent to them.
  final String contact;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'contact': contact};

  factory FeeStudent.fromJson(Map<String, dynamic> j) => FeeStudent(
    id: j['id'] as String,
    name: j['name'] as String,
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
  });

  final String id;
  final String studentId;
  final String title;
  final int amountPaise;
  final DateTime dueDate;

  Map<String, dynamic> toJson() => {
    'id': id,
    'studentId': studentId,
    'title': title,
    'amountPaise': amountPaise,
    'dueDate': _dayText(dueDate),
  };

  factory FeeItem.fromJson(Map<String, dynamic> j) => FeeItem(
    id: j['id'] as String,
    studentId: j['studentId'] as String,
    title: j['title'] as String,
    amountPaise: (j['amountPaise'] as num).toInt(),
    dueDate: DateTime.parse(j['dueDate'] as String),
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
      for (final a in (j['allocations'] as List? ?? const [])) FeeAllocation.fromJson(Map<String, dynamic>.from(a as Map)),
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
  });

  final String id;
  final String name;
  final List<FeeStudent> students;
  final List<FeeItem> items;
  final List<FeeAdjustment> adjustments;
  final List<FeePayment> payments;
  final List<FeeRefund> refunds;
  final List<FeeCreditUse> creditUses;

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
  int dueOf(FeeItem item) => item.amountPaise - adjustments.where((a) => a.feeItemId == item.id).fold<int>(0, (s, a) => s + a.paise);

  int refundedFor(String paymentId) => refunds.where((r) => r.paymentId == paymentId).fold<int>(0, (s, r) => s + r.paise);

  /// Everything a payment has been applied to: its own allocations, then credit applied later.
  List<FeeAllocation> _consumptionOf(FeePayment p) => [
    ...p.allocations,
    for (final u in creditUses)
      if (u.paymentId == p.id) FeeAllocation(feeItemId: u.feeItemId, paise: u.paise),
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

  FeeStudentSummary summaryFor(String studentId, DateTime today) {
    final paid = paidByItem();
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
    final list = [for (final p in payments) if (p.studentId == studentId) p]
      ..sort((a, b) {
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
    if (studentById(student.id) != null) throw ArgumentError('Student already in this plan.');
    return _copy(students: [...students, student]);
  }

  /// Adds a fee and applies any credit the student already has.
  FeePlan addItem(FeeItem item) {
    if (item.amountPaise <= 0) throw ArgumentError('Fee must be more than zero.');
    if (studentById(item.studentId) == null) throw ArgumentError('Unknown student.');
    if (itemById(item.id) != null) throw ArgumentError('Fee already exists.');
    return _copy(items: [...items, item])._applyCredit(item.studentId);
  }

  /// Waiver or discount. It cannot reduce the fee below what has already been paid.
  FeePlan addAdjustment(FeeAdjustment adjustment) {
    final item = itemById(adjustment.feeItemId);
    if (item == null) throw ArgumentError('Unknown fee.');
    if (adjustment.paise <= 0) throw ArgumentError('Adjustment must be more than zero.');
    final newDue = dueOf(item) - adjustment.paise;
    if (newDue < 0) throw ArgumentError('Adjustment is more than the amount still due.');
    if (newDue < (paidByItem()[item.id] ?? 0)) {
      throw ArgumentError('This would leave less than has been paid. Refund the payment first.');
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
    if (paise > left) throw ArgumentError('Refund is more than this payment has left.');
    return _copy(
      refunds: [
        ...refunds,
        FeeRefund(id: id, paymentId: paymentId, paise: paise, reason: reason, at: at),
      ],
    );
  }

  FeePlan _copy({
    List<FeeStudent>? students,
    List<FeeItem>? items,
    List<FeeAdjustment>? adjustments,
    List<FeePayment>? payments,
    List<FeeRefund>? refunds,
    List<FeeCreditUse>? creditUses,
  }) => FeePlan(
    id: id,
    name: name,
    students: students ?? this.students,
    items: items ?? this.items,
    adjustments: adjustments ?? this.adjustments,
    payments: payments ?? this.payments,
    refunds: refunds ?? this.refunds,
    creditUses: creditUses ?? this.creditUses,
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
  };

  factory FeePlan.fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> maps(String key) => [
      for (final m in (j[key] as List? ?? const [])) Map<String, dynamic>.from(m as Map),
    ];
    return FeePlan(
      id: j['id'] as String,
      name: j['name'] as String,
      students: [for (final m in maps('students')) FeeStudent.fromJson(m)],
      items: [for (final m in maps('items')) FeeItem.fromJson(m)],
      adjustments: [for (final m in maps('adjustments')) FeeAdjustment.fromJson(m)],
      payments: [for (final m in maps('payments')) FeePayment.fromJson(m)],
      refunds: [for (final m in maps('refunds')) FeeRefund.fromJson(m)],
      creditUses: [for (final m in maps('creditUses')) FeeCreditUse.fromJson(m)],
    );
  }
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

String _dayText(DateTime d) {
  final day = _day(d);
  return '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
}
