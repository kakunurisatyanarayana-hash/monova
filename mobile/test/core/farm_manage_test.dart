import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_model.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_hierarchy.dart';
import 'package:monova_app/core/agri/farm_manage.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/agri/labour.dart';

void main() {
  final today = DateTime(2026, 12, 1);
  final harvest = DateTime(2026, 11, 20);

  setUp(() {
    AgriStore.testStorage = MemoryAgriStorage();
  });

  Future<FarmStore> seeded() async {
    final s = FarmStore(MemoryAgriStorage());
    await s.saveCustomers(const [Customer(id: 'c1', name: 'Ramesh', mobile: '9848012345'), Customer(id: 'c2', name: 'Suresh')]);
    await s.saveFields(const [Field(id: 'f1', customerId: 'c1', name: 'Main field'), Field(id: 'f2', customerId: 'c2', name: 'Back field')]);
    return s;
  }

  test('a customer with fields cannot be deleted until the fields are gone', () async {
    final s = await seeded();
    expect(await deleteCustomer(s, 'c1'), contains('has 1 field'));
    expect((await s.customers()).map((c) => c.id), containsAll(['c1', 'c2']));

    expect(await deleteField(s, 'f1'), isNull);
    expect(await deleteCustomer(s, 'c1'), isNull);
    expect((await s.customers()).map((c) => c.id), ['c2']);
    expect((await s.trashItems()).map((i) => i['kind']), ['field', 'customer']);
  });

  test('a restored field needs its customer, and a restored customer comes back whole', () async {
    final s = await seeded();
    await deleteField(s, 'f1');
    await deleteCustomer(s, 'c1');
    final fieldItem = (await s.trashItems()).firstWhere((i) => i['kind'] == 'field');
    final customerItem = (await s.trashItems()).firstWhere((i) => i['kind'] == 'customer');

    expect(await restoreFromBin(s, '${fieldItem['id']}'), contains('customer of this field'));
    expect(await restoreFromBin(s, '${customerItem['id']}'), isNull);
    expect(await restoreFromBin(s, '${fieldItem['id']}'), isNull);
    final back = (await s.customers()).firstWhere((c) => c.id == 'c1');
    expect(back.mobile, '9848012345');
    expect((await s.fields()).map((f) => f.id), containsAll(['f1', 'f2']));
    expect(await s.trashItems(), isEmpty);
  });

  test('a deleted lot keeps its bags and payments in the bin, and restores into the same crop period', () async {
    final s = await seeded();
    var lot = newLot(id: 'l1', lotNumber: '1', lotDate: harvest, bagCount: 2);
    lot = setBagWeight(setBagWeight(lot, 1, 50), 2, 40);
    lot = setLotRate(lot, 2000);
    lot = addLotPayment(lot, LotAmount(paise: 10000, date: harvest));
    await s.savePeriods([CropPeriod(id: 'p1', customerId: 'c1', fieldId: 'f1', crop: 'Paddy', startDate: harvest, lots: [lot])]);

    expect(await deleteLot(s, periodId: 'p1', lotId: 'l1', reason: 'short', at: today), isNotNull);
    expect(await deleteLot(s, periodId: 'p1', lotId: 'l1', reason: 'Entered twice by mistake', at: today), isNull);
    expect((await s.periods()).single.lots, isEmpty);
    final item = (await s.trashItems()).single;
    expect(item['reason'], 'Entered twice by mistake');

    expect(await restoreFromBin(s, '${item['id']}'), isNull);
    final back = (await s.periods()).single.lots.single;
    expect(back.bagCount, 2);
    expect(back.paidPaise, 10000);
    expect(back.netKg, closeTo(90, 0.0001));
  });

  test('a person with recorded labour cannot be deleted, and one without can be', () async {
    final s = await seeded();
    await s.saveEmployees(const [Worker(id: 'e1', name: 'Ravi'), Worker(id: 'e2', name: 'Lakshmi')]);
    await s.saveLabourJobs([
      LabourJob(
        id: 'lj',
        customerId: 'c1',
        fieldId: 'f1',
        groupId: '',
        job: recordAttendance(addWorkerToJob(const Job(id: 'j', title: 't'), 'e1'), date: harvest, workerId: 'e1', today: today, wagePaise: 50000),
      ),
    ]);
    expect(await deleteEmployee(s, 'e1'), contains('labour recorded'));
    expect(await deleteEmployee(s, 'e2'), isNull);
    expect((await s.employees()).map((e) => e.name), ['Ravi']);
  });

  test('a person in a group cannot be deleted until they leave the group', () async {
    final s = await seeded();
    await s.saveEmployees(const [Worker(id: 'e1', name: 'Ravi')]);
    await s.saveGroups(const [LabourGroup(id: 'g1', customerId: 'c1', name: 'Ravi team', employeeIds: ['e1'])]);
    expect(await deleteEmployee(s, 'e1'), contains('in the group'));
  });

  test('edits are checked: a blank name, a duplicate name, and a field name already used by that customer are refused', () async {
    final s = await seeded();
    expect(await updateCustomer(s, const Customer(id: 'c1', name: '  ')), isNotNull);
    expect(await updateCustomer(s, const Customer(id: 'c1', name: 'suresh')), contains('already has this name'));
    expect(await updateField(s, const Field(id: 'f1', customerId: 'c1', name: 'Main field', areaAcres: -1)), isNotNull);
    expect(await updateEmployee(s, const Worker(id: 'x', name: 'Nobody')), contains('no longer saved'));
    expect(await updateCustomer(s, const Customer(id: 'c1', name: 'Ramesh Kumar', mobile: '9848012345')), isNull);
    expect((await s.customers()).firstWhere((c) => c.id == 'c1').name, 'Ramesh Kumar');
  });

  test('the team on a field can be changed, and a closed job refuses it', () async {
    final s = await seeded();
    await s.saveEmployees(const [Worker(id: 'e1', name: 'Ravi'), Worker(id: 'e2', name: 'Lakshmi')]);
    await s.saveLabourJobs([LabourJob(id: 'lj', customerId: 'c1', fieldId: 'f1', groupId: '', job: const Job(id: 'j', title: 't', workerIds: ['e1']))]);
    expect(await setTeam(s, labourJobId: 'lj', workerIds: ['e1', 'e2']), isNull);
    expect((await s.labourJobs()).single.job.workerIds, ['e1', 'e2']);

    await s.saveLabourJobs([LabourJob(id: 'lj', customerId: 'c1', fieldId: 'f1', groupId: '', job: const Job(id: 'j', title: 't', closed: true))]);
    expect(await setTeam(s, labourJobId: 'lj', workerIds: ['e1']), contains('closed'));
  });

  test('deleting for good removes the item and nothing else', () async {
    final s = await seeded();
    await deleteField(s, 'f1');
    await deleteForever(s, '${(await s.trashItems()).single['id']}');
    expect(await s.trashItems(), isEmpty);
    expect((await s.fields()).map((f) => f.id), ['f2']);
  });
}
