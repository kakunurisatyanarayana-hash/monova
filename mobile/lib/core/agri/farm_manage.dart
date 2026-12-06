import '../i18n.dart';
import 'agri_model.dart';
import 'agri_store.dart';
import 'farm_hierarchy.dart';
import 'farm_store_json.dart';
import 'labour.dart';

/// Edit, delete and restore for the farm's saved records.
/// Rules, so nothing is left pointing at nothing:
///   - a customer with fields cannot be deleted (delete the fields first);
///   - a field with crop lots or labour work cannot be deleted;
///   - a person with any recorded attendance cannot be deleted, so their history stays;
///   - a person in a group cannot be deleted (remove them from the group first).
/// Everything deleted goes to the recycle bin with its full contents, and can be restored from there.

String _id() => '${DateTime.now().microsecondsSinceEpoch}${_counter++}';
int _counter = 0;

Future<void> _toBin(FarmStore s, {required String kind, required String label, required Map<String, dynamic> data, String reason = ''}) async {
  final items = await s.trashItems();
  items.add({'id': _id(), 'kind': kind, 'label': label, 'at': DateTime.now().toUtc().toIso8601String(), 'reason': reason, 'data': data});
  await s.saveTrashItems(items);
}

bool _sameName(String a, String b) => a.trim().toLowerCase() == b.trim().toLowerCase();

// ---------------------------------------------------------------- edit

Future<String?> updateCustomer(FarmStore s, Customer c) async {
  final problem = checkCustomer(c);
  if (problem != null) return problem;
  final all = await s.customers();
  if (!all.any((x) => x.id == c.id)) return tr('agri_customer_gone');
  if (all.any((x) => x.id != c.id && _sameName(x.name, c.name))) return tr('agri_customer_dup_name');
  await s.saveCustomers([for (final x in all) x.id == c.id ? c : x]);
  return null;
}

Future<String?> updateField(FarmStore s, Field f) async {
  if (f.name.trim().isEmpty) return tr('agri_enter_field_name');
  final all = await s.fields();
  if (!all.any((x) => x.id == f.id)) return tr('agri_field_gone');
  if (all.any((x) => x.id != f.id && x.customerId == f.customerId && _sameName(x.name, f.name))) return tr('agri_field_dup_name');
  if (f.areaAcres != null && f.areaAcres! < 0) return tr('agri_area_negative');
  await s.saveFields([for (final x in all) x.id == f.id ? f : x]);
  return null;
}

Future<String?> updateEmployee(FarmStore s, Worker w) async {
  if (w.name.trim().isEmpty) return tr('agri_enter_person_name');
  if (w.headcount < 1) return tr('agri_headcount_min');
  if (w.defaultWagePaise != null && w.defaultWagePaise! < 0) return tr('agri_usual_wage_negative');
  final all = await s.employees();
  if (!all.any((x) => x.id == w.id)) return tr('agri_person_gone');
  if (all.any((x) => x.id != w.id && _sameName(x.name, w.name))) return tr('agri_person_dup_name');
  await s.saveEmployees([for (final x in all) x.id == w.id ? w : x]);
  return null;
}

Future<String?> updateGroup(FarmStore s, LabourGroup g) async {
  if (g.name.trim().isEmpty) return tr('agri_enter_group_name');
  final all = await s.groups();
  if (!all.any((x) => x.id == g.id)) return tr('agri_group_gone');
  if (all.any((x) => x.id != g.id && _sameName(x.name, g.name))) return tr('agri_group_dup_name');
  await s.saveGroups([for (final x in all) x.id == g.id ? g : x]);
  return null;
}

// ---------------------------------------------------------------- delete (to the bin)

Future<String?> deleteCustomer(FarmStore s, String id) async {
  final cu = (await s.customers()).where((c) => c.id == id).firstOrNull;
  if (cu == null) return tr('agri_customer_gone');
  final fields = (await s.fields()).where((f) => f.customerId == id).length;
  if (fields > 0) {
    return trf(fields == 1 ? 'agri_customer_has_fields_one' : 'agri_customer_has_fields_many', {'name': cu.name, 'count': fields});
  }
  await _toBin(s, kind: 'customer', label: cu.name, data: customerToJson(cu));
  await s.saveCustomers([for (final c in await s.customers()) if (c.id != id) c]);
  return null;
}

