import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/entry_store.dart';
import 'package:monova_app/core/format.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/loans.dart';
import 'package:monova_app/core/property_store.dart';
import 'package:monova_app/core/reminder_feed.dart';
import 'package:monova_app/core/reminders.dart';
import 'package:monova_app/core/sip.dart';

void main() {
  test('notification IDs are stable and kept separate from the daily digest range', () {
    expect(reminderNotificationId('auto-credit-a-b'), 746727061);
    expect(reminderNotificationId('auto-credit-a-b'), isNot(reminderNotificationId('auto-credit-a-c')));
    expect(reminderNotificationId(''), greaterThan(1000000));
  });
  final now = DateTime(2026, 12, 14);
  CreditAccount customer({
    bool paid = false,
    bool supplier = false,
    int months = 1,
  }) => CreditAccount(
    id: 'person',
    name: 'Shop person',
    phone: '',
    annualRatePercent: 0,
    compound: false,
    iOwe: supplier,
    creditMonths: months,
    bills: [
      CreditBill(
        id: 'bill',
        date: DateTime(2026, 12, 1),
        billerName: '',
        description: '',
        amountCents: 10000,
        finalCents: 10000,
      ),
    ],
    payments: paid
        ? [CreditPayment(id: 'pay', date: now, cents: 10000, note: '')]
        : [],
  );
  test('customer/supplier dates and amounts come from saved credit terms, with no interest or extra task', () {
    for (final supplier in [false, true]) {
      final list = recordRemindersFor(
        book: const PropertyBook(),
        loans: [],
        accounts: [customer(supplier: supplier)],
        now: now,
      );
      expect(list, hasLength(1));
      expect(list.single.dueAt, DateTime(2027, 1, 1, 9));
      expect(list.single.route, '/ledger/person');
      expect(list.single.notes, contains('100.00'));
    }
  });
  test(
    'paying off a bill removes its reminder; no credit period invents no date',
    () {
      expect(
        recordRemindersFor(
          book: const PropertyBook(),
          loans: [],
          accounts: [customer(paid: true)],
          now: now,
        ),
        isEmpty,
      );
      expect(
        recordRemindersFor(
          book: const PropertyBook(),
          loans: [],
          accounts: [customer(months: 0)],
          now: now,
        ),
        isEmpty,
      );
    },
  );
  test('purchase deadlines use real dates in every language', () {
    final original = currentLang;
    addTearDown(() => currentLang = original);
    for (final lang in AppLang.values) {
      currentLang = lang;
      final alerts = recordRemindersFor(
        book: const PropertyBook(),
        loans: [],
        now: now,
        purchases: [
          Purchase(
            id: 'device',
            name: 'Device',
            retailer: '',
            cents: 10000,
            date: now,
            warrantyMonths: 1,
            returnDays: 2,
            remindWarranty: true,
          ),
        ],
      );
      final warranty = alerts.singleWhere((r) => r.id == 'war-device');
      final returns = alerts.singleWhere((r) => r.id == 'auto-return-device');
      expect(warranty.dueAt, DateTime(2026, 12, 15, 9));
      expect(warranty.notes, contains(dayLabel(DateTime(2027, 1, 14))));
      expect(recordReminderSubtitle(warranty), contains(dayLabel(warranty.dueAt)));
      expect(returns.notes, contains(dayLabel(returns.dueAt)));
      expect(recordReminderSubtitle(returns), returns.notes);
      for (final alert in alerts) {
        expect(alert.notes, isNot(contains('{date}')), reason: lang.name);
      }
    }
  });
  test(
    'purchase reminders respect saved return periods and warranty opt-out',
    () {
      final purchase = Purchase(
        id: 'p',
        name: 'Device',
        retailer: '',
        cents: 10000,
        date: DateTime(2026, 12, 10),
        warrantyMonths: 12,
        returnDays: 7,
        remindWarranty: false,
      );
      final list = recordRemindersFor(
        book: const PropertyBook(),
        loans: [],
        purchases: [purchase],
        now: now,
      );
      expect(list, hasLength(1));
      expect(list.single.id, 'auto-return-p');
      expect(list.single.dueAt, DateTime(2026, 12, 17, 9));
      expect(
        recordRemindersFor(
          book: const PropertyBook(),
          loans: [],
          purchases: [purchase],
          now: DateTime(2026, 12, 18),
        ),
        isEmpty,
      );
    },
  );
  test(
    'a paid investment month advances automatically and keeps the same ID',
    () {
      final plan = SipPlan(
        id: 'sip',
        name: 'Savings',
        monthlyCents: 50000,
        dayOfMonth: 10,
        startDate: DateTime(2026, 12, 1),
      );
      final due = recordRemindersFor(
        book: const PropertyBook(),
        loans: [],
        plans: [plan],
        now: now,
      ).single;
      expect(due.dueAt, DateTime(2026, 12, 10, 9));
      final paid = recordRemindersFor(
        book: const PropertyBook(),
        loans: [],
        plans: [
          plan.copyWith(paidMonths: ['2026-12']),
        ],
        now: now,
      ).single;
      expect(paid.dueAt, DateTime(2027, 1, 10, 9));
      expect(paid.id, due.id);
      expect(paid.repeat, 'none');
    },
  );
  test('EMI alerts disappear after the final recorded payment; open loans invent no installment', () {
    final loan = Loan(
      id: 'l',
      name: 'Loan',
      kind: 'emi',
      principalCents: 10000,
      startDate: DateTime(2026, 11, 1),
      months: 1,
    );
    expect(
      recordRemindersFor(book: const PropertyBook(), loans: [loan], now: now),
      hasLength(1),
    );
    final complete = Loan(
      id: 'l',
      name: 'Loan',
      kind: 'emi',
      principalCents: 10000,
      startDate: loan.startDate,
      months: 1,
      payments: [LoanPayment(id: 'p', date: now, cents: 10000)],
    );
    expect(
      recordRemindersFor(
        book: const PropertyBook(),
        loans: [complete],
        now: now,
      ),
      isEmpty,
    );
    expect(
      recordRemindersFor(
        book: const PropertyBook(),
        loans: [
          Loan(
            id: 'o',
            name: 'Open',
            kind: 'open',
            principalCents: 10000,
            startDate: now,
          ),
        ],
        now: now,
      ),
      isEmpty,
    );
  });
}

