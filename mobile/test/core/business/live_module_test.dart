import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/live_module.dart';
import 'package:monova_app/core/business/operations.dart';
import 'package:monova_app/core/business/staff.dart';
import 'package:monova_app/core/entry_store.dart';
import 'package:monova_app/core/fees/fee_plan.dart';
import 'package:monova_app/core/fees/fee_structure.dart';
import 'package:monova_app/core/fees/fee_store.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/i18n_business.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Live permissions fail closed when access is revoked, scoped elsewhere or summary only', () {
    const grant = {'section': 'fees', 'live': true, 'role': 'operator'};
    expect(LiveModule.memberRole(grant, Desk.fees), 'operator');
    expect(
      LiveModule.memberRole({...grant, 'role': 'viewer'}, Desk.fees),
      'viewer',
    );
    expect(
      LiveModule.memberRole({...grant, 'role': 'revoked'}, Desk.fees),
      isNull,
    );
    expect(LiveModule.memberRole({...grant, 'live': false}, Desk.fees), isNull);
    expect(LiveModule.memberRole(grant, Desk.rooms), isNull);
    expect(LiveModule.memberRole(null, Desk.fees), isNull);
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'same ID restored twice appears once and conflicts are rejected',
    () async {
      final p = Purchase(
        id: 'p',
        name: 'Rice',
        retailer: 'Vendor',
        cents: 500,
        date: DateTime(2026),
      );
      await EntryStore.savePurchases([p, p]);
      final initial = await ModuleVersion.seed(Desk.stock, includeDevice: true);
      expect((await initial.preview()).length, 1);
      expect((await EntryStore.loadPurchases()).length, 2);
      final rows = initial.unpack();
      rows[purchasesKey]!.add({...p.toJson(), 'cents': 300});
      await expectLater(
        ModuleVersion.prepare(Desk.stock, 1, rows),
        throwsStateError,
      );
      await expectLater(initial.read(FeeStore.loadPlans), throwsStateError);
    },
  );
  test(
    'program plus tuition, group and section, overlapping schedule replay',
    () async {
      final start = DateTime(2026, 6);
      var plan = FeePlan(
        id: 'college',
        name: 'Diploma',
        students: const [
          FeeStudent(id: 'a', name: 'A', group: 'Year 1', section: 'B'),
        ],
      );
      for (final key in ['program', 'tuition']) {
        plan = plan.addFeeType(
          FeeType(
            id: key,
            name: key,
            frequency: key == 'program'
                ? FeeFrequency.once
                : FeeFrequency.monthly,
            defaultPaise: 1000,
          ),
        );
      }
      plan = plan.addSchedule(
        const FeeSchedule(
          id: 'term',
          name: 'Summer',
          groupKind: FeeGroupKind.classGroup,
          lines: [
            ScheduleLine(feeTypeId: 'program', paise: 20000),
            ScheduleLine(feeTypeId: 'tuition', paise: 5000),
          ],
        ),
      );
      for (var i = 0; i < 2; i++) {
        plan = plan.assignSchedule(
          studentIds: ['a'],
          scheduleId: 'term',
          from: start,
          months: 3,
          at: start,
        );
      }
      expect(plan.items.length, 4);
      expect(plan.summaryFor('a', start).outstandingPaise, 35000);
      await FeeStore.savePlans([plan]);
      final v = await ModuleVersion.seed(Desk.fees, includeDevice: true);
      expect((await v.preview()).single.value, 35000);
    },
  );
  test('employee code, leave replacement, payroll freeze and edits', () async {
    final date = DateTime(2026, 8, 10);
    final employee = {
      'code': 'E1',
      'name': 'Anu',
      'job': 'Tutor',
      'base': 200000,
      'rate': 10000,
    };
    await StaffStore.save(employee);
    await expectLater(
      StaffStore.save({...employee, 'code': ' e1 '}),
      throwsStateError,
    );
    final row = (await StaffStore.load()).single;
    var p = PayMonth(row, date);
    p = PayMonth(p.setLeave(date, paid: true), date);
    p = PayMonth(p.setLeave(date, paid: false), date);
    p = PayMonth(p.change({'bonus': 4000, 'cut': 2000}), date);
    expect(p.leave.length, 1);
    expect(p.net, 192000);
    final paid = p.change({}, settle: true);
    await StaffStore.save(paid);
    await expectLater(StaffStore.save(row), throwsStateError);
    final locked = PayMonth({...paid, 'base': 9999}, date);
    expect(locked.net, 192000);
    expect(() => locked.change({}), throwsStateError);
  });
  test('new labels in all languages', () {
    for (final entry in businessStrings.entries.where(
      (e) => e.key.startsWith('staff_') || e.key.startsWith('live_'),
    )) {
      for (final lang in AppLang.values) {
        expect(entry.value[lang], isNotEmpty, reason: '${entry.key} $lang');
      }
    }
  });
}
