import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/fees/fee_plan.dart';
import 'package:monova_app/core/fees/fee_structure.dart';

void main() {
  test('academic year start month can be changed and is kept on reload', () {
    final plan = FeePlan(id: 'p', name: 'Class 5').setAcademicYearStartMonth(7);
    expect(plan.academicYearStartMonth, 7);
    final reloaded = FeePlan.fromJson(plan.toJson());
    expect(reloaded.academicYearStartMonth, 7);
  });

  test('start month outside January to December is refused', () {
    final plan = FeePlan(id: 'p', name: 'Class 5');
    expect(() => plan.setAcademicYearStartMonth(0), throwsArgumentError);
    expect(() => plan.setAcademicYearStartMonth(13), throwsArgumentError);
  });

  test(
    'changing the start month does not move instalments already created',
    () {
      final at = DateTime(2027, 3, 1);
      var plan = FeePlan(id: 'p', name: 'Class 5')
          .addStudent(const FeeStudent(id: 's1', name: 'Asha'))
          .addFeeType(
            const FeeType(
              id: 't1',
              name: 'Tuition',
              defaultPaise: 0,
              frequency: FeeFrequency.perTerm,
            ),
          )
          .addSchedule(
            const FeeSchedule(
              id: 'sc1',
              name: 'Class 5',
              groupKind: FeeGroupKind.classGroup,
              lines: [ScheduleLine(feeTypeId: 't1', paise: 100000)],
            ),
          )
          .assignSchedule(
            studentIds: const ['s1'],
            scheduleId: 'sc1',
            from: DateTime(2027, 4, 1),
            months: 12,
            at: at,
          );
      final before = plan.items.map((i) => (i.id, i.dueDate)).toList();

      plan = plan.setAcademicYearStartMonth(7);
      expect(plan.items.map((i) => (i.id, i.dueDate)).toList(), before);
    },
  );
}
