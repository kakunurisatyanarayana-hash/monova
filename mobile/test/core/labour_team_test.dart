import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_model.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_hierarchy.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/agri/labour_entry.dart';

void main() {
  var n = 0;
  String newId() => 'T${n++}';
  final today = DateTime(2026, 12, 1);
  final monday = DateTime(2026, 11, 30);
  final tuesday = DateTime(2026, 11, 29);

  setUp(() {
    n = 0;
    AgriStore.testStorage = MemoryAgriStorage();
  });

  test('a family of three paid for a full day gets three wages', () {
    const a = Attendance(wagePaise: 50000, people: 3);
    expect(a.payablePaise, 150000);
  });

  test('a half day for one person pays half the wage', () {
    const a = Attendance(wagePaise: 50000, dayFraction: 0.5);
    expect(a.payablePaise, 25000);
  });

  test('a family on a half day, with an allowance, pays the part for each person and then the allowance', () {
    const a = Attendance(wagePaise: 50000, people: 2, dayFraction: 0.5, additionsPaise: 2000);
    expect(a.payablePaise, 52000);
  });

  test('a day fraction above a full day is refused', () {
    final job = const Job(id: 'j', title: 't', workerIds: ['w1']);
    expect(() => recordAttendance(job, date: monday, workerId: 'w1', today: today, dayFraction: 1.5), throwsArgumentError);
    expect(() => recordAttendance(job, date: monday, workerId: 'w1', today: today, people: 0), throwsArgumentError);
  });

  test('editing a day keeps its head count and part of the day', () {
    var job = const Job(id: 'j', title: 't', workerIds: ['w1']);
    job = recordAttendance(job, date: monday, workerId: 'w1', today: today, wagePaise: 50000, people: 3, dayFraction: 0.5);
    job = editAttendance(job, date: monday, workerId: 'w1', today: today, reason: 'Wage was typed wrong', at: today, wagePaise: 60000);
    final a = job.days['2026-11-30']!['w1']!;
    expect(a.people, 3);
    expect(a.dayFraction, 0.5);
    expect(a.payablePaise, 90000);
  });

  test('setting the team replaces it, and past attendance is kept for anyone removed', () {
    var job = const Job(id: 'j', title: 't', workerIds: ['w1', 'w2']);
    job = recordAttendance(job, date: monday, workerId: 'w2', today: today, wagePaise: 50000);
    job = setJobTeam(job, ['w1']);
    expect(job.workerIds, ['w1']);
    expect(job.days['2026-11-30']!['w2']!.payablePaise, 50000);
  });

  test('a closed job cannot change its team', () {
    final job = const Job(id: 'j', title: 't', workerIds: ['w1'], closed: true);
    expect(() => setJobTeam(job, const []), throwsStateError);
  });

  test('a saved team comes back for the same field, with last day head counts and wages', () async {
    final store = FarmStore(MemoryAgriStorage());
    await saveLabourDay(store,
        customerName: 'Ramesh',
        fieldName: 'Main field',
        day: tuesday,
        today: today,
        newId: newId,
        people: const [
          LabourDayPerson(name: 'Ravi', present: true, wagePaise: 50000, people: 3),
          LabourDayPerson(name: 'Lakshmi', present: true, wagePaise: 40000),
        ]);

    final team = await loadFieldTeam(store, customerName: 'Ramesh', fieldName: 'Main field');
    expect(team.workers.map((w) => w.name), ['Ravi', 'Lakshmi']);
    expect(team.lastDay, tuesday);
    final ravi = team.workers.firstWhere((w) => w.name == 'Ravi');
    expect(team.lastDayEntries[ravi.id]!.people, 3);
    expect(team.lastDayEntries[ravi.id]!.wagePaise, 50000);
  });

  test('the next day starts from the saved team, with one person removed and a half day for another', () async {
    final store = FarmStore(MemoryAgriStorage());
    await saveLabourDay(store,
        customerName: 'Ramesh',
        fieldName: 'Main field',
        day: tuesday,
        today: today,
        newId: newId,
        people: const [
          LabourDayPerson(name: 'Ravi', present: true, wagePaise: 50000),
          LabourDayPerson(name: 'Lakshmi', present: true, wagePaise: 40000),
        ]);

    // Monday: only Ravi is on the list (Lakshmi was removed from the team) and Ravi works half a day.
    final problem = await saveLabourDay(store,
        customerName: 'Ramesh',
        fieldName: 'Main field',
        day: monday,
        today: today,
        newId: newId,
        people: const [LabourDayPerson(name: 'Ravi', present: true, wagePaise: 50000, dayFraction: 0.5)]);
    expect(problem, isNull);

    final jobs = await store.labourJobs();
    final job = jobs.single.job;
    expect(job.workerIds, hasLength(1), reason: 'Lakshmi is no longer on the team');
    expect(job.days['2026-11-30']!.values.single.payablePaise, 25000);
    expect(job.days['2026-11-29']!, hasLength(2), reason: 'the earlier day is kept as it was');
  });

  test('a correction can change a wage, and can clear it back to pending, and needs a reason', () {
    var job = const Job(id: 'j', title: 't', workerIds: ['w1']);
    job = recordAttendance(job, date: monday, workerId: 'w1', today: today, wagePaise: 50000);
    expect(() => correctAttendance(job, date: monday, workerId: 'w1', today: today, reason: 'short', at: today, next: const Attendance(wagePaise: 60000)), throwsArgumentError);
    job = correctAttendance(job, date: monday, workerId: 'w1', today: today, reason: 'Wage was typed wrong', at: today, next: const Attendance(wagePaise: null));
    expect(job.days['2026-11-30']!['w1']!.wagePending, isTrue);
    expect(job.edits.single.before, contains('wage 50000'));
    expect(job.edits.single.after, contains('wage pending'));
  });

  test('deleting one person keeps the rest of the day, and deleting the last one removes the day', () {
    var job = const Job(id: 'j', title: 't', workerIds: ['w1', 'w2']);
    job = recordAttendance(job, date: monday, workerId: 'w1', today: today, wagePaise: 50000);
    job = recordAttendance(job, date: monday, workerId: 'w2', today: today, wagePaise: 40000);
    job = removeAttendance(job, date: monday, workerId: 'w1', reason: 'Entered by mistake', at: today);
    expect(job.days['2026-11-30']!.keys, ['w2']);
    job = removeAttendance(job, date: monday, workerId: 'w2', reason: 'Entered by mistake', at: today);
    expect(job.days.containsKey('2026-11-30'), isFalse);
    expect(job.edits, hasLength(2));
    expect(job.edits.last.after, 'deleted');
  });

  test('a lot can be deleted with a reason that stays in the crop period notes', () {
    final lot = newLot(id: 'l1', lotNumber: '1', lotDate: monday, bagCount: 2);
    final period = CropPeriod(id: 'p', customerId: 'c', fieldId: 'f', crop: 'Paddy', startDate: monday, lots: [lot]);
    expect(() => withoutLot(period, 'l1', reason: 'short', at: today), throwsArgumentError);
    final after = withoutLot(period, 'l1', reason: 'Entered twice by mistake', at: today);
    expect(after.lots, isEmpty);
    expect(after.notes, contains('Lot 1 deleted on 2026-12-01: Entered twice by mistake'));
  });

  test('a field with no saved team loads an empty team', () async {
    final store = FarmStore(MemoryAgriStorage());
    final team = await loadFieldTeam(store, customerName: 'Nobody', fieldName: 'Nowhere');
    expect(team.workers, isEmpty);
    expect(team.lastDay, isNull);
  });
}
