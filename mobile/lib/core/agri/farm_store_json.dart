import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../sync/sync_config.dart' show scheduleSync;
import 'agri_model.dart';
import 'agri_store.dart';
import 'farm_hierarchy.dart';
import 'farm_sync.dart';
import 'labour.dart';

// ---------------------------------------------------------------- JSON for the hierarchy

String? _isoOrNull(DateTime? d) => d?.toUtc().toIso8601String();
DateTime? _dateOrNull(Object? s) => s == null ? null : DateTime.parse('$s');

Map<String, dynamic> customerToJson(Customer c) => {'id': c.id, 'name': c.name, 'mobile': c.mobile, 'village': c.village, 'notes': c.notes, 'active': c.active};
Customer customerFromJson(Map<String, dynamic> j) => Customer(
      id: '${j['id']}',
      name: '${j['name']}',
      mobile: '${j['mobile'] ?? ''}',
      village: '${j['village'] ?? ''}',
      notes: '${j['notes'] ?? ''}',
      active: j['active'] != false,
    );

Map<String, dynamic> fieldToJson(Field f) => {
      'id': f.id,
      'customerId': f.customerId,
      'name': f.name,
      'location': f.location,
      'village': f.village,
      'areaAcres': f.areaAcres,
      'notes': f.notes,
      'active': f.active,
    };
Field fieldFromJson(Map<String, dynamic> j) => Field(
      id: '${j['id']}',
      customerId: '${j['customerId']}',
      name: '${j['name']}',
      location: '${j['location'] ?? ''}',
      village: '${j['village'] ?? ''}',
      areaAcres: (j['areaAcres'] as num?)?.toDouble(),
      notes: '${j['notes'] ?? ''}',
      active: j['active'] != false,
    );

Map<String, dynamic> _amountToJson(LotAmount a) => {'paise': a.paise, 'date': _isoOrNull(a.date), 'label': a.label};
LotAmount _amountFromJson(Map<String, dynamic> j) => LotAmount(paise: (j['paise'] as num).toInt(), date: _dateOrNull(j['date'])!, label: '${j['label'] ?? ''}');

Map<String, dynamic> lotToJson(Lot l) => {
      'id': l.id,
      'lotNumber': l.lotNumber,
      'lotDate': _isoOrNull(l.lotDate),
      'bagCount': l.bagCount,
      'bagWeights': l.bagWeights,
      'deduction': deductionToJson(l.deduction),
      'ratePerKgPaise': l.ratePerKgPaise,
      'expenses': [for (final e in l.expenses) _amountToJson(e)],
      'payments': [for (final p in l.payments) _amountToJson(p)],
      'edits': [for (final e in l.edits) editToJson(e)],
    };
Lot lotFromJson(Map<String, dynamic> j) => Lot(
      id: '${j['id']}',
      lotNumber: '${j['lotNumber']}',
      lotDate: _dateOrNull(j['lotDate'])!,
      bagCount: (j['bagCount'] as num).toInt(),
      bagWeights: [for (final w in (j['bagWeights'] as List<dynamic>? ?? const [])) w == null ? null : (w as num).toDouble()],
      deduction: deductionFromJson(Map<String, dynamic>.from(j['deduction'] as Map)),
      ratePerKgPaise: (j['ratePerKgPaise'] as num?)?.toInt(),
      expenses: [for (final e in (j['expenses'] as List<dynamic>? ?? const [])) _amountFromJson(Map<String, dynamic>.from(e as Map))],
      payments: [for (final p in (j['payments'] as List<dynamic>? ?? const [])) _amountFromJson(Map<String, dynamic>.from(p as Map))],
      edits: [for (final e in (j['edits'] as List<dynamic>? ?? const [])) editFromJson(Map<String, dynamic>.from(e as Map))],
    );

Map<String, dynamic> periodToJson(CropPeriod p) => {
      'id': p.id,
      'customerId': p.customerId,
      'fieldId': p.fieldId,
      'crop': p.crop,
      'variety': p.variety,
      'startDate': _isoOrNull(p.startDate),
      'endDate': _isoOrNull(p.endDate),
      'harvestDate': _isoOrNull(p.harvestDate),
      'notes': p.notes,
      'lots': [for (final l in p.lots) lotToJson(l)],
    };