Future<String?> deleteField(FarmStore s, String id) async {
  final field = (await s.fields()).where((f) => f.id == id).firstOrNull;
  if (field == null) return tr('agri_field_gone');
  final periods = (await s.periods()).where((p) => p.fieldId == id).length;
  if (periods > 0) {
    return trf(periods == 1 ? 'agri_field_has_records_one' : 'agri_field_has_records_many', {'name': field.name, 'count': periods});
  }
  final jobs = (await s.labourJobs()).where((j) => j.fieldId == id).length;
  if (jobs > 0) return trf('agri_field_has_labour', {'name': field.name});
  await _toBin(s, kind: 'field', label: '${field.name} (${field.village})', data: fieldToJson(field));
  await s.saveFields([for (final f in await s.fields()) if (f.id != id) f]);
  return null;
}

Future<String?> deleteEmployee(FarmStore s, String id) async {
  final person = (await s.employees()).where((e) => e.id == id).firstOrNull;
  if (person == null) return tr('agri_person_gone');
  for (final lj in await s.labourJobs()) {
    final recorded = lj.job.days.values.any((day) => day.containsKey(id));
    if (recorded) return trf('agri_person_has_labour', {'name': person.name});
  }
  final group = (await s.groups()).where((g) => g.employeeIds.contains(id)).firstOrNull;
  if (group != null) return trf('agri_person_in_group', {'name': person.name, 'group': group.name});
  await _toBin(s, kind: 'employee', label: person.name, data: workerToJson(person));
  await s.saveEmployees([for (final e in await s.employees()) if (e.id != id) e]);
  // Taken off any field team (they have no recorded days, so this only changes the team list).
  final jobs = await s.labourJobs();
  await s.saveLabourJobs([
    for (final lj in jobs)
      lj.job.workerIds.contains(id) ? lj.withJob(_withoutWorker(lj.job, id)) : lj,
  ]);
  return null;
}

Future<String?> deleteGroup(FarmStore s, String id) async {
  final g = (await s.groups()).where((x) => x.id == id).firstOrNull;
  if (g == null) return tr('agri_group_gone');
  await _toBin(s, kind: 'group', label: g.name, data: groupToJson(g));
  await s.saveGroups([for (final x in await s.groups()) if (x.id != id) x]);
  return null;
}

/// Deletes one lot from its crop period. The whole lot goes to the bin, and the reason is kept in the period notes.
Future<String?> deleteLot(FarmStore s, {required String periodId, required String lotId, required String reason, required DateTime at}) async {
  final why = checkEditReason(reason);
  if (why != null) return why;
  final periods = await s.periods();
  final period = periods.where((p) => p.id == periodId).firstOrNull;
  if (period == null) return tr('agri_period_gone');
  final lot = period.lots.where((l) => l.id == lotId).firstOrNull;
  if (lot == null) return tr('agri_lot_gone');
  final updated = withoutLot(period, lotId, reason: reason, at: at);
  await _toBin(s, kind: 'lot', label: 'Lot ${lot.lotNumber} · ${period.crop}', reason: reason.trim(), data: {'periodId': periodId, 'lot': lotToJson(lot)});
  await s.savePeriods([for (final p in periods) p.id == periodId ? updated : p]);
  return null;
}

// ---------------------------------------------------------------- restore and permanent delete

