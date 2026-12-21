// Revision 2 of the fee model: fee types, schedules for groups, deposits, and the period rules for instalments.
// See docs/FEE_MODEL_DESIGN.md section 5a. Amounts are integer paise.

enum FeeFrequency { once, perTerm, monthly }

enum FeeGroupKind { classGroup, route, block }

FeeFrequency _frequencyFrom(String? name) => FeeFrequency.values.firstWhere(
  (f) => f.name == name,
  orElse: () => FeeFrequency.once,
);

FeeGroupKind _groupKindFrom(String? name) => FeeGroupKind.values.firstWhere(
  (g) => g.name == name,
  orElse: () => FeeGroupKind.classGroup,
);

DateTime _parse(Object? v) => DateTime.parse(v as String);

/// A kind of fee in a plan, such as Tuition, Transport or Mess.
class FeeType {
  const FeeType({
    required this.id,
    required this.name,
    required this.defaultPaise,
    required this.frequency,
  });

  final String id;
  final String name;

  /// Suggested amount when building a schedule. A schedule line sets the amount that is actually charged.
  final int defaultPaise;
  final FeeFrequency frequency;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'defaultPaise': defaultPaise,
    'frequency': frequency.name,
  };

  factory FeeType.fromJson(Map<String, dynamic> j) => FeeType(
    id: j['id'] as String,
    name: j['name'] as String,
    defaultPaise: (j['defaultPaise'] as num).toInt(),
    frequency: _frequencyFrom(j['frequency'] as String?),
  );
}

/// One fee type inside a schedule, with the amount for that group.
class ScheduleLine {
  const ScheduleLine({required this.feeTypeId, required this.paise});

  final String feeTypeId;
  final int paise;

  Map<String, dynamic> toJson() => {'feeTypeId': feeTypeId, 'paise': paise};

  factory ScheduleLine.fromJson(Map<String, dynamic> j) => ScheduleLine(
    feeTypeId: j['feeTypeId'] as String,
    paise: (j['paise'] as num).toInt(),
  );
}

/// The fees for one group: a class, a bus route or a hostel block.
class FeeSchedule {
  const FeeSchedule({
    required this.id,
    required this.name,
    required this.groupKind,
    required this.lines,
  });

  final String id;
  final String name;
  final FeeGroupKind groupKind;
  final List<ScheduleLine> lines;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'groupKind': groupKind.name,
    'lines': [for (final l in lines) l.toJson()],
  };

  factory FeeSchedule.fromJson(Map<String, dynamic> j) => FeeSchedule(
    id: j['id'] as String,
    name: j['name'] as String,
    groupKind: _groupKindFrom(j['groupKind'] as String?),
    lines: [
      for (final m in (j['lines'] as List? ?? const []))
        ScheduleLine.fromJson(Map<String, dynamic>.from(m as Map)),
    ],
  );
}

/// A record that a student was given a schedule. Instalments carry the schedule id too.
class FeeAssignment {
  const FeeAssignment({
    required this.studentId,
    required this.scheduleId,
    required this.at,
  });

  final String studentId;
  final String scheduleId;
  final DateTime at;

  Map<String, dynamic> toJson() => {
    'studentId': studentId,
    'scheduleId': scheduleId,
    'at': at.toIso8601String(),
  };

  factory FeeAssignment.fromJson(Map<String, dynamic> j) => FeeAssignment(
    studentId: j['studentId'] as String,
    scheduleId: j['scheduleId'] as String,
    at: _parse(j['at']),
  );
}

/// Money held for a student and refunded later, such as a hostel caution deposit. Not a fee.
class FeeDeposit {
  const FeeDeposit({
    required this.id,
    required this.studentId,
    required this.payerName,
    required this.paise,
    required this.date,
    required this.at,
  });

  final String id;
  final String studentId;
  final String payerName;
  final int paise;
  final DateTime date;
  final DateTime at;

  Map<String, dynamic> toJson() => {
    'id': id,
    'studentId': studentId,
    'payerName': payerName,
    'paise': paise,
    'date': date.toIso8601String(),
    'at': at.toIso8601String(),
  };

