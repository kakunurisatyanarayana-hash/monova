import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_model.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/agri/labour_entry.dart';

void main() {
  var n = 0;
  String newId() => 'G${n++}';

  setUp(() {
    n = 0;
    AgriStore.testStorage = MemoryAgriStorage();
  });

  test('a team with people not saved yet is saved as a group, with those people', () async {
    final store = FarmStore(MemoryAgriStorage());
    final problem = await saveTeamAsGroup(store,
        name: 'Ravi team', customerId: '', newId: newId, team: const [Worker(id: 'new-1', name: 'Ravi'), Worker(id: 'new-2', name: 'Lakshmi', headcount: 2)]);
    expect(problem, isNull);

    final people = await store.employees();
    expect(people.map((p) => p.name), ['Ravi', 'Lakshmi']);
    final group = (await store.groups()).single;
    expect(group.name, 'Ravi team');
    expect(group.employeeIds, people.map((p) => p.id).toList());
    expect((await store.employees()).firstWhere((p) => p.name == 'Lakshmi').headcount, 2);
  });

  test('people already saved are used, not saved twice', () async {
    final store = FarmStore(MemoryAgriStorage());
    await store.saveEmployees(const [Worker(id: 'e1', name: 'Ravi')]);
    final problem = await saveTeamAsGroup(store, name: 'Ravi team', customerId: '', newId: newId, team: const [Worker(id: 'new-9', name: 'ravi')]);
    expect(problem, isNull);
    expect((await store.employees()), hasLength(1));
    expect((await store.groups()).single.employeeIds, ['e1']);
  });

  test('a group name already in use is refused, and nothing is saved', () async {
    final store = FarmStore(MemoryAgriStorage());
    await saveTeamAsGroup(store, name: 'Ravi team', customerId: '', newId: newId, team: const [Worker(id: 'a', name: 'Ravi')]);
    final problem = await saveTeamAsGroup(store, name: 'RAVI TEAM', customerId: '', newId: newId, team: const [Worker(id: 'b', name: 'Lakshmi')]);
    expect(problem, contains('already exists'));
    expect((await store.groups()), hasLength(1));
    expect((await store.employees()).map((p) => p.name), ['Ravi']);
  });

  test('an empty name or an empty team is refused', () async {
    final store = FarmStore(MemoryAgriStorage());
    expect(await saveTeamAsGroup(store, name: '  ', customerId: '', newId: newId, team: const [Worker(id: 'a', name: 'Ravi')]), contains('Name the group'));
    expect(await saveTeamAsGroup(store, name: 'Team', customerId: '', newId: newId, team: const []), contains('Add people'));
    expect(await store.groups(), isEmpty);
  });
}
