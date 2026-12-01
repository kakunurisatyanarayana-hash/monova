import 'agri_model.dart';
import 'farm_hierarchy.dart';
import 'farm_store_json.dart';
import 'labour.dart';

/// One line on the labour page for one day.
/// [wagePaise] is the wage for ONE person for a full day; null means Pending (never zero).
/// [people] is how many people the line stands for (a family of 3 is 3).
/// [dayFraction] is 1 for a full day, 0.5 for a half day, or any part of a day.
class LabourDayPerson {
  const LabourDayPerson({required this.name, required this.present, this.wagePaise, this.people = 1, this.dayFraction = 1});

  final String name;
  final bool present;
  final int? wagePaise;
  final int people;
  final double dayFraction;
}

/// Saves one day of labour on one field in one go. Returns null on success, or a message for the user.
/// The people listed become the team for that field. Nothing is written unless every check passes.
/// A person who already has attendance for that day is not overwritten here; use the detailed records.
Future<String?> saveLabourDay(
  FarmStore store, {
  required String customerName,
  required String fieldName,
  required DateTime day,
  required DateTime today,
  required List<LabourDayPerson> people,
  required String Function() newId,
  String? leaderName,
  double leaderPercent = 0,
  int leaderPerPersonPaise = 0,
}) async {
  final cName = customerName.trim();
  final fName = fieldName.trim();
  if (cName.isEmpty) return 'Enter the customer name.';
  if (fName.isEmpty) return 'Enter the field name.';
  if (people.isEmpty) return 'Add at least one person who worked.';
  if (dayOnly(day).isAfter(dayOnly(today))) return 'The day cannot be in the future.';
  final seen = <String>{};
  for (final p in people) {
    final n = p.name.trim().toLowerCase();
    if (n.isEmpty) return 'A person has no name.';
    if (!seen.add(n)) return '${p.name.trim()} is listed twice.';
    if (p.wagePaise != null && p.wagePaise! < 0) return 'The wage for ${p.name} cannot be negative.';
    if (p.people < 1) return 'The number of people for ${p.name} must be at least 1.';
    if (p.dayFraction <= 0 || p.dayFraction > 1) return 'The day for ${p.name} must be more than 0 and at most a full day.';
  }

  final customers = [...await store.customers()];
  var customer = _byName(customers, cName, (c) => c.name);
  final newCustomer = customer == null;
  customer ??= Customer(id: newId(), name: cName);

  final fields = [...await store.fields()];
  var field = _byName(fields.where((f) => f.customerId == customer!.id).toList(), fName, (f) => f.name);
  final newField = field == null;
  field ??= Field(id: newId(), customerId: customer.id, name: fName);

  final jobs = [...await store.labourJobs()];
  final existingIndex = jobs.indexWhere((j) => j.fieldId == field!.id && !j.job.closed);
  final LabourJob labour = existingIndex >= 0
      ? jobs[existingIndex]
      : LabourJob(id: newId(), customerId: customer.id, fieldId: field.id, groupId: '', job: Job(id: newId(), title: 'Labour on $fName'));

  final employees = [...await store.employees()];
  final key = dayKey(day);
  var job = labour.job;
  final workerIds = <String>[];
  final newEmployees = <Worker>[];

  // Check everything first, so a refused day leaves no half-saved records.
  for (final p in people) {
    final existing = _byName(employees, p.name.trim(), (w) => w.name);
    final id = existing?.id ?? _byName(newEmployees, p.name.trim(), (w) => w.name)?.id;
    if (id != null && job.days[key]?[id] != null) {
      return '${p.name.trim()} already has a wage or attendance entry for this day. Change it from All records.';
    }
    if (id == null) {
      final worker = Worker(id: newId(), name: p.name.trim(), defaultWagePaise: p.wagePaise, headcount: p.people);
      newEmployees.add(worker);
      workerIds.add(worker.id);
    } else {
      workerIds.add(id);
    }
  }

  try {
    for (var i = 0; i < people.length; i++) {
      final p = people[i];
      job = addWorkerToJob(job, workerIds[i]);
      job = recordAttendance(
        job,
        date: day,
        workerId: workerIds[i],
        today: today,
        present: p.present,
        wagePaise: p.present ? p.wagePaise : null,
        people: p.people,
        dayFraction: p.dayFraction,
      );
    }
    // The people listed on this day are the team for this field from now on.
    job = setJobTeam(job, workerIds);
    // The team leader (mestri) earns commission on the others' work. Leader must be one of the people listed.
    // Only changed when a leader is given. A normal daily save leaves the leader as it was set on the team screen.
    if (leaderName != null) {
      final i = people.indexWhere((p) => p.name.trim().toLowerCase() == leaderName.trim().toLowerCase());
      if (i < 0) throw ArgumentError('The leader must be one of the people on the team.');
      job = setJobLeader(job, leaderId: workerIds[i], percent: leaderPercent, perPersonPaise: leaderPerPersonPaise);
    }
  } on ArgumentError catch (err) {
    return '${err.message}';
  } on StateError catch (err) {
    return '${err.message}';
  }

  final updated = labour.withJob(job);
  final savedJobs = existingIndex >= 0 ? [for (var i = 0; i < jobs.length; i++) i == existingIndex ? updated : jobs[i]] : [...jobs, updated];

  if (newCustomer) customers.add(customer);
  if (newField) fields.add(field);
  await store.saveCustomers(customers);
  await store.saveFields(fields);
  await store.saveEmployees([...employees, ...newEmployees]);
  await store.saveLabourJobs(savedJobs);
  return null;
}