  factory FeeDeposit.fromJson(Map<String, dynamic> j) => FeeDeposit(
    id: j['id'] as String,
    studentId: j['studentId'] as String,
    payerName: (j['payerName'] as String?) ?? '',
    paise: (j['paise'] as num).toInt(),
    date: _parse(j['date']),
    at: _parse(j['at']),
  );
}

/// An amount kept from a deposit, with the reason. Required reason.
class FeeDepositDeduction {
  const FeeDepositDeduction({
    required this.id,
    required this.depositId,
    required this.paise,
    required this.reason,
    required this.at,
  });

  final String id;
  final String depositId;
  final int paise;
  final String reason;
  final DateTime at;

  Map<String, dynamic> toJson() => {
    'id': id,
    'depositId': depositId,
    'paise': paise,
    'reason': reason,
    'at': at.toIso8601String(),
  };

  factory FeeDepositDeduction.fromJson(Map<String, dynamic> j) =>
      FeeDepositDeduction(
        id: j['id'] as String,
        depositId: j['depositId'] as String,
        paise: (j['paise'] as num).toInt(),
        reason: (j['reason'] as String?) ?? '',
        at: _parse(j['at']),
      );
}

/// Deposit money given back to someone when the student leaves.
class FeeDepositRefund {
  const FeeDepositRefund({
    required this.id,
    required this.depositId,
    required this.paise,
    required this.payeeName,
    required this.at,
  });

  final String id;
  final String depositId;
  final int paise;
  final String payeeName;
  final DateTime at;

  Map<String, dynamic> toJson() => {
    'id': id,
    'depositId': depositId,
    'paise': paise,
    'payeeName': payeeName,
    'at': at.toIso8601String(),
  };

  factory FeeDepositRefund.fromJson(Map<String, dynamic> j) => FeeDepositRefund(
    id: j['id'] as String,
    depositId: j['depositId'] as String,
    paise: (j['paise'] as num).toInt(),
    payeeName: (j['payeeName'] as String?) ?? '',
    at: _parse(j['at']),
  );
}

/// Totals for one fee type across the plan.
class FeeTypeTotals {
  const FeeTypeTotals({
    required this.name,
    required this.duePaise,
    required this.paidPaise,
  });

  final String name;
  final int duePaise;
  final int paidPaise;

  int get outstandingPaise => duePaise - paidPaise;
}

/// One period an instalment falls in: a month, a term, or the single once-off date.
class FeePeriod {
  const FeePeriod({
    required this.key,
    required this.label,
    required this.start,
  });

  /// Stable id used in instalment ids, so generating twice creates nothing new.
  final String key;
  final String label;
  final DateTime start;
}

/// Periods for a fee of [frequency] starting at [from], covering [months] months.
///
/// - once: one period at the start.
/// - monthly: one period per month.
/// - perTerm: three terms a year, starting in [academicStartMonth] and every four months after it. Only terms that start inside the range are included.
List<FeePeriod> instalmentPeriods({
  required FeeFrequency frequency,
  required DateTime from,
  required int months,
  required int academicStartMonth,
}) {
  final start = DateTime(from.year, from.month, 1);
  final end = DateTime(start.year, start.month + months, 1);
  switch (frequency) {
    case FeeFrequency.once:
      return [FeePeriod(key: 'once', label: 'once', start: start)];
    case FeeFrequency.monthly:
      return [
        for (var i = 0; i < months; i++)
          () {
            final d = DateTime(start.year, start.month + i, 1);
            final key = '${d.year}-${d.month.toString().padLeft(2, '0')}';
            return FeePeriod(key: key, label: key, start: d);
          }(),
      ];
    case FeeFrequency.perTerm:
      // Check every school year that touches the range, so a range starting in January still finds the April terms of that year.
      final out = <FeePeriod>[];
      for (var year = start.year - 1; year <= end.year; year++) {
        for (var k = 0; k < 3; k++) {
          final termStart = DateTime(year, academicStartMonth + 4 * k, 1);
          if (!termStart.isBefore(start) && termStart.isBefore(end)) {
            out.add(
              FeePeriod(
                key: 'AY$year-T${k + 1}',
                label: 'Term ${k + 1}, $year-${(year + 1) % 100}',
                start: termStart,
              ),
            );
          }
        }
      }
      return out;
  }
}
