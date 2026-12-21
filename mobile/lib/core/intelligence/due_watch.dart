import '../format.dart';
import 'insight.dart';

/// A payment the user owes, or money owed to them, that is not yet marked paid or received.
class DueItem {
  const DueItem({
    required this.title,
    required this.cents,
    required this.on,
    required this.verified,
    this.isIncoming = false,
    this.route = '/money',
  });

  final String title;
  final int cents;
  final DateTime on;

  /// True for money owed to the user (a receivable), false for money the user owes.
  final bool isIncoming;

  /// False when the date or amount is an estimate, such as an unconfirmed schedule.
  final bool verified;

  /// Screen where the item is settled or followed up.
  final String route;
}

/// Turns open dues and collections into insights, by date only. Callers must pass only items
/// that are still open, so paid items are never raised.
class DueWatch {
  DueWatch._();

  static List<Insight> review({
    required DateTime today,
    required List<DueItem> items,
    int windowDays = 7,
  }) {
    final day = DateTime(today.year, today.month, today.day);
    final limit = DateTime(day.year, day.month, day.day + windowDays);
    final ranked = <({int rank, DateTime on, Insight insight})>[];

    for (final item in items) {
      final due = DateTime(item.on.year, item.on.month, item.on.day);
      final amount = money(item.cents / 100);
      final dateText = dayLabel(due);

      if (due.isBefore(day)) {
        ranked.add((
          rank: item.isIncoming ? 1 : 0,
          on: due,
          insight: item.isIncoming
              ? Insight(
                  severity: InsightSeverity.watch,
                  title: 'Collect ${item.title}',
                  why: '$amount was expected by $dateText and has not been received.',
                  verified: item.verified,
                  nextStep: 'Follow up with the person who owes it.',
                  route: item.route,
                )
              : Insight(
                  severity: InsightSeverity.urgent,
                  title: 'Overdue: ${item.title}',
                  why: '$amount was due on $dateText and is not marked paid.',
                  verified: item.verified,
                  nextStep: 'Pay it, or mark it paid if it was settled another way.',
                  route: item.route,
                ),
        ));
      } else if (!item.isIncoming && !due.isAfter(limit)) {
        final days = due.difference(day).inDays;
        ranked.add((
          rank: 2,
          on: due,
          insight: Insight(
            severity: InsightSeverity.watch,
            title: 'Due soon: ${item.title}',
            why: '$amount is due on $dateText, in $days day${days == 1 ? '' : 's'}.',
            verified: item.verified,
            nextStep: 'Make sure the money is available before $dateText.',
            route: item.route,
          ),
        ));
      }
    }

    ranked.sort((a, b) {
      final r = a.rank.compareTo(b.rank);
      return r != 0 ? r : a.on.compareTo(b.on);
    });
    return [for (final r in ranked) r.insight];
  }
}
