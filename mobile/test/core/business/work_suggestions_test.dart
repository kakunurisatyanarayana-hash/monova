import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/work_suggestions.dart';
import 'package:monova_app/core/property_store.dart';
import 'package:monova_app/core/fees/fee_plan.dart';

void main() {
  test('a party fits the smallest available configured table', () {
    final tables = {
      'larger': {'seats': 8},
      'small': {'seats': 2},
      'busy': {'seats': 3},
      'best': {'seats': 4},
      'unknown': <String, int>{},
    };
    expect(fittingTables(tables, {'busy'}, 3), ['best', 'larger']);
    expect(fittingTables(tables, {}, 0), isEmpty);
    expect(fittingTables(tables, {}, 9), isEmpty);
  });
  test(
    'next stay preserves nights and skips a one-night gap and blocked rooms',
    () {
      final rooms = [
        const Room(id: 'r', propertyId: 'p', number: '101'),
        const Room(id: 'm', propertyId: 'p', number: '102', maintenance: true),
      ];
      DateTime day(int n) => DateTime(2032, 1, n);
      final stays = [
        for (final n in [1, 4])
          Tenancy(
            id: '$n',
            propertyId: 'p',
            roomId: 'r',
            bed: 1,
            name: 'Guest',
            checkIn: day(n),
            expectedCheckout: day(n + 2),
          ),
      ];
      expect(stayOptions(rooms, stays, day(1), day(4)), isEmpty);
      final option = stayOptions(
        rooms,
        stays,
        day(1),
        day(4),
        alternatives: true,
      ).single;
      expect(option.start, day(6));
      expect(option.end, day(9));
      expect(option.bed, 1);
      expect(stayOptions(rooms, stays, day(3), day(4)).single.room.id, 'r');
    },
  );
  test('same class and roll in separate terms do not mix balances', () {
    final plans = [
      for (final n in [1, 2])
        FeePlan(
          id: '$n',
          name: 'Term $n',
          students: [
            const FeeStudent(id: 'a', name: 'Anu', group: '10', section: 'A'),
            const FeeStudent(id: 'b', name: 'Ravi', group: '10', section: 'B'),
          ],
          items: [
            FeeItem(
              id: 'f',
              studentId: 'a',
              title: 'Bus',
              amountPaise: n * 12000,
              dueDate: DateTime(2025),
            ),
          ],
        ),
    ];
    final groups = feeGroups(plans, {
      for (final p in plans) p.id: p.summariesFor(DateTime(2026)),
    });
    expect(groups, hasLength(4));
    expect(
      groups[cohortOf(plans.last, plans.last.students.first)]!.totals.overdue,
      24000,
    );
    expect(
      groups[cohortOf(plans.first, plans.first.students.last)]!
          .totals
          .remaining,
      0,
    );
  });
}
