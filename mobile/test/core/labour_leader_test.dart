import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_model.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/agri/labour.dart';
import 'package:monova_app/core/agri/labour_entry.dart';

void main() {
  final today = DateTime(2026, 12, 1);
  final day = DateTime(2026, 11, 30);
  const key = '2026-11-30';

  setUp(() {
    AgriStore.testStorage = MemoryAgriStorage();
  });

  /// Team: w1 is the leader. w2 works a full day alone, w3 is a family of three on a half day.
  Job teamJob() {
    var job = const Job(id: 'j', title: 't', workerIds: ['w1', 'w2', 'w3']);
    job = recordAttendance(job, date: day, workerId: 'w1', today: today, wagePaise: 99999);
    job = recordAttendance(job, date: day, workerId: 'w2', today: today, wagePaise: 50000);
    job = recordAttendance(job, date: day, workerId: 'w3', today: today, wagePaise: 40000, people: 3, dayFraction: 0.5);
    return setJobLeader(job, leaderId: 'w1', percent: 10, perPersonPaise: 1000);
  }

  test('the commission for a day is a percent of the others wages plus an amount per person-day, and the leader is not paid on his own wage', () {
    final job = teamJob();
    // w2: 10% of 500 = 50 rupees, plus 10 rupees for one person-day.
    // w3: 10% of 400 x 1.5 days = 60 rupees, plus 10 x 1.5 = 15 rupees.
    expect(job.leaderCommissionForDay(key), 5000 + 1000 + 6000 + 1500);
    expect(job.teamSummary.commissionPaise, 13500);
  });

  test('the team summary counts the others days, person-days and wages, not the leader', () {
    final s = teamJob().teamSummary;
    expect(s.days, 1);
    expect(s.personDays, closeTo(2.5, 0.0001));
    expect(s.wagesPaise, 50000 + 60000);
  });

  test('a day with no leader has no commission', () {
    var job = const Job(id: 'j', title: 't', workerIds: ['w2']);
    job = recordAttendance(job, date: day, workerId: 'w2', today: today, wagePaise: 50000);
    expect(job.leaderCommissionForDay(key), 0);
  });

  test('a pending wage still earns the per-person amount, but not the percent', () {
    var job = setJobLeader(const Job(id: 'j', title: 't', workerIds: ['w1', 'w2']), leaderId: 'w1', percent: 10, perPersonPaise: 1000);
    job = recordAttendance(job, date: day, workerId: 'w2', today: today);
    expect(job.leaderCommissionForDay(key), 1000);
  });

  test('the leader must be on the team, and the percent must be between 0 and 100', () {
    const job = Job(id: 'j', title: 't', workerIds: ['w2']);
    expect(() => setJobLeader(job, leaderId: 'w9', percent: 5), throwsArgumentError);
    expect(() => setJobLeader(job, leaderId: 'w2', percent: 150), throwsArgumentError);
    expect(() => setJobLeader(job.copyClosed(), leaderId: 'w2', percent: 5), throwsStateError);
  });

  test('removing the leader clears the commission settings', () {
    final job = setJobLeader(teamJob(), leaderId: null);
    expect(job.leaderPercent, 0);
    expect(job.leaderPerPersonPaise, 0);
    expect(job.leaderCommissionTotal, 0);
  });

  test('saving a day with a leader keeps the leader and the commission on the field', () async {
    final store = FarmStore(MemoryAgriStorage());
    var n = 0;
    final problem = await saveLabourDay(
      store,
      customerName: 'Ramesh',
      fieldName: 'Main field',
      day: day,
      today: today,
      newId: () => 'L${n++}',
      people: const [
        LabourDayPerson(name: 'Ravi', present: true, wagePaise: 50000),
        LabourDayPerson(name: 'Lakshmi', present: true, wagePaise: 40000),
      ],
      leaderName: 'Ravi',
      leaderPercent: 10,
      leaderPerPersonPaise: 0,
    );
    expect(problem, isNull);
    final job = (await store.labourJobs()).single.job;
    expect(job.leaderId, isNotNull);
    expect(job.leaderCommissionTotal, 4000, reason: 'Ravi is the leader, so only Lakshmi\'s 400 rupees earns 10 percent');

    final team = await loadFieldTeam(store, customerName: 'Ramesh', fieldName: 'Main field');
    expect(team.leaderName, 'Ravi');
    expect(team.leaderPercent, 10);
  });

  test('a leader who is not one of the people listed is refused, and nothing is saved', () async {
    final store = FarmStore(MemoryAgriStorage());
    final problem = await saveLabourDay(
      store,
      customerName: 'Ramesh',
      fieldName: 'Main field',
      day: day,
      today: today,
      newId: () => 'L${DateTime.now().microsecondsSinceEpoch}',
      people: const [LabourDayPerson(name: 'Ravi', present: true, wagePaise: 50000)],
      leaderName: 'Nobody',
      leaderPercent: 10,
    );
    expect(problem, contains('leader'));
    expect(await store.labourJobs(), isEmpty);
  });
}

extension on Job {
  /// A closed copy of this job, for the closed-job test.
  Job copyClosed() => Job(id: id, title: title, workerIds: workerIds, closed: true);
}
