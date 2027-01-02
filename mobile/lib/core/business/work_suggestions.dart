import '../property_store.dart';
import '../fees/fee_plan.dart';

/// Keep plans distinct even when class names, sections or rolls match.
typedef Cohort = ({String plan, String group, String section});
Cohort cohortOf(FeePlan plan, FeeStudent student) =>
    (plan: plan.id, group: student.groupKey, section: student.sectionKey);

Map<Cohort, ({String label, FeeTotals totals})> feeGroups(
  List<FeePlan> plans,
  Map<String, Map<String, FeeStudentSummary>> summaries,
) {
  final rows = <Cohort, List<FeeStudentSummary>>{};
  final labels = <Cohort, String>{};
  for (final p in plans) {
    for (final s in p.students) {
      final key = cohortOf(p, s);
      labels[key] ??= [
        p.name,
        s.group.trim(),
        s.section.trim(),
      ].where((v) => v.isNotEmpty).join(' · ');
      (rows[key] ??= []).add(summaries[p.id]![s.id]!);
    }
  }
  return {
    for (final row in rows.entries)
      row.key: (label: labels[row.key]!, totals: FeeTotals(row.value)),
  };
}

/// Never assume a capacity for a table whose owner hasn't set one.
List<String> fittingTables(
  Map<String, Map<String, dynamic>> settings,
  Set<String> occupied,
  int guests,
) {
  if (guests < 1 || guests > 999) return [];
  final seats = <String, int>{
    for (final row in settings.entries)
      if (!occupied.contains(row.key) &&
          row.value['seats'] is int &&
          row.value['seats'] >= guests)
        row.key: row.value['seats'] as int,
  };
  return seats.keys.toList()..sort((a, b) {
    final diff = seats[a]!.compareTo(seats[b]!);
    return diff == 0 ? a.compareTo(b) : diff;
  });
}

typedef StayOption = ({Room room, int bed, DateTime start, DateTime end});

/// A busy bed can first become available at a checkout boundary.
/// Check the entire requested stay, including intervening reservations.
List<StayOption> stayOptions(
  Iterable<Room> rooms,
  List<Tenancy> stays,
  DateTime start,
  DateTime end, {
  bool alternatives = false,
}) {
  final nights = stayNights(start, end);
  if (nights <= 0) return [];
  final byRoom = <String, List<Tenancy>>{};
  for (final t in stays) {
    (byRoom[t.roomId] ??= []).add(t);
  }
  final results = <StayOption>[];
  for (final room in rooms) {
    if (room.archived || room.maintenance || room.unavailable) continue;
    final reservations = byRoom[room.id] ?? const <Tenancy>[];
    final dates = alternatives
        ? ({
            for (final t in reservations)
              if (t.rangeEnd != null && dayOnly(t.rangeEnd!).isAfter(start))
                dayOnly(t.rangeEnd!),
          }.toList()..sort())
        : [start];
    for (final from in dates) {
      final until = DateTime(from.year, from.month, from.day + nights);
      if (until.isAfter(DateTime(start.year + 5, 12, 31))) break;
      final beds = bedsForStay(room, reservations, from, until);
      if (beds.isEmpty) continue;
      for (final bed in beds) {
        results.add((room: room, bed: bed, start: from, end: until));
        if (alternatives) break;
      }
      break;
    }
  }
  results.sort((a, b) {
    final date = a.start.compareTo(b.start);
    if (date != 0) return date;
    final number = a.room.number.compareTo(b.room.number);
    return number != 0 ? number : a.bed.compareTo(b.bed);
  });
  return results;
}
