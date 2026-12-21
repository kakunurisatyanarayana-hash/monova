import '../attention.dart';
import '../entry_store.dart';
import '../loans.dart';
import '../money_accounts.dart';
import 'anomaly_detector.dart';
import 'cash_flow_forecast.dart';
import 'due_watch.dart';
import 'insight.dart';

/// Builds the Home insights from what is already on the device. Pure: pass in what was loaded.
///
/// - Opening balance: bank, savings and cash accounts as the user recorded them.
/// - Scheduled outflows: the next unpaid instalment of each EMI loan.
/// - Daily spending: estimated from recorded expenses, excluding loan repayments (the EMIs are
///   already scheduled above, so counting them twice would overstate spending).
/// - Not included yet: credit-card bills, open (non-EMI) loans and money lent to others, because
///   they have no dated schedule in the records.
List<Insight> buildHomeInsights({
  required DateTime now,
  required List<MoneyEntry> entries,
  required List<MoneyAccount> accounts,
  required List<Loan> loans,
}) {
  final today = DateTime(now.year, now.month, now.day);

  final dues = <DueItem>[
    for (final l in loans)
      if (l.isEmi && l.nextPaymentCents > 0 && l.nextDueDate() != null)
        DueItem(
          title: 'EMI: ${l.name}',
          cents: l.nextPaymentCents,
          on: l.nextDueDate()!,
          verified: true,
          route: '/loans/${l.id}',
        ),
  ];

  final liquidCents = accounts
      .where((a) => a.kind == MoneyAccountKind.bank || a.kind == MoneyAccountKind.savings || a.kind == MoneyAccountKind.cash)
      .fold<int>(0, (s, a) => s + a.balanceCents);
  final hasBalances = accounts.any((a) => a.isAsset);

  final insights = <Insight>[
    // Without a recorded balance a forecast would start from zero and warn falsely, so skip it.
    if (hasBalances)
      ...CashFlowForecaster.forecast(
        today: today,
        openingCents: liquidCents,
        dailySpendCents: CashFlowForecaster.averageDailySpendCents(
          entries.where((e) => e.category != 'Loan repayment'),
          today,
        ),
        scheduled: [
          for (final d in dues) ScheduledFlow(on: d.on, cents: d.cents, label: d.title, verified: d.verified),
        ],
      ).insights,
    ...DueWatch.review(today: today, items: dues),
    ...AnomalyDetector.expenseOutliers(entries, today: today),
  ];

  // Urgent first, then watch, then info.
  return [for (final s in InsightSeverity.values) ...insights.where((i) => i.severity == s)];
}

/// Turns insights into rows for the Home attention card.
List<AttentionItem> insightAttentionItems(List<Insight> insights) => [
  for (final i in insights)
    AttentionItem(
      title: i.title,
      detail: i.verified ? i.why : '${i.why} (includes an estimate)',
      route: i.route ?? '/money',
      urgent: i.severity == InsightSeverity.urgent,
    ),
];

class HomeInsights {
  HomeInsights._();

  static Future<List<Insight>> load(DateTime now) async {
    final entries = await EntryStore.loadEntries();
    final accounts = await MoneyAccountStore.load();
    final loans = await LoanStore.load();
    return buildHomeInsights(now: now, entries: entries, accounts: accounts, loans: loans);
  }
}
