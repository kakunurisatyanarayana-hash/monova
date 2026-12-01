import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_model.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_hierarchy.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/agri/labour.dart';

void main() {
  setUp(() {
    AgriStore.testStorage = MemoryAgriStorage();
  });

  test('the whole hierarchy comes back from the phone storage as it was saved', () async {
    final store = FarmStore(MemoryAgriStorage());
    final customer = const Customer(id: 'c1', name: 'Ramesh', mobile: '9848012345', village: 'Kothapalli');
    final field = const Field(id: 'f1', customerId: 'c1', name: 'Main Paddy Field', village: 'Kothapalli', areaAcres: 2.5);
    var lot = newLot(id: 'l1', lotNumber: '1', lotDate: DateTime(2026, 11, 20), bagCount: 3);
    lot = setBagWeight(setBagWeight(setBagWeight(lot, 1, 50), 2, 51), 3, 49.5);
    lot = setLotDeduction(lot, const DeductionSetting(method: DeductionMethod.perBag, bags: 3, bagWeightKg: 0.5), reason: 'Empty bags weighed', at: DateTime(2026, 11, 20));
    lot = setLotRate(lot, 2000);
    lot = addLotPayment(lot, LotAmount(paise: 50000, date: DateTime(2026, 11, 21), label: 'Advance'));
    final period = CropPeriod(id: 'p1', customerId: 'c1', fieldId: 'f1', crop: 'Paddy', variety: 'BPT', startDate: DateTime(2026, 10, 1), lots: [lot]);

    await store.saveCustomers([customer]);
    await store.saveFields([field]);
    await store.savePeriods([period]);

    final back = (await store.periods()).single;
    expect(back.crop, 'Paddy');
    expect(back.lots.single.grossKg, closeTo(150.5, 0.0001));
    expect(back.lots.single.netKg, closeTo(149, 0.0001));
    expect(back.lots.single.paidPaise, 50000);
    expect(back.lots.single.balancePaise, 149 * 2000 - 50000);
    expect((await store.customers()).single.mobile, '9848012345');
    expect((await store.fields()).single.areaAcres, 2.5);
  });

  test('a labour group adds its employees to a job, and days without wages stay pending', () async {
    final today = DateTime(2026, 12, 1);
    final group = const LabourGroup(id: 'g1', customerId: 'c1', name: 'Ravi team', employeeIds: ['e1', 'e2']);
    var job = addGroupToJob(const Job(id: 'j1', title: 'Paddy harvest', workerIds: []), group);
    expect(job.workerIds, ['e1', 'e2']);
    job = recordAttendance(job, date: DateTime(2026, 11, 30), workerId: 'e1', today: today, wagePaise: 50000);
    job = recordAttendance(job, date: DateTime(2026, 11, 30), workerId: 'e2', today: today);
    expect(job.actualDays, 1);
    expect(job.pendingWageCount, 1);
    expect(job.confirmedPaise, 50000);

    final store = FarmStore(MemoryAgriStorage());
    await store.saveLabourJobs([LabourJob(id: 'lj1', customerId: 'c1', fieldId: 'f1', groupId: 'g1', job: job)]);
    final back = (await store.labourJobs()).single;
    expect(back.job.pendingWageCount, 1);
    expect(back.groupId, 'g1');
  });

  test('a group missing an employee is reported, not silently dropped', () {
    const group = LabourGroup(id: 'g1', customerId: 'c1', name: 'Team', employeeIds: ['e1', 'gone']);
    expect(groupMissing(group, {'e1'}), ['gone']);
  });
}
