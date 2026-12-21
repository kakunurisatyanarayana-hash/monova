import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/fees/fee_plan.dart';
import 'package:monova_app/core/fees/fee_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('update applies a change and saves it', () async {
    SharedPreferences.setMockInitialValues({});
    await FeeStore.savePlans([const FeePlan(id: 'plan-1', name: 'Class 5')]);
    final updated = await FeeStore.update('plan-1', (p) => p.addStudent(const FeeStudent(id: 's1', name: 'Asha')));
    expect(updated.students.single.name, 'Asha');
    final reloaded = await FeeStore.loadPlans();
    expect(reloaded.single.students, hasLength(1));
  });

  test('a refused change is not saved', () async {
    SharedPreferences.setMockInitialValues({});
    await FeeStore.savePlans([const FeePlan(id: 'plan-1', name: 'Class 5')]);
    await expectLater(
      FeeStore.update('plan-1', (p) => p.recordPayment(
        id: 'pay-1',
        studentId: 'nobody',
        payerName: 'Parent',
        paise: 100,
        date: DateTime(2026, 12, 1),
        at: DateTime(2026, 12, 1),
      )),
      throwsArgumentError,
    );
    final reloaded = await FeeStore.loadPlans();
    expect(reloaded.single.payments, isEmpty);
  });

  test('an unknown plan is reported', () async {
    SharedPreferences.setMockInitialValues({});
    await expectLater(FeeStore.update('missing', (p) => p), throwsStateError);
  });
}
