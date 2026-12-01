import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/agri/labour_entry.dart';

void main() {
  var n = 0;
  String newId() => 'L${n++}';
  final today = DateTime(2026, 12, 1);
  final day = DateTime(2026, 11, 30);

  setUp(() {
    n = 0;
    AgriStore.testStorage = MemoryAgriStorage();
  });

  test('a day of labour saves people, absent days, and pending wages', () async {
    final store = FarmStore(MemoryAgriStorage());
    final problem = await saveLabourDay(store,
        customerName: 'Ramesh',
        fieldName: 'Main field',
        day: day,
        today: today,
        newId: newId,
        people: const [
          LabourDayPerson(name: 'Ravi', present: true, wagePaise: 50000),
          LabourDayPerson(name: 'Lakshmi', present: true),
          LabourDayPerson(name: 'Sridevi', present: false),
        ]);
    expect(problem, isNull);

    final job = (await store.labourJobs()).single.job;
    expect(job.actualDays, 1, reason: 'one day of work, even though two people came');
    expect(job.confirmedPaise, 50000);
    expect(job.pendingWageCount, 1, reason: 'Lakshmi came but has no wage yet');
    expect((await store.employees()).map((e) => e.name), ['Ravi', 'Lakshmi', 'Sridevi']);
  });

  test('the same person on the same day is refused, and nothing is written twice', () async {
    final store = FarmStore(MemoryAgriStorage());
    await saveLabourDay(store, customerName: 'Ramesh', fieldName: 'Main field', day: day, today: today, newId: newId, people: const [LabourDayPerson(name: 'Ravi', present: true, wagePaise: 50000)]);
    final problem = await saveLabourDay(store, customerName: 'Ramesh', fieldName: 'Main field', day: day, today: today, newId: newId, people: const [LabourDayPerson(name: 'Ravi', present: true, wagePaise: 40000)]);
    expect(problem, contains('Ravi'));
    expect((await store.labourJobs()).single.job.confirmedPaise, 50000);
  });

  test('a day in the future is refused', () async {
    final store = FarmStore(MemoryAgriStorage());
    final problem = await saveLabourDay(store, customerName: 'Ramesh', fieldName: 'Main field', day: DateTime(2026, 12, 5), today: today, newId: newId, people: const [LabourDayPerson(name: 'Ravi', present: true)]);
    expect(problem, isNotNull);
    expect(await store.labourJobs(), isEmpty);
  });

  test('the same name twice in one day is refused', () async {
    final store = FarmStore(MemoryAgriStorage());
    final problem = await saveLabourDay(store, customerName: 'Ramesh', fieldName: 'Main field', day: day, today: today, newId: newId, people: const [
      LabourDayPerson(name: 'Ravi', present: true),
      LabourDayPerson(name: 'ravi', present: true),
    ]);
    expect(problem, 'ravi is listed twice.');
  });

  test('a second day on the same field reuses the open job', () async {
    final store = FarmStore(MemoryAgriStorage());
    await saveLabourDay(store, customerName: 'Ramesh', fieldName: 'Main field', day: day, today: today, newId: newId, people: const [LabourDayPerson(name: 'Ravi', present: true, wagePaise: 50000)]);
    await saveLabourDay(store, customerName: 'Ramesh', fieldName: 'Main field', day: today, today: today, newId: newId, people: const [LabourDayPerson(name: 'Ravi', present: true, wagePaise: 60000)]);
    final jobs = await store.labourJobs();
    expect(jobs, hasLength(1));
    expect(jobs.single.job.actualDays, 2);
    expect(jobs.single.job.confirmedPaise, 110000);
  });
}
