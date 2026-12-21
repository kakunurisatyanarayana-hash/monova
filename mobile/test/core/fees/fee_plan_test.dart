import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/fees/fee_plan.dart';

final _today = DateTime(2026, 12, 21);

FeePlan _plan() {
  var p = const FeePlan(id: 'plan-1', name: 'Class 5, Term 2');
  p = p.addStudent(const FeeStudent(id: 's1', name: 'Asha'));
  p = p.addItem(FeeItem(id: 't1', studentId: 's1', title: 'Tuition', amountPaise: 100000, dueDate: DateTime(2026, 11, 10)));
  p = p.addItem(FeeItem(id: 'x1', studentId: 's1', title: 'Transport', amountPaise: 50000, dueDate: DateTime(2027, 1, 10)));
  return p;
}

FeePlan _pay(FeePlan p, String id, int paise, {DateTime? on, String payer = 'Parent'}) => p.recordPayment(
  id: id,
  studentId: 's1',
  payerName: payer,
  paise: paise,
  date: on ?? DateTime(2026, 12, 1),
  at: on ?? DateTime(2026, 12, 1),
);

void main() {
  group('payments', () {
    test('clear the oldest due fee first and the rest stays due', () {
      var p = _pay(_plan(), 'p1', 60000);
      expect(p.paidByItem(), {'t1': 60000});
      final s = p.summaryFor('s1', _today);
      expect(s.outstandingPaise, 90000);
      expect(s.overduePaise, 40000, reason: 'tuition is past due and still partly unpaid');
      expect(p.statusOf(p.itemById('t1')!, _today), FeeStatus.overdue);

      p = _pay(p, 'p2', 50000);
      expect(p.paidByItem(), {'t1': 100000, 'x1': 10000});
      expect(p.statusOf(p.itemById('t1')!, _today), FeeStatus.paid);
      expect(p.statusOf(p.itemById('x1')!, _today), FeeStatus.partial);
      expect(p.summaryFor('s1', _today).creditPaise, 0);
    });

    test('money from a parent and from the student count toward the same fee', () {
      var p = _pay(_plan(), 'p1', 30000, payer: 'Father');
      p = _pay(p, 'p2', 20000, payer: 'Student');
      expect(p.paidByItem()['t1'], 50000);
      expect(p.summaryFor('s1', _today).paidPaise, 50000);
    });

    test('overpayment stays as credit and is applied when a new fee is added', () {
      var p = _pay(_plan(), 'p1', 150000);
      expect(p.paidByItem(), {'t1': 100000, 'x1': 50000});
      expect(p.summaryFor('s1', _today).creditPaise, 0);

      final withBook = _plan().recordPayment(
        id: 'p9',
        studentId: 's1',
        payerName: 'Parent',
        paise: 170000,
        date: DateTime(2026, 12, 1),
        at: DateTime(2026, 12, 1),
      );
      expect(withBook.summaryFor('s1', _today).creditPaise, 20000);

      final added = withBook.addItem(
        FeeItem(id: 'b1', studentId: 's1', title: 'Books', amountPaise: 30000, dueDate: DateTime(2027, 2, 1)),
      );
      expect(added.paidByItem()['b1'], 20000, reason: 'credit applied to the new fee automatically');
      expect(added.summaryFor('s1', _today).creditPaise, 0);
      expect(added.statusOf(added.itemById('b1')!, _today), FeeStatus.partial);
    });

    test('an exact payment clears the fee and leaves no credit', () {
      final p = _pay(_plan(), 'p1', 150000);
      final s = p.summaryFor('s1', _today);
      expect(s.outstandingPaise, 0);
      expect(s.creditPaise, 0);
    });

    test('a zero or negative payment is refused', () {
      expect(() => _pay(_plan(), 'p1', 0), throwsArgumentError);
    });
  });

  group('waivers', () {
    test('a waiver reduces the fee and cannot go below what has been paid', () {
      var p = _plan().addAdjustment(
        FeeAdjustment(
          id: 'a1',
          feeItemId: 't1',
          kind: FeeAdjustmentKind.waiver,
          paise: 20000,
          reason: 'Scholarship',
          at: _today,
        ),
      );
      expect(p.dueOf(p.itemById('t1')!), 80000);

      p = _pay(p, 'p1', 80000);
      expect(p.statusOf(p.itemById('t1')!, _today), FeeStatus.paid);
      expect(
        () => p.addAdjustment(
          FeeAdjustment(id: 'a2', feeItemId: 't1', kind: FeeAdjustmentKind.discount, paise: 30000, reason: '', at: _today),
        ),
        throwsArgumentError,
      );
    });

    test('a fully waived fee shows as waived', () {
      final p = _plan().addAdjustment(
        FeeAdjustment(id: 'a1', feeItemId: 'x1', kind: FeeAdjustmentKind.waiver, paise: 50000, reason: 'Free bus', at: _today),
      );
      expect(p.statusOf(p.itemById('x1')!, _today), FeeStatus.waived);
    });
  });

  group('refunds', () {
    test('a refund takes unused credit first', () {
      // Fees total 150000; this payment leaves 50000 as credit.
      final withCredit = _pay(_plan(), 'p2', 200000);
      expect(withCredit.unusedCreditOf(withCredit.payments.single), 50000);
      final refunded = withCredit.addRefund(id: 'r1', paymentId: 'p2', paise: 30000, reason: 'Excess', at: _today);
      expect(refunded.paidByItem(), {'t1': 100000, 'x1': 50000}, reason: 'both fees stay fully paid');
      expect(refunded.unusedCreditOf(refunded.payments.single), 20000);
    });

    test('once credit is used up, a refund reverses the latest allocations', () {
      final p = _pay(_plan(), 'p1', 120000);
      expect(p.paidByItem(), {'t1': 100000, 'x1': 20000});
      final refunded = p.addRefund(id: 'r1', paymentId: 'p1', paise: 30000, reason: 'Withdrawn', at: _today);
      expect(refunded.paidByItem(), {'t1': 90000}, reason: 'the 20000 on transport and 10000 of tuition are reversed');
      expect(refunded.statusOf(refunded.itemById('x1')!, _today), FeeStatus.unpaid);
    });

    test('a refund cannot be more than the payment has left', () {
      final p = _pay(_plan(), 'p1', 120000);
      final refunded = p.addRefund(id: 'r1', paymentId: 'p1', paise: 90000, reason: '', at: _today);
      expect(
        () => refunded.addRefund(id: 'r2', paymentId: 'p1', paise: 30001, reason: '', at: _today),
        throwsArgumentError,
      );
    });
  });

  test('every operation returns a new plan and leaves the old one unchanged', () {
    final before = _plan();
    final after = _pay(before, 'p1', 50000);
    expect(before.payments, isEmpty);
    expect(after.payments, hasLength(1));
  });

  test('a saved plan reloads with the same balances', () {
    var p = _pay(_plan(), 'p1', 120000);
    p = p.addRefund(id: 'r1', paymentId: 'p1', paise: 30000, reason: 'Withdrawn', at: _today);
    final reloaded = FeePlan.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
    expect(reloaded.paidByItem(), p.paidByItem());
    expect(reloaded.summaryFor('s1', _today).outstandingPaise, p.summaryFor('s1', _today).outstandingPaise);
    expect(reloaded.payments.single.date, DateTime(2026, 12, 1));
  });
}
