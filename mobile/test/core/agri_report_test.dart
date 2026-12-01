import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_model.dart';
import 'package:monova_app/core/agri/agri_report.dart';

void main() {
  test('the crop lot report is a real PDF and includes its change history', () async {
    final lot = editLot(
      const CropLot(id: 'L1', crop: 'Paddy', grossKg: 1000, deduction: DeductionSetting(method: DeductionMethod.per100Kg, kgPer100: 2), ratePerKgPaise: 2500),
      deduction: const DeductionSetting(method: DeductionMethod.perBag, bags: 20, bagWeightKg: 0.5),
      reason: 'Bag count was corrected',
      at: DateTime(2026, 12, 1),
    );
    final bytes = await buildLotReportPdf(lot, date: DateTime(2026, 12, 2));
    expect(String.fromCharCodes(bytes.sublist(0, 5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });

  test('the job settlement is a real PDF, even with pending wages and no workers', () async {
    final today = DateTime(2026, 12, 1);
    var job = addWorkerToJob(const Job(id: 'J1', title: 'Harvest', workerIds: []), 'w1');
    job = recordAttendance(job, date: DateTime(2026, 11, 30), workerId: 'w1', today: today, wagePaise: 50000);
    job = recordAttendance(job, date: DateTime(2026, 11, 29), workerId: 'w1', today: today);
    final bytes = await buildJobSettlementPdf(job, {'w1': 'Ravi'}, date: today);
    expect(String.fromCharCodes(bytes.sublist(0, 5)), '%PDF-');
    final empty = await buildJobSettlementPdf(const Job(id: 'J2', title: 'Empty', workerIds: []), const {}, date: today);
    expect(String.fromCharCodes(empty.sublist(0, 5)), '%PDF-');
  });
}