CropPeriod periodFromJson(Map<String, dynamic> j) => CropPeriod(
      id: '${j['id']}',
      customerId: '${j['customerId']}',
      fieldId: '${j['fieldId']}',
      crop: '${j['crop']}',
      variety: '${j['variety'] ?? ''}',
      startDate: _dateOrNull(j['startDate'])!,
      endDate: _dateOrNull(j['endDate']),
      harvestDate: _dateOrNull(j['harvestDate']),
      notes: '${j['notes'] ?? ''}',
      lots: [for (final l in (j['lots'] as List<dynamic>? ?? const [])) lotFromJson(Map<String, dynamic>.from(l as Map))],
    );

Map<String, dynamic> groupToJson(LabourGroup g) => {'id': g.id, 'customerId': g.customerId, 'name': g.name, 'employeeIds': g.employeeIds};
LabourGroup groupFromJson(Map<String, dynamic> j) => LabourGroup(
      id: '${j['id']}',
      customerId: '${j['customerId']}',
      name: '${j['name']}',
      employeeIds: [for (final e in (j['employeeIds'] as List<dynamic>? ?? const [])) '$e'],
    );

Map<String, dynamic> labourJobToJson(LabourJob l) => {
      'id': l.id,
      'customerId': l.customerId,
      'fieldId': l.fieldId,
      'groupId': l.groupId,
      'job': jobToJson(l.job),
    };
LabourJob labourJobFromJson(Map<String, dynamic> j) => LabourJob(
      id: '${j['id']}',
      customerId: '${j['customerId']}',
      fieldId: '${j['fieldId']}',
      groupId: '${j['groupId'] ?? ''}',
      job: jobFromJson(Map<String, dynamic>.from(j['job'] as Map)),
    );

// ---------------------------------------------------------------- the store

/// Saves the whole farm hierarchy on this phone: customers, fields, crop periods with their lots, groups, employees and labour jobs.
class FarmStore {
  FarmStore([this.storage]);

  final AgriStorage? storage;

  AgriStorage get _s => storage ?? AgriStore.testStorage ?? (kIsWeb ? PrefsAgriStorage() : SecureAgriStorage());

  Future<List<Map<String, dynamic>>> _read(String key) async {
    final raw = await _s.read(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      return [for (final m in jsonDecode(raw) as List<dynamic>) Map<String, dynamic>.from(m as Map)];
    } catch (_) {
      return [];
    }
  }

  /// Saves one list. When sync is on, the changes are queued for the server and a send is scheduled.
  Future<void> _write(String key, List<Map<String, dynamic>> items) async {
    final kind = farmKindForKey[key];
    final queue = kind != null && farmSyncEnabled;
    final before = queue ? await _read(key) : const <Map<String, dynamic>>[];
    await _s.write(key, jsonEncode(items));
    if (queue) {
      await FarmSyncState(_s).enqueue(diffFarmRecords(kind, before, items));
      scheduleSync();
    }
  }

  Future<List<Customer>> customers() async => [for (final m in await _read('monova.farm.customers')) customerFromJson(m)];
  Future<void> saveCustomers(List<Customer> v) => _write('monova.farm.customers', [for (final c in v) customerToJson(c)]);

  Future<List<Field>> fields() async => [for (final m in await _read('monova.farm.fields')) fieldFromJson(m)];
  Future<void> saveFields(List<Field> v) => _write('monova.farm.fields', [for (final f in v) fieldToJson(f)]);

  Future<List<CropPeriod>> periods() async => [for (final m in await _read('monova.farm.periods')) periodFromJson(m)];
  Future<void> savePeriods(List<CropPeriod> v) => _write('monova.farm.periods', [for (final p in v) periodToJson(p)]);

  Future<List<LabourGroup>> groups() async => [for (final m in await _read('monova.farm.groups')) groupFromJson(m)];
  Future<void> saveGroups(List<LabourGroup> v) => _write('monova.farm.groups', [for (final g in v) groupToJson(g)]);

  Future<List<Worker>> employees() async => [for (final m in await _read('monova.farm.employees')) workerFromJson(m)];
  Future<void> saveEmployees(List<Worker> v) => _write('monova.farm.employees', [for (final w in v) workerToJson(w)]);

  Future<List<LabourJob>> labourJobs() async => [for (final m in await _read('monova.farm.labourjobs')) labourJobFromJson(m)];
  Future<void> saveLabourJobs(List<LabourJob> v) => _write('monova.farm.labourjobs', [for (final j in v) labourJobToJson(j)]);

  /// Deleted items, kept whole so they can be restored: {id, kind, label, at, reason, data}.
  Future<List<Map<String, dynamic>>> trashItems() => _read('monova.farm.trash');
  Future<void> saveTrashItems(List<Map<String, dynamic>> v) => _write('monova.farm.trash', v);
}
