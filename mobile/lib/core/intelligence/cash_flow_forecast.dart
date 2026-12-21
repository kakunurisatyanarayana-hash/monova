import '../entry_store.dart';
import '../format.dart';
import 'insight.dart';

/// A dated amount in the future: a due payment, an expected receipt, or a hypothetical decision.
class ScheduledFlow {
  const ScheduledFlow({
    required this.on,
    required this.cents,
    required this.label,
    required this.verified,
    this.isInflow = false,
  });

  final DateTime on;

  /// Always positive. [isInflow] says which way it moves the balance.
  final int cents;
  final String label;
  final bool isInflow;

  /// False for expected but unconfirmed receipts.
  final bool verified;
}

class ForecastDay {
  const ForecastDay({required this.day, required this.balanceCents});

  final DateTime day;
  final int balanceCents;
}

class CashFlowForecast {
  const CashFlowForecast({
    required this.days,
    required this.shortfallOn,
    required this.lowestCents,
    required this.usesEstimate,
    required this.insights,
  });

  /// One entry per day, ending the day's movements.
  final List<ForecastDay> days;

  /// First day the balance goes below zero, or null.
  final DateTime? shortfallOn;
  final int lowestCents;

  /// True when an estimated daily spending figure was applied.
  final bool usesEstimate;
  final List<Insight> insights;
}

class CashFlowForecaster {
  CashFlowForecaster._();

  /// Average daily spending over [windowDays] before [today], from recorded expenses.
  /// This is an estimate: it is the only figure the forecast can't verify.
  static int averageDailySpendCents(
    Iterable<MoneyEntry> entries,
    DateTime today, {
    int windowDays = 30,
  }) {
    final end = _day(today);
    final start = DateTime(end.year, end.month, end.day - windowDays);
    var total = 0;
    for (final e in entries) {
      if (e.income) continue;
      final d = _day(e.date);
      if (!d.isBefore(start) && d.isBefore(end)) total += e.cents;
    }
    return (total / windowDays).round();
  }

  /// Projects the balance for [days] days from [today].
  ///
  /// Dues dated before [today] are still unpaid, so they are applied on day one.
  /// [whatIf] flows are added to the projection only; no record is changed.
  static CashFlowForecast forecast({
    required DateTime today,
    required int openingCents,
    required List<ScheduledFlow> scheduled,
    int dailySpendCents = 0,
    int days = 30,
    List<ScheduledFlow> whatIf = const [],
  }) {
    final start = _day(today);
    final flows = [...scheduled, ...whatIf];
    var balance = openingCents;
    var lowest = openingCents;
    DateTime? shortfallOn;
    var shortfallPathVerified = true;
    var shortfallBalance = 0;
    var usedUnverifiedFlow = false;
    final out = <ForecastDay>[];

    for (var i = 0; i < days; i++) {
      final day = DateTime(start.year, start.month, start.day + i);
      balance -= dailySpendCents;
      for (final f in flows) {
        final fd = _day(f.on);
        final applyOn = fd.isBefore(start) ? start : fd;
        if (applyOn != day) continue;
        balance += f.isInflow ? f.cents : -f.cents;
        if (!f.verified) usedUnverifiedFlow = true;
      }
      out.add(ForecastDay(day: day, balanceCents: balance));
      if (balance < lowest) lowest = balance;
      if (balance < 0 && shortfallOn == null) {
        shortfallOn = day;
        shortfallBalance = balance;
        shortfallPathVerified = dailySpendCents == 0 && !usedUnverifiedFlow;
      }
    }

    final insights = <Insight>[];
    if (shortfallOn != null) {
      final spendNote = dailySpendCents > 0
          ? ', plus an estimated ${money(dailySpendCents / 100)} a day of spending (average of the last 30 days)'
          : '';
      insights.add(
        Insight(
          severity: InsightSeverity.urgent,
          title: 'Cash may run short on ${dayLabel(shortfallOn)}',
          why:
              'Starting from ${money(openingCents / 100)}, and applying recorded dues'
              '${whatIf.isNotEmpty ? ', the decision you are testing,' : ''}'
              ' and expected receipts$spendNote, the balance falls to '
              '${money(shortfallBalance / 100)} on that day.',
          verified: shortfallPathVerified,
          nextStep: 'Add money to the account before that day, or move a payment later.',
          route: '/accounts',
        ),
      );
    }

    return CashFlowForecast(
      days: out,
      shortfallOn: shortfallOn,
      lowestCents: lowest,
      usesEstimate: dailySpendCents > 0,
      insights: insights,
    );
  }

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
}
