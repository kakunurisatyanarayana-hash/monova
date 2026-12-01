import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_model.dart';

final today = DateTime(2026, 12, 1);
final yesterday = DateTime(2026, 11, 30);

CropLot lot({double gross = 1000, DeductionSetting deduction = const DeductionSetting(), int? rate}) =>
    CropLot(id: 'L1', crop: 'Paddy', grossKg: gross, deduction: deduction, ratePerKgPaise: rate);

Job job({List<String> workers = const ['w1', 'w2']}) {
  var j = Job(id: 'J1', title: 'Harvest', workerIds: const []);
  for (final w in workers) {
    j = addWorkerToJob(j, w);
  }
  return j;
}

void main() {
  group('crop weight and tare deduction', () {
    test('1. no deduction: net equals gross', () {
      final l = lot();
      expect(l.deductionTotalKg, 0);
      expect(l.netKg, 1000);
    });

    test('2. per-bag tare: 20 bags of 0.5 kg empty weight remove 10 kg', () {
      final l = lot(deduction: const DeductionSetting(method: DeductionMethod.perBag, bags: 20, bagWeightKg: 0.5));
      expect(l.deductionTotalKg, 10);
      expect(l.netKg, 990);
    });

    test('2b. per-bag tare with different bag weights counts each bag on its own', () {
      final l = lot(deduction: const DeductionSetting(method: DeductionMethod.perBag, bagWeights: [0.5, 0.6, 0.4]));
      expect(l.deductionTotalKg, closeTo(1.5, 0.0001));
    });

    test('3. per-100-kg: 2 kg per 100 kg of 1000 kg gross removes 20 kg, net 980 kg', () {
      final l = lot(deduction: const DeductionSetting(method: DeductionMethod.per100Kg, kgPer100: 2));
      expect(l.deductionTotalKg, 20);
      expect(l.netKg, 980);
    });

    test('4. manual deduction is used exactly as typed', () {
      final l = lot(deduction: const DeductionSetting(method: DeductionMethod.manual, manualKg: 37.5));
      expect(l.deductionTotalKg, 37.5);
      expect(l.netKg, 962.5);
    });

    test('5. switching the method recalculates the net weight; only the chosen method counts', () {
      var d = const DeductionSetting(method: DeductionMethod.per100Kg, kgPer100: 2, manualKg: 99, bags: 50, bagWeightKg: 1);
      expect(lot(deduction: d).netKg, 980);
      d = DeductionSetting(method: DeductionMethod.manual, kgPer100: 2, manualKg: 99, bags: 50, bagWeightKg: 1);
      expect(lot(deduction: d).netKg, 901);
      d = DeductionSetting(method: DeductionMethod.perBag, kgPer100: 2, manualKg: 99, bags: 50, bagWeightKg: 1);
      expect(lot(deduction: d).netKg, 950);
    });

    test('6. a deduction larger than the gross weight is refused', () {
      expect(checkDeduction(const DeductionSetting(method: DeductionMethod.manual, manualKg: 1200), 1000), isNotNull);
      expect(checkDeduction(const DeductionSetting(method: DeductionMethod.perBag, bags: 3000, bagWeightKg: 1), 1000), isNotNull);
      expect(() => editLot(lot(), deduction: const DeductionSetting(method: DeductionMethod.manual, manualKg: 1200), reason: 'Bag count was wrong', at: today), throwsArgumentError);
    });

    test('a deduction equal to the gross is allowed (net zero), and negative values are refused', () {
      expect(checkDeduction(const DeductionSetting(method: DeductionMethod.manual, manualKg: 1000), 1000), isNull);
      expect(checkDeduction(const DeductionSetting(method: DeductionMethod.manual, manualKg: -5), 1000), isNotNull);
    });

    test('a change to a lot keeps the old values in the edit history', () {
      final l = lot(deduction: const DeductionSetting(method: DeductionMethod.per100Kg, kgPer100: 2), rate: 3000);
      final edited = editLot(l, deduction: const DeductionSetting(method: DeductionMethod.manual, manualKg: 15), reason: 'Weighbridge slip corrected', at: today);
      expect(edited.netKg, 985);
      expect(edited.edits.single.before, contains('20.0 kg'));
      expect(edited.edits.single.after, contains('15.0 kg'));
    });

    test('an edit without a real reason is refused', () {
      expect(() => editLot(lot(), deduction: const DeductionSetting(), reason: 'fix', at: today), throwsArgumentError);
    });

    test('value is pending until a rate is entered, then net times rate', () {
      expect(lot(deduction: const DeductionSetting(method: DeductionMethod.per100Kg, kgPer100: 2)).valuePaise, isNull);
      expect(lot(deduction: const DeductionSetting(method: DeductionMethod.per100Kg, kgPer100: 2), rate: 2500).valuePaise, 980 * 2500);
    });
  });

  group('wages are optional', () {
    test('7. a worker can exist without a wage', () {
      const w = Worker(id: 'w1', name: 'Ravi');
      expect(w.defaultWagePaise, isNull);
    });

    test('8. attendance saves without a wage and is marked Pending, not zero', () {
      final j = recordAttendance(job(), date: yesterday, workerId: 'w1', today: today);
      expect(j.daysFor('w1'), 1);
      expect(j.pendingWageCount, 1);
      expect(j.confirmedPaise, 0);
    });

    test('9. a wage entered after attendance is added and moves from pending to confirmed', () {
      var j = recordAttendance(job(), date: yesterday, workerId: 'w1', today: today);
      j = editAttendance(j, date: yesterday, workerId: 'w1', today: today, reason: 'Wage agreed after the day', at: today, wagePaise: 60000);
      expect(j.pendingWageCount, 0);
      expect(j.confirmedPaise, 60000);
    });

    test('10. changing one worker’s wage does not change another worker', () {
      var j = recordAttendance(job(), date: yesterday, workerId: 'w1', today: today, wagePaise: 50000);
      j = recordAttendance(j, date: yesterday, workerId: 'w2', today: today, wagePaise: 50000);
      j = editAttendance(j, date: yesterday, workerId: 'w1', today: today, reason: 'Higher rate for this worker', at: today, wagePaise: 65000);
      expect(j.confirmedFor('w1'), 65000);
      expect(j.confirmedFor('w2'), 50000);
    });

    test('different wages on different days and additional payments are counted', () {
      var j = recordAttendance(job(), date: yesterday, workerId: 'w1', today: today, wagePaise: 50000, additionsPaise: 5000);
      j = recordAttendance(j, date: today, workerId: 'w1', today: today, wagePaise: 55000);
      expect(j.confirmedFor('w1'), 110000);
    });

    test('a pending wage is never counted in the confirmed total, and is shown as a count', () {
      var j = recordAttendance(job(), date: yesterday, workerId: 'w1', today: today, wagePaise: 50000);
      j = recordAttendance(j, date: yesterday, workerId: 'w2', today: today);
      final s = jobSettlement(j);
      expect(s.confirmedPaise, 50000);
      expect(s.pendingWages, 1);
    });
  });

  group('expected days and actual days', () {
    test('11. a job can be created with no expected days and no planned start', () {
      final j = job();
      expect(j.expectedDays, isNull);
      expect(j.plannedStart, isNull);
      expect(j.actualStart, isNull);
    });

    test('12. more actual days than expected are recorded, and wages follow the attendance', () {
      final planned = Job(id: 'J2', title: 'Weeding', expectedDays: 5, workerIds: const ['w1']);
      var j = planned;
      for (var i = 7; i >= 1; i--) {
        j = recordAttendance(j, date: today.subtract(Duration(days: i)), workerId: 'w1', today: today, wagePaise: 40000);
      }
      expect(j.actualDays, 7);
      expect(j.expectedDays, 5);
      expect(j.confirmedFor('w1'), 280000);
    });

    test('13. an extra working day can be added after the job was created', () {
      var j = recordAttendance(job(), date: yesterday, workerId: 'w1', today: today);
      j = recordAttendance(j, date: today, workerId: 'w1', today: today);
      expect(j.actualDays, 2);
    });

    test('14. historical attendance can be added and edited with the right date and history', () {
      var j = recordAttendance(job(), date: DateTime(2026, 11, 20), workerId: 'w1', today: today, wagePaise: 40000);
      expect(j.actualStart, DateTime(2026, 11, 20));
      j = editAttendance(j, date: DateTime(2026, 11, 20), workerId: 'w1', today: today, reason: 'Worker was absent that day', at: today, present: false);
      expect(j.actualDays, 0);
      expect(j.edits, hasLength(1));
    });

    test('future dates are never recorded', () {
      expect(() => recordAttendance(job(), date: today.add(const Duration(days: 1)), workerId: 'w1', today: today), throwsArgumentError);
    });

    test('attendance needs a worker who is part of the job', () {
      expect(() => recordAttendance(job(workers: ['w1']), date: yesterday, workerId: 'w9', today: today), throwsArgumentError);
    });
  });

  group('closing and reopening', () {
    test('15. a job closes on the actual end date and refuses further attendance', () {
      var j = recordAttendance(job(), date: yesterday, workerId: 'w1', today: today, wagePaise: 50000);
      j = addPayout(j, workerId: 'w1', paise: 50000, date: yesterday, today: today);
      j = closeJob(j, endDate: yesterday, today: today);
      expect(j.closed, isTrue);
      expect(() => recordAttendance(j, date: today, workerId: 'w1', today: today), throwsStateError);
    });

    test('15b. a job cannot close before it started or in the future', () {
      final j = recordAttendance(job(), date: yesterday, workerId: 'w1', today: today);
      expect(() => closeJob(j, endDate: DateTime(2026, 11, 1), today: today), throwsArgumentError);
      expect(() => closeJob(j, endDate: today.add(const Duration(days: 2)), today: today), throwsArgumentError);
    });

    test('15c. a closed job reopens with a reason, and the reopen is in the history', () {
      var j = recordAttendance(job(), date: yesterday, workerId: 'w1', today: today, wagePaise: 50000);
      j = addPayout(j, workerId: 'w1', paise: 50000, date: yesterday, today: today);
      j = closeJob(j, endDate: yesterday, today: today);
      j = reopenJob(j, reason: 'A wage was entered wrongly', at: today);
      expect(j.closed, isFalse);
      expect(j.edits.single.after, 'reopened');
      expect(() => reopenJob(j, reason: 'again', at: today), throwsStateError);
    });

    test('16. settlement totals match the attendance and the commission', () {
      var j = Job(id: 'J3', title: 'Harvest', commissionPaise: 20000, workerIds: const []);
      j = addWorkerToJob(j, 'w1');
      j = recordAttendance(j, date: yesterday, workerId: 'w1', today: today, wagePaise: 50000, additionsPaise: 2000);
      j = recordAttendance(j, date: today, workerId: 'w1', today: today, wagePaise: 50000);
      final s = jobSettlement(j);
      expect(s.confirmedPaise, 102000);
      expect(s.commissionPaise, 20000);
      expect(s.totalPaise, 122000);
    });
  });
}