/// Saves the team for a field from the team screen: each person's usual wage and head count, who is on the team,
/// and the leader with the commission. Creates the customer, field and labour record when they are new.
/// Null leaderName removes the leader. Returns null on success, or a message.
Future<String?> saveFieldTeam(
  FarmStore store, {
  required String customerName,
  required String fieldName,
  required List<Worker> team,
  required String Function() newId,
  String? leaderName,
  double leaderPercent = 0,
  int leaderPerPersonPaise = 0,
}) async {
  final cName = customerName.trim();
  final fName = fieldName.trim();
  if (cName.isEmpty) return 'Enter the customer name.';
  if (fName.isEmpty) return 'Enter the field name.';
  final seen = <String>{};
  for (final w in team) {
    final n = w.name.trim().toLowerCase();
    if (n.isEmpty) return 'A person has no name.';
    if (!seen.add(n)) return '${w.name.trim()} is on the team twice.';
    if (w.headcount < 1) return 'The head count for ${w.name} must be at least 1.';
    if (w.defaultWagePaise != null && w.defaultWagePaise! < 0) return 'The usual wage for ${w.name} cannot be negative.';
  }
  if (leaderPercent < 0 || leaderPercent > 100) return 'The commission percent must be between 0 and 100.';
  if (leaderPerPersonPaise < 0) return 'The commission per person cannot be negative.';

  final customers = [...await store.customers()];
  var customer = _byName(customers, cName, (c) => c.name);
  final newCustomer = customer == null;
  customer ??= Customer(id: newId(), name: cName);

  final fields = [...await store.fields()];
  var field = _byName(fields.where((f) => f.customerId == customer!.id).toList(), fName, (f) => f.name);
  final newField = field == null;
  field ??= Field(id: newId(), customerId: customer.id, name: fName);

  final employees = [...await store.employees()];
  final ids = <String>[];
  for (var i = 0; i < team.length; i++) {
    final w = team[i];
    final existingIndex = employees.indexWhere((e) => e.id == w.id);
    final byName = existingIndex >= 0 ? -1 : employees.indexWhere((e) => e.name.trim().toLowerCase() == w.name.trim().toLowerCase());
    final at = existingIndex >= 0 ? existingIndex : byName;
    if (at >= 0) {
      final e = employees[at];
      employees[at] = Worker(id: e.id, name: e.name, defaultWagePaise: w.defaultWagePaise, headcount: w.headcount);
      ids.add(e.id);
    } else {
      final created = Worker(id: newId(), name: w.name.trim(), defaultWagePaise: w.defaultWagePaise, headcount: w.headcount);
      employees.add(created);
      ids.add(created.id);
    }
  }

  final jobs = [...await store.labourJobs()];
  final existingJob = jobs.indexWhere((j) => j.fieldId == field!.id && !j.job.closed);
  var labour = existingJob >= 0
      ? jobs[existingJob]
      : LabourJob(id: newId(), customerId: customer.id, fieldId: field.id, groupId: '', job: Job(id: newId(), title: 'Labour on $fName'));
  try {
    var job = setJobTeam(labour.job, ids);
    if (leaderName == null) {
      job = setJobLeader(job, leaderId: null);
    } else {
      final i = team.indexWhere((w) => w.name.trim().toLowerCase() == leaderName.trim().toLowerCase());
      if (i < 0) return 'The leader must be one of the people on the team.';
      job = setJobLeader(job, leaderId: ids[i], percent: leaderPercent, perPersonPaise: leaderPerPersonPaise);
    }
    labour = labour.withJob(job);
  } on ArgumentError catch (err) {
    return '${err.message}';
  } on StateError catch (err) {
    return '${err.message}';
  }
  final savedJobs = existingJob >= 0 ? [for (var i = 0; i < jobs.length; i++) i == existingJob ? labour : jobs[i]] : [...jobs, labour];

  if (newCustomer) customers.add(customer);
  if (newField) fields.add(field);
  await store.saveCustomers(customers);
  await store.saveFields(fields);
  await store.saveEmployees(employees);
  await store.saveLabourJobs(savedJobs);
  return null;
}

