import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_model.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/agri/labour.dart';

void main() {
  final today = DateTime(2026, 12, 1);
  final day = DateTime(2026, 11, 30);

  setUp(() {
    AgriStore.testStorage = MemoryAgriStorage();
  });

  /// Ravi (leader, 10% commission) and Lakshmi work one full day at Rs. 500 and Rs. 400.
  Job bill({bool pending = false}) {
    var job = setJobLeader(const Job(id: 'j', title: 't', workerIds: ['w1', 'w2']), leaderId: 'w1', percent: 10);
    job = recordAttendance(job, date: day, workerId: 'w1', today: today, wagePaise: 50000);
    job = recordAttendance(job, date: day, workerId: 'w2', today: today, wagePaise: pending ? null : 40000);
    return job;
  }

  test('each person owes what they earned, the leader includes commission, and payments reduce it', () {
    final job = bill();
    expect(earnedByWorker(job, 'w2'), 40000);
    // Leader: 10% of Lakshmi's 400 rupees is 40 rupees; his own wage is 500 rupees.
    expect(earnedByWorker(job, 'w1'), 50000 + 4000);
    expect(amountStillOwed(job), 54000 + 40000);

    final paid = addPayout(job, workerId: 'w2', paise: 15000, date: today, today: today);
    expect(balanceForWorker(paid, 'w2'), 25000);
    expect(paidToWorker(paid, 'w2'), 15000);
  });

  test('paying more than is owed to a person is refused', () {
    expect(() => addPayout(bill(), workerId: 'w2', paise: 40001, date: today, today: today), throwsArgumentError);
    expect(() => addPayout(bill(), workerId: 'w2', paise: 0, date: today, today: today), throwsArgumentError);
  });

  test('someone with no work on this bill cannot be paid', () {
    expect(() => addPayout(bill(), workerId: 'nobody', paise: 100, date: today, today: today), throwsArgumentError);
  });

  test('a bill cannot be closed while a wage is pending, or while anything is owed', () {
    final pendingJob = bill(pending: true);
    expect(() => closeJob(pendingJob, endDate: today, today: today), throwsArgumentError);

    final owing = bill();
    expect(() => closeJob(owing, endDate: today, today: today), throwsArgumentError);
  });

  test('once everyone is paid in full, the bill closes', () {
    var job = bill();
    job = addPayout(job, workerId: 'w1', paise: 54000, date: today, today: today);
    job = addPayout(job, workerId: 'w2', paise: 40000, date: today, today: today);
    expect(amountStillOwed(job), 0);
    final closed = closeJob(job, endDate: today, today: today);
    expect(closed.closed, isTrue);
    expect(() => addPayout(closed, workerId: 'w2', paise: 100, date: today, today: today), throwsStateError);
  });

  test('payments are kept when the labour job is saved and read back', () async {
    final store = FarmStore(MemoryAgriStorage());
    var job = bill();
    job = addPayout(job, workerId: 'w2', paise: 15000, date: today, today: today, note: 'advance');
    await store.saveLabourJobs([LabourJob(id: 'lj', customerId: 'c', fieldId: 'f', groupId: '', job: job)]);
    final back = (await store.labourJobs()).single.job;
    expect(back.payouts.single.paise, 15000);
    expect(back.payouts.single.note, 'advance');
    expect(balanceForWorker(back, 'w2'), 25000);
    expect(back.leaderId, 'w1');
  });
}
