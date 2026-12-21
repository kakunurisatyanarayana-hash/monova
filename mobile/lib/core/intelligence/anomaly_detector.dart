import 'dart:math' as math;

import '../entry_store.dart';
import '../format.dart';
import 'insight.dart';

/// Flags expenses that are unusually large for their category.
///
/// For each expense, the average and spread are taken from the OTHER expenses in the same
/// category over the window, so one large entry does not hide itself. Only recorded amounts
/// are used, so every insight is verified.
class AnomalyDetector {
  AnomalyDetector._();

  static List<Insight> expenseOutliers(
    List<MoneyEntry> entries, {
    required DateTime today,
    int windowDays = 180,
    int minOthers = 5,
    double sigmas = 3,
    double minRatio = 1.5,
    int maxResults = 5,
  }) {
    final end = DateTime(today.year, today.month, today.day + 1);
    final start = DateTime(today.year, today.month, today.day - windowDays);
    final byCategory = <String, List<MoneyEntry>>{};
    for (final e in entries) {
      if (e.income) continue;
      if (e.date.isBefore(start) || !e.date.isBefore(end)) continue;
      byCategory.putIfAbsent(e.category, () => []).add(e);
    }

    final flagged = <({MoneyEntry entry, double mean, int count, double ratio})>[];
    for (final group in byCategory.values) {
      if (group.length < minOthers + 1) continue;
      final total = group.fold<int>(0, (s, e) => s + e.cents);
      for (final e in group) {
        final others = group.length - 1;
        final mean = (total - e.cents) / others;
        var sq = 0.0;
        for (final o in group) {
          if (identical(o, e)) continue;
          sq += math.pow(o.cents - mean, 2).toDouble();
        }
        final sd = math.sqrt(sq / others);
        final isOutlier = e.cents > mean + sigmas * sd && e.cents >= mean * minRatio;
        if (isOutlier && mean > 0) {
          flagged.add((entry: e, mean: mean, count: others, ratio: e.cents / mean));
        }
      }
    }

    flagged.sort((a, b) => b.ratio.compareTo(a.ratio));
    return [
      for (final f in flagged.take(maxResults))
        Insight(
          severity: InsightSeverity.watch,
          title: 'Unusually large ${f.entry.category.isEmpty ? 'expense' : f.entry.category}: ${f.entry.title}',
          why:
              '${money(f.entry.cents / 100)} is well above your usual '
              '${money(f.mean / 100)} for this category over the last $windowDays days '
              '(compared with ${f.count} other entries).',
          verified: true,
          nextStep: 'Check that the amount is right. Correct it if it was typed wrongly.',
          route: '/ledger',
        ),
    ];
  }
}