/// Saves the given people as a named group. People who are not saved yet are saved first, matched by id or by name.
/// Returns null on success, or a message for the user. A group name already in use is refused.
Future<String?> saveTeamAsGroup(
  FarmStore store, {
  required String name,
  required List<Worker> team,
  required String customerId,
  required String Function() newId,
}) async {
  final n = name.trim();
  if (n.isEmpty) return 'Name the group first, for example Ravi team.';
  if (team.isEmpty) return 'Add people to the team first.';
  final groups = [...await store.groups()];
  if (groups.any((g) => g.name.trim().toLowerCase() == n.toLowerCase())) return 'A group called $n already exists. Choose another name.';
  final people = [...await store.employees()];
  final ids = <String>[];
  for (final w in team) {
    final existing = _byName(people, w.id, (e) => e.id) ?? _byName(people, w.name, (e) => e.name);
    if (existing != null) {
      ids.add(existing.id);
    } else {
      final saved = Worker(id: newId(), name: w.name.trim(), defaultWagePaise: w.defaultWagePaise, headcount: w.headcount);
      people.add(saved);
      ids.add(saved.id);
    }
  }
  await store.saveEmployees(people);
  await store.saveGroups([...groups, LabourGroup(id: newId(), customerId: customerId, name: n, employeeIds: ids)]);
  return null;
}

/// The team already working on a field, and what each person had on its last work day.
/// Used to fill the page for the same field, so the same people do not have to be picked again.
class FieldTeam {
  const FieldTeam({this.workers = const [], this.lastDay, this.lastDayEntries = const {}, this.leaderName, this.leaderPercent = 0, this.leaderPerPersonPaise = 0});

  final List<Worker> workers;
  final DateTime? lastDay;

  /// The team leader saved for this field, and how the commission is worked out.
  final String? leaderName;
  final double leaderPercent;
  final int leaderPerPersonPaise;

  /// The last work day's entry for each worker id.
  final Map<String, Attendance> lastDayEntries;
}

Future<FieldTeam> loadFieldTeam(FarmStore store, {required String customerName, required String fieldName}) async {
  final customers = await store.customers();
  final customer = _byName(customers, customerName.trim(), (c) => c.name);
  if (customer == null) return const FieldTeam();
  final fields = await store.fields();
  final field = _byName(fields.where((f) => f.customerId == customer.id).toList(), fieldName.trim(), (f) => f.name);
  if (field == null) return const FieldTeam();
  final jobs = await store.labourJobs();
  final open = jobs.where((j) => j.fieldId == field.id && !j.job.closed).toList();
  if (open.isEmpty) return const FieldTeam();
  final job = open.first.job;
  final employees = await store.employees();
  final workers = [
    for (final id in job.workerIds)
      if (employees.where((e) => e.id == id).isNotEmpty) employees.firstWhere((e) => e.id == id),
  ];
  String? lastKey;
  for (final k in job.days.keys) {
    if (job.days[k]!.isNotEmpty && (lastKey == null || k.compareTo(lastKey) > 0)) lastKey = k;
  }
  return FieldTeam(
    workers: workers,
    lastDay: lastKey == null ? null : DateTime.parse(lastKey),
    lastDayEntries: lastKey == null ? const {} : job.days[lastKey]!,
    leaderName: job.leaderId == null || job.leaderId!.isEmpty ? null : employees.where((e) => e.id == job.leaderId).map((e) => e.name).firstOrNull,
    leaderPercent: job.leaderPercent,
    leaderPerPersonPaise: job.leaderPerPersonPaise,
  );
}

T? _byName<T>(List<T> items, String name, String Function(T) nameOf) {
  final wanted = name.trim().toLowerCase();
  for (final item in items) {
    if (nameOf(item).trim().toLowerCase() == wanted) return item;
  }
  return null;
}
