import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/fees/fee_plan.dart';
import 'package:monova_app/core/fees/fee_structure.dart';

final _at = DateTime(2027, 3, 1);

FeePlan _base() {
  var p = const FeePlan(id: 'plan-1', name: 'Hostel, 2027');
  p = p.addStudent(const FeeStudent(id: 's1', name: 'Asha'));
  p = p.addStudent(const FeeStudent(id: 's2', name: 'Ravi'));
  p = p.addFeeType(
    const FeeType(
      id: 'mess',
      name: 'Mess',
      defaultPaise: 300000,
      frequency: FeeFrequency.monthly,
    ),
  );
  p = p.addFeeType(
    const FeeType(
      id: 'exam',
      name: 'Exam',
      defaultPaise: 50000,
      frequency: FeeFrequency.once,
    ),
  );
  p = p.addSchedule(
    const FeeSchedule(
      id: 'block-b',
      name: 'Hostel block B',
      groupKind: FeeGroupKind.block,
      lines: [
        ScheduleLine(feeTypeId: 'mess', paise: 300000),
        ScheduleLine(feeTypeId: 'exam', paise: 50000),
      ],
    ),
  );
  return p;
}

void main() {
  group('instalment periods', () {
    test('monthly gives one period per month', () {
      final periods = instalmentPeriods(
        frequency: FeeFrequency.monthly,
        from: DateTime(2027, 4, 15),
        months: 3,
        academicStartMonth: 4,
      );
      expect(periods.map((p) => p.key), ['2027-04', '2027-05', '2027-06']);
    });

    test('per term gives the three terms of the school year', () {
      final periods = instalmentPeriods(
        frequency: FeeFrequency.perTerm,
        from: DateTime(2027, 4, 1),
        months: 12,
        academicStartMonth: 4,
      );
      expect(periods.map((p) => p.key), [
        'AY2027-T1',
        'AY2027-T2',
        'AY2027-T3',
      ]);
    });

    test(
      'a range starting in January still finds that year\'s April terms',
      () {
        final periods = instalmentPeriods(
          frequency: FeeFrequency.perTerm,
          from: DateTime(2027, 1, 1),
          months: 12,
          academicStartMonth: 4,
        );
        expect(periods.map((p) => p.key), [
          'AY2027-T1',
          'AY2027-T2',
          'AY2027-T3',
        ]);
      },
    );

    test('once gives a single period', () {
      final periods = instalmentPeriods(
        frequency: FeeFrequency.once,
        from: DateTime(2027, 4, 1),
        months: 12,
        academicStartMonth: 4,
      );
      expect(periods, hasLength(1));
    });
  });

  group('schedules and instalments', () {
    test('assigning a schedule creates every instalment for each student', () {
      final p = _base().assignSchedule(
        studentIds: const ['s1', 's2'],
        scheduleId: 'block-b',
        from: DateTime(2027, 4, 1),
        months: 3,
        at: _at,
      );
      // Per student: 3 monthly mess instalments and 1 exam fee.
      expect(p.items.where((i) => i.studentId == 's1'), hasLength(4));
      expect(p.items.where((i) => i.studentId == 's2'), hasLength(4));
      expect(p.assignments, hasLength(2));
      final mess = p.items
          .where((i) => i.feeTypeId == 'mess' && i.studentId == 's1')
          .toList();
      expect(mess.map((i) => i.title), [
        'Mess 2027-04',
        'Mess 2027-05',
        'Mess 2027-06',
      ]);
      expect(mess.first.dueDate, DateTime(2027, 4, 10));
    });

    test('running the same assignment again creates nothing new', () {
      final once = _base().assignSchedule(
        studentIds: const ['s1'],
        scheduleId: 'block-b',
        from: DateTime(2027, 4, 1),
        months: 3,
        at: _at,
      );
      final twice = once.assignSchedule(
        studentIds: const ['s1'],
        scheduleId: 'block-b',
        from: DateTime(2027, 4, 1),
        months: 3,
        at: _at,
      );
      expect(twice.items, hasLength(once.items.length));
      expect(twice.assignments, hasLength(1));
    });

    test('extending the months adds only the new instalments', () {
      final three = _base().assignSchedule(
        studentIds: const ['s1'],
        scheduleId: 'block-b',
        from: DateTime(2027, 4, 1),
        months: 3,
        at: _at,
      );
      final five = three.assignSchedule(
        studentIds: const ['s1'],
        scheduleId: 'block-b',
        from: DateTime(2027, 4, 1),
        months: 5,
        at: _at,
      );
      expect(
        five.items.where((i) => i.feeTypeId == 'mess' && i.studentId == 's1'),
        hasLength(5),
      );
      expect(
        five.items.where((i) => i.feeTypeId == 'exam' && i.studentId == 's1'),
        hasLength(1),
      );
    });

    test('bad input is refused', () {
      expect(
        () => _base().assignSchedule(
          studentIds: const ['s1'],
          scheduleId: 'missing',
          from: _at,
          months: 3,
          at: _at,
        ),
        throwsArgumentError,
      );
      expect(
        () => _base().assignSchedule(
          studentIds: const ['s1'],
          scheduleId: 'block-b',
          from: _at,
          months: 0,
          at: _at,
        ),
        throwsArgumentError,
      );
      expect(
        () => _base().assignSchedule(
          studentIds: const ['nobody'],
          scheduleId: 'block-b',
          from: _at,
          months: 3,
          at: _at,
        ),
        throwsArgumentError,
      );
    });

    test('a schedule must use known fee types with amounts above zero', () {
      expect(
        () => _base().addSchedule(
          const FeeSchedule(
            id: 'x',
            name: 'X',
            groupKind: FeeGroupKind.route,
            lines: [ScheduleLine(feeTypeId: 'nope', paise: 100)],
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => _base().addSchedule(
          const FeeSchedule(
            id: 'x',
            name: 'X',
            groupKind: FeeGroupKind.route,
            lines: [ScheduleLine(feeTypeId: 'mess', paise: 0)],
          ),
        ),
        throwsArgumentError,
      );
    });

    test('fee type names are unique within the plan', () {
      expect(
        () => _base().addFeeType(
          const FeeType(
            id: 'mess2',
            name: 'mess',
            defaultPaise: 1,
            frequency: FeeFrequency.once,
          ),
        ),
        throwsArgumentError,
      );
    });
  });

  group('deposits', () {
    FeePlan withDeposit() => _base().addDeposit(
      FeeDeposit(
        id: 'd1',
        studentId: 's1',
        payerName: 'Father',
        paise: 500000,
        date: DateTime(2027, 4, 1),
        at: _at,
      ),
    );

    test('a deduction needs a reason and cannot exceed the balance', () {
      final p = withDeposit();
      expect(p.depositBalanceOf('d1'), 500000);
      expect(
        () => p.addDepositDeduction(
          FeeDepositDeduction(
            id: 'x1',
            depositId: 'd1',
            paise: 1000,
            reason: ' ',
            at: _at,
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => p.addDepositDeduction(
          FeeDepositDeduction(
            id: 'x2',
            depositId: 'd1',
            paise: 600000,
            reason: 'Broken window',
            at: _at,
          ),
        ),
        throwsArgumentError,
      );
    });

    test(
      'deductions and refunds reduce the balance, and never go below zero',
      () {
        var p = withDeposit();
        p = p.addDepositDeduction(
          FeeDepositDeduction(
            id: 'x1',
            depositId: 'd1',
            paise: 50000,
            reason: 'Broken window',
            at: _at,
          ),
        );
        expect(p.depositBalanceOf('d1'), 450000);
        p = p.addDepositRefund(
          FeeDepositRefund(
            id: 'r1',
            depositId: 'd1',
            paise: 450000,
            payeeName: 'Father',
            at: _at,
          ),
        );
        expect(p.depositBalanceOf('d1'), 0);
        expect(
          () => p.addDepositRefund(
            FeeDepositRefund(
              id: 'r2',
              depositId: 'd1',
              paise: 1,
              payeeName: 'Father',
              at: _at,
            ),
          ),
          throwsArgumentError,
        );
      },
    );

    test('deposits do not change fee balances or totals', () {
      final withFees = _base().assignSchedule(
        studentIds: const ['s1'],
        scheduleId: 'block-b',
        from: DateTime(2027, 4, 1),
        months: 3,
        at: _at,
      );
      final beforeTotal = withFees
          .summaryFor('s1', DateTime(2027, 4, 15))
          .outstandingPaise;
      final p = withFees.addDeposit(
        FeeDeposit(
          id: 'd1',
          studentId: 's1',
          payerName: 'Father',
          paise: 500000,
          date: DateTime(2027, 4, 1),
          at: _at,
        ),
      );
      expect(
        p.summaryFor('s1', DateTime(2027, 4, 15)).outstandingPaise,
        beforeTotal,
      );
      expect(
        p.totalsByFeeType().fold<int>(0, (s, t) => s + t.duePaise),
        withFees.totalsByFeeType().fold<int>(0, (s, t) => s + t.duePaise),
      );
    });
  });

  group('totals and saving', () {
    test('totals show due and paid for each fee type', () {
      var p = _base().assignSchedule(
        studentIds: const ['s1', 's2'],
        scheduleId: 'block-b',
        from: DateTime(2027, 4, 1),
        months: 3,
        at: _at,
      );
      p = p.recordPayment(
        id: 'pay1',
        studentId: 's1',
        payerName: 'Father',
        paise: 300000,
        date: DateTime(2027, 4, 5),
        at: _at,
      );
      final totals = {for (final t in p.totalsByFeeType()) t.name: t};
      expect(
        totals['Mess']!.duePaise,
        1800000,
        reason: '2 students × 3 months × ₹3,000',
      );
      // The exam fee and the April mess fee are both due 10 April; ties are broken by id, so the exam fee is cleared first.
      expect(totals['Exam']!.duePaise, 100000);
      expect(totals['Exam']!.paidPaise, 50000);
      expect(totals['Mess']!.paidPaise, 250000);
    });

    test('a plan with schedules and deposits reloads unchanged', () {
      var p = _base().assignSchedule(
        studentIds: const ['s1'],
        scheduleId: 'block-b',
        from: DateTime(2027, 4, 1),
        months: 2,
        at: _at,
      );
      p = p.addDeposit(
        FeeDeposit(
          id: 'd1',
          studentId: 's1',
          payerName: 'Father',
          paise: 500000,
          date: DateTime(2027, 4, 1),
          at: _at,
        ),
      );
      final reloaded = FeePlan.fromJson(
        jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>,
      );
      expect(reloaded.items.length, p.items.length);
      expect(reloaded.schedules.single.lines.length, 2);
      expect(reloaded.depositBalanceOf('d1'), 500000);
      expect(reloaded.academicYearStartMonth, 4);
    });

    test('an old plan without the new fields still loads', () {
      final old = {
        'id': 'old',
        'name': 'Old plan',
        'students': [],
        'items': [],
        'adjustments': [],
        'payments': [],
        'refunds': [],
        'creditUses': [],
      };
      final p = FeePlan.fromJson(old);
      expect(p.feeTypes, isEmpty);
      expect(p.deposits, isEmpty);
      expect(p.academicYearStartMonth, 4);
    });
  });
}
