import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_model.dart';
import 'package:monova_app/core/agri/agri_store.dart';

void main() {
  test('a crop lot, a worker and a job come back exactly as they were saved', () async {
    final store = AgriStore(MemoryAgriStorage());
    final lot = editLot(
      const CropLot(id: 'L1', crop: 'Paddy', grossKg: 1000, deduction: DeductionSetting(method: DeductionMethod.per100Kg, kgPer100: 2), ratePerKgPaise: 2500),
      deduction: const DeductionSetting(method: DeductionMethod.perBag, bags: 20, bagWeightKg: 0.5),
      reason: 'Bag count was corrected',
      at: DateTime.utc(2026, 12, 1),
    );
    await store.saveLots([lot]);
    await store.saveWorkers([const Worker(id: 'w1', name: 'Ravi', defaultWagePaise: 50000)]);

    final back = (await store.loadLots()).single;
    expect(back.netKg, 990);
    expect(back.deduction.method, DeductionMethod.perBag);
    expect(back.edits.single.reason, 'Bag count was corrected');
    expect(back.valuePaise, 990 * 2500);

    final worker = (await store.loadWorkers()).single;
    expect(worker.name, 'Ravi');
    expect(worker.defaultWagePaise, 50000);
  });

  test('a job keeps attendance, pending wages, the edit history and the closed state', () async {
    final store = AgriStore(MemoryAgriStorage());
    final today = DateTime(2026, 12, 1);
    var job = addWorkerToJob(const Job(id: 'J1', title: 'Harvest', workerIds: []), 'w1');
    job = recordAttendance(job, date: DateTime(2026, 11, 30), workerId: 'w1', today: today, wagePaise: 50000);
    job = recordAttendance(job, date: DateTime(2026, 11, 29), workerId: 'w1', today: today);
    job = editAttendance(job, date: DateTime(2026, 11, 29), workerId: 'w1', today: today, reason: 'Wage agreed later', at: today, wagePaise: 45000);
    job = addPayout(job, workerId: 'w1', paise: 95000, date: today, today: today);
    job = closeJob(job, endDate: DateTime(2026, 11, 30), today: today);
    await store.saveJobs([job]);

    final back = (await store.loadJobs()).single;
    expect(back.closed, isTrue);
    expect(back.actualDays, 2);
    expect(back.confirmedPaise, 95000);
    expect(back.pendingWageCount, 0);
    expect(back.edits.single.reason, 'Wage agreed later');
  });
}
