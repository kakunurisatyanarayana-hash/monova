import 'credit_ledger.dart';
import 'entry_store.dart';
import 'format.dart';
import 'i18n.dart';
import 'loans.dart';
import 'money_plans.dart';
import 'property_store.dart';
import 'reminders.dart';
import 'rent_status.dart';
import 'sip.dart';

/// Generated reminders are projections of records, never separate tasks to tick off.
bool isRecordReminder(Reminder r) =>
    r.id.startsWith('auto-') ||
    r.id.startsWith(loanReminderPrefix) ||
    r.id.startsWith(sipReminderPrefix) ||
    r.id.startsWith('war-');

/// Return notices already include their deadline. A warranty has two dates.
String recordReminderSubtitle(Reminder reminder) {
  if (reminder.id.startsWith('auto-return-')) return reminder.notes;
  final date = dayLabel(reminder.dueAt);
  if (reminder.id.startsWith('war-')) {
    return '${reminder.notes}\n${tr('shell_reminder')} · $date';
  }
  return '${reminder.notes} · $date';
}

class ReminderFeed {
  const ReminderFeed({required this.automatic, required this.personal});
  final List<Reminder> automatic;
  final List<Reminder> personal;
  List<Reminder> get all =>
      [...automatic, ...personal]..sort((a, b) => a.dueAt.compareTo(b.dueAt));
}

Future<ReminderFeed> loadReminderFeed({DateTime? now}) async {
  final time = now ?? DateTime.now();
  final (book, _) = await PropertyStore.loadWithRetention(time);
  return ReminderFeed(
    personal: (await ReminderStore.load())
        .where((r) => !isRecordReminder(r))
        .toList(),
    automatic: recordRemindersFor(
      book: book,
      loans: await LoanStore.load(),
      accounts: await CreditLedgerStore.load(),
      purchases: await EntryStore.loadPurchases(),
      plans: await SipStore.load(),
      goals: await PlansStore.loadGoals(),
      now: time,
    ),
  );
}

/// One current reminder per obligation, with stable IDs for replacing/cancelling alerts.
/// Completing a payment or changing a date updates this list automatically.
List<Reminder> recordRemindersFor({
  required PropertyBook book,
  required List<Loan> loans,
  required DateTime now,
  List<CreditAccount> accounts = const [],
  List<Purchase> purchases = const [],
  List<SipPlan> plans = const [],
  List<SavingsGoal> goals = const [],
}) {
  final result = <Reminder>[];
  final today = DateTime(now.year, now.month, now.day);
  void add(String id, String title, DateTime due, String route, String notes) {
    result.add(
      Reminder(
        id: id,
        title: title,
        dueAt: DateTime(due.year, due.month, due.day, 9),
        createdAt: now,
        route: route,
        notes: notes,
      ),
    );
  }

  for (final row in rentDueRows(book, now, windowDays: 31)) {
    final due = row.status.dueOn;
    add(
      'auto-rent-${row.tenancy.id}-${due.toIso8601String()}',
      row.tenancy.name,
      due,
      '/rent-due',
      '${tr('ws_dest_rent')} · ${money(row.status.owedCents / 100)}',
    );
  }
  for (final loan in loans) {
    final reminder = LoanStore.loanReminderFor(loan, now: now);
    if (reminder != null) {
      add(
        reminder.id,
        loan.name,
        reminder.dueAt,
        reminder.route,
        '${tr('home_loans_to_repay')} · ${money(loan.nextPaymentCents / 100)}',
      );
    }
  }
  for (final account in accounts) {
    // No invented repayment date when the account has no configured credit period.
    if (account.creditMonths <= 0 && account.creditDays <= 0) continue;
    final bills = account.interestMethod == CreditAccount.wholeBillInterest
        ? wholeBillBreakdowns(account, today)
        : billBreakdowns(account, today, computeStatement(account, today));
    for (final bill in bills) {
      if (bill.openCents <= 0 ||
          bill.closedOn != null ||
          bill.bill.date.isAfter(today)) {
        continue;
      }
      add(
        'auto-credit-${account.id}-${bill.bill.id}',
        account.name,
        overdueAfter(account, bill.bill.date),
        '/ledger/${account.id}',
        '${tr(account.iOwe ? 'home_to_pay' : 'home_to_receive')} · ${money(bill.openCents / 100)}',
      );
    }
  }
  for (final purchase in purchases) {
    final returns = purchase.returnBy;
    if (returns != null && !returns.isBefore(today)) {
      add(
        'auto-return-${purchase.id}',
        purchase.name,
        returns,
        '/purchases',
        trf('ledger_purchases_return_by', {'date': dayLabel(returns)}),
      );
    }
    final warranty = purchase.warrantyUntil;
    if (purchase.remindWarranty &&
        warranty != null &&
        !warranty.isBefore(today)) {
      add(
        'war-${purchase.id}',
        purchase.name,
        warranty.subtract(const Duration(days: 30)),
        '/purchases',
        trf('ledger_warranty_ends', {'date': dayLabel(warranty)}),
      );
    }
  }
  for (final plan in plans) {
    final unpaid = monthsDue(
      plan,
      today,
    ).where((m) => !plan.paidMonths.contains(m)).toList();
    DateTime due;
    if (unpaid.isNotEmpty) {
      due = DateTime.parse('${unpaid.first}-01');
      due = dueDateFor(plan, due.year, due.month);
    } else {
      due = dueDateFor(plan, today.year, today.month);
      if (due.isBefore(plan.startDate)) {
        due = dueDateFor(plan, plan.startDate.year, plan.startDate.month);
      }
      while (plan.paidMonths.contains(monthKeyOf(due)) ||
          due.isBefore(plan.startDate)) {
        due = dueDateFor(plan, due.year, due.month + 1);
      }
    }
    add(
      'sip-rem-${plan.id}',
      plan.name,
      due,
      '/sip',
      '${tr('ledger_svc_sip')} · ${money((unpaid.isEmpty ? plan.monthlyCents : pendingCents(plan, today)) / 100)}',
    );
  }
  for (final goal in goals) {
    if (!goal.reached && goal.dueDate != null) {
      add(
        'auto-goal-${goal.id}',
        goal.name,
        goal.dueDate!,
        '/plans',
        money(goal.remainingCents / 100),
      );
    }
  }
  return result..sort((a, b) => a.dueAt.compareTo(b.dueAt));
}