/// Puts a deleted item back. Returns a message when it cannot be restored, for example when its parent is gone.
Future<String?> restoreFromBin(FarmStore s, String binId) async {
  final items = await s.trashItems();
  final item = items.where((i) => i['id'] == binId).firstOrNull;
  if (item == null) return tr('agri_bin_gone');
  final data = Map<String, dynamic>.from(item['data'] as Map);
  final kind = '${item['kind']}';
  switch (kind) {
    case 'customer':
      final c = customerFromJson(data);
      final all = await s.customers();
      if (all.any((x) => x.id == c.id || _sameName(x.name, c.name))) return tr('agri_restore_customer_dup');
      await s.saveCustomers([...all, c]);
      break;
    case 'field':
      final f = fieldFromJson(data);
      if (!(await s.customers()).any((c) => c.id == f.customerId)) return tr('agri_restore_field_customer');
      final all = await s.fields();
      if (all.any((x) => x.id == f.id)) return tr('agri_field_already');
      await s.saveFields([...all, f]);
      break;
    case 'employee':
      final w = workerFromJson(data);
      final all = await s.employees();
      if (all.any((x) => x.id == w.id || _sameName(x.name, w.name))) return tr('agri_restore_person_dup');
      await s.saveEmployees([...all, w]);
      break;
    case 'group':
      final g = groupFromJson(data);
      final all = await s.groups();
      if (all.any((x) => x.id == g.id || _sameName(x.name, g.name))) return tr('agri_restore_group_dup');
      await s.saveGroups([...all, g]);
      break;
    case 'lot':
      final periodId = '${data['periodId']}';
      final lot = lotFromJson(Map<String, dynamic>.from(data['lot'] as Map));
      final periods = await s.periods();
      final period = periods.where((p) => p.id == periodId).firstOrNull;
      if (period == null) return tr('agri_restore_lot_period');
      if (period.lots.any((l) => l.id == lot.id || l.lotNumber == lot.lotNumber)) return tr('agri_restore_lot_dup');
      await s.savePeriods([for (final p in periods) p.id == periodId ? _withLot(p, lot) : p]);
      break;
    default:
      return tr('agri_cannot_restore');
  }
  await s.saveTrashItems([for (final i in items) if (i['id'] != binId) i]);
  return null;
}

/// Removes an item from the bin for good.
Future<void> deleteForever(FarmStore s, String binId) async {
  final items = await s.trashItems();
  await s.saveTrashItems([for (final i in items) if (i['id'] != binId) i]);
}

// ---------------------------------------------------------------- labour team

/// Sets who is on a field's team from the labour history. Past attendance is kept.
Future<String?> setTeam(FarmStore s, {required String labourJobId, required List<String> workerIds}) async {
  final jobs = await s.labourJobs();
  final lj = jobs.where((j) => j.id == labourJobId).firstOrNull;
  if (lj == null) return tr('agri_labour_gone');
  try {
    final updated = lj.withJob(setJobTeam(lj.job, workerIds));
    await s.saveLabourJobs([for (final j in jobs) j.id == labourJobId ? updated : j]);
  } on StateError catch (e) {
    return '${e.message}';
  }
  return null;
}

// ---------------------------------------------------------------- helpers

Job _withoutWorker(Job job, String workerId) => Job(
      id: job.id,
      title: job.title,
      plannedStart: job.plannedStart,
      expectedDays: job.expectedDays,
      commissionPaise: job.commissionPaise,
      actualStart: job.actualStart,
      actualEnd: job.actualEnd,
      closed: job.closed,
      workerIds: [for (final w in job.workerIds) if (w != workerId) w],
      days: job.days,
      edits: job.edits,
      payouts: job.payouts,
      leaderId: job.leaderId == workerId ? '' : job.leaderId,
      leaderPercent: job.leaderId == workerId ? 0 : job.leaderPercent,
      leaderPerPersonPaise: job.leaderId == workerId ? 0 : job.leaderPerPersonPaise,
    );

CropPeriod _withLot(CropPeriod p, Lot lot) => CropPeriod(
      id: p.id,
      customerId: p.customerId,
      fieldId: p.fieldId,
      crop: p.crop,
      variety: p.variety,
      startDate: p.startDate,
      endDate: p.endDate,
      harvestDate: p.harvestDate,
      notes: p.notes,
      lots: [...p.lots, lot],
    );
