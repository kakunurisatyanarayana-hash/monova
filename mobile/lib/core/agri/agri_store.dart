import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'agri_model.dart';

/// Where the farm data text is kept. Phones use the platform's secure storage, as the vault does.
/// Web uses the browser's local storage. Tests use memory.
abstract class AgriStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class SecureAgriStorage implements AgriStorage {
  static const _secure = FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _secure.read(key: key);

  @override
  Future<void> write(String key, String value) => _secure.write(key: key, value: value);
}

class PrefsAgriStorage implements AgriStorage {
  @override
  Future<String?> read(String key) async => (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String key, String value) async => (await SharedPreferences.getInstance()).setString(key, value);
}

class MemoryAgriStorage implements AgriStorage {
  final _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;
}

// ---------------------------------------------------------------- JSON for each record

String? _iso(DateTime? d) => d?.toUtc().toIso8601String();
DateTime? _date(Object? s) => s == null ? null : DateTime.parse('$s');

Map<String, dynamic> deductionToJson(DeductionSetting d) => {
      'method': d.method.name,
      'bags': d.bags,
      'bagWeightKg': d.bagWeightKg,
      'bagWeights': d.bagWeights,
      'kgPer100': d.kgPer100,
      'manualKg': d.manualKg,
      'limitKg': d.limitKg,
      'cutKg': d.cutKg,
    };

DeductionSetting deductionFromJson(Map<String, dynamic> j) => DeductionSetting(
      method: DeductionMethod.values.byName('${j['method']}'),
      bags: (j['bags'] as num?)?.toInt() ?? 0,
      bagWeightKg: (j['bagWeightKg'] as num?)?.toDouble() ?? 0,
      bagWeights: [for (final w in (j['bagWeights'] as List<dynamic>? ?? const [])) (w as num).toDouble()],
      kgPer100: (j['kgPer100'] as num?)?.toDouble() ?? 0,
      manualKg: (j['manualKg'] as num?)?.toDouble() ?? 0,
      limitKg: (j['limitKg'] as num?)?.toDouble() ?? 0,
      cutKg: (j['cutKg'] as num?)?.toDouble() ?? 0,
    );

Map<String, dynamic> editToJson(AgriEdit e) => {'at': _iso(e.at), 'reason': e.reason, 'before': e.before, 'after': e.after};
AgriEdit editFromJson(Map<String, dynamic> j) => AgriEdit(at: _date(j['at'])!, reason: '${j['reason']}', before: '${j['before']}', after: '${j['after']}');

Map<String, dynamic> cropLotToJson(CropLot l) => {
      'id': l.id,
      'crop': l.crop,
      'grossKg': l.grossKg,
      'deduction': deductionToJson(l.deduction),
      'ratePerKgPaise': l.ratePerKgPaise,
      'edits': [for (final e in l.edits) editToJson(e)],
    };

CropLot cropLotFromJson(Map<String, dynamic> j) => CropLot(
      id: '${j['id']}',
      crop: '${j['crop']}',
      grossKg: (j['grossKg'] as num).toDouble(),
      deduction: deductionFromJson(Map<String, dynamic>.from(j['deduction'] as Map)),
      ratePerKgPaise: (j['ratePerKgPaise'] as num?)?.toInt(),
      edits: [for (final e in (j['edits'] as List<dynamic>? ?? const [])) editFromJson(Map<String, dynamic>.from(e as Map))],
    );

Map<String, dynamic> workerToJson(Worker w) => {'id': w.id, 'name': w.name, 'defaultWagePaise': w.defaultWagePaise, 'headcount': w.headcount};
Worker workerFromJson(Map<String, dynamic> j) => Worker(
      id: '${j['id']}',
      name: '${j['name']}',
      defaultWagePaise: (j['defaultWagePaise'] as num?)?.toInt(),
      headcount: (j['headcount'] as num?)?.toInt() ?? 1,
    );

Map<String, dynamic> _attendanceToJson(Attendance a) => {
      'present': a.present,
      'wagePaise': a.wagePaise,
      'additionsPaise': a.additionsPaise,
      'people': a.people,
      'dayFraction': a.dayFraction,
    };
Attendance _attendanceFromJson(Map<String, dynamic> j) => Attendance(
      present: j['present'] == true,
      wagePaise: (j['wagePaise'] as num?)?.toInt(),
      additionsPaise: (j['additionsPaise'] as num?)?.toInt() ?? 0,
      people: (j['people'] as num?)?.toInt() ?? 1,
      dayFraction: (j['dayFraction'] as num?)?.toDouble() ?? 1,
    );

Map<String, dynamic> jobToJson(Job j) => {
      'id': j.id,
      'title': j.title,
      'plannedStart': _iso(j.plannedStart),
      'expectedDays': j.expectedDays,
      'commissionPaise': j.commissionPaise,
      'actualStart': _iso(j.actualStart),
      'actualEnd': _iso(j.actualEnd),
      'closed': j.closed,
      'workerIds': j.workerIds,
      'leaderId': j.leaderId,
      'leaderPercent': j.leaderPercent,
      'leaderPerPersonPaise': j.leaderPerPersonPaise,
      'payouts': [for (final p in j.payouts) {'id': p.id, 'workerId': p.workerId, 'paise': p.paise, 'date': _iso(p.date), 'note': p.note}],
      'days': {
        for (final day in j.days.entries) day.key: {for (final w in day.value.entries) w.key: _attendanceToJson(w.value)},
      },
      'edits': [for (final e in j.edits) editToJson(e)],
    };

Job jobFromJson(Map<String, dynamic> j) => Job(
      id: '${j['id']}',
      title: '${j['title']}',
      plannedStart: _date(j['plannedStart']),
      expectedDays: (j['expectedDays'] as num?)?.toInt(),
      commissionPaise: (j['commissionPaise'] as num?)?.toInt(),
      actualStart: _date(j['actualStart']),
      actualEnd: _date(j['actualEnd']),
      closed: j['closed'] == true,
      workerIds: [for (final w in (j['workerIds'] as List<dynamic>? ?? const [])) '$w'],
      leaderId: j['leaderId'] == null ? null : '${j['leaderId']}',
      leaderPercent: (j['leaderPercent'] as num?)?.toDouble() ?? 0,
      leaderPerPersonPaise: (j['leaderPerPersonPaise'] as num?)?.toInt() ?? 0,
      payouts: [
        for (final p in (j['payouts'] as List<dynamic>? ?? const []))
          Payout(
            id: '${(p as Map)['id']}',
            workerId: '${p['workerId']}',
            paise: (p['paise'] as num).toInt(),
            date: _date(p['date'])!,
            note: '${p['note'] ?? ''}',
          ),
      ],
      days: {
        for (final day in ((j['days'] as Map?) ?? const {}).entries)
          '${day.key}': {
            for (final w in (day.value as Map).entries) '${w.key}': _attendanceFromJson(Map<String, dynamic>.from(w.value as Map)),
          },
      },
      edits: [for (final e in (j['edits'] as List<dynamic>? ?? const [])) editFromJson(Map<String, dynamic>.from(e as Map))],
    );

// ---------------------------------------------------------------- the store

/// Loads and saves the farm data: crop lots, workers and jobs. Each list is stored as one JSON text.
class AgriStore {
  AgriStore([this.storage]);

  /// Tests and the app pass a storage; the default is the phone's secure storage (or browser storage on web).
  static AgriStorage? testStorage;

  final AgriStorage? storage;

  AgriStorage get _s => storage ?? testStorage ?? (kIsWeb ? PrefsAgriStorage() : SecureAgriStorage());

  Future<List<Map<String, dynamic>>> _readList(String key) async {
    final raw = await _s.read(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      return [for (final m in jsonDecode(raw) as List<dynamic>) Map<String, dynamic>.from(m as Map)];
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeList(String key, List<Map<String, dynamic>> items) => _s.write(key, jsonEncode(items));

  Future<List<CropLot>> loadLots() async => [for (final m in await _readList('monova.agri.lots')) cropLotFromJson(m)];
  Future<void> saveLots(List<CropLot> lots) => _writeList('monova.agri.lots', [for (final l in lots) cropLotToJson(l)]);

  Future<List<Worker>> loadWorkers() async => [for (final m in await _readList('monova.agri.workers')) workerFromJson(m)];
  Future<void> saveWorkers(List<Worker> workers) => _writeList('monova.agri.workers', [for (final w in workers) workerToJson(w)]);

  Future<List<Job>> loadJobs() async => [for (final m in await _readList('monova.agri.jobs')) jobFromJson(m)];
  Future<void> saveJobs(List<Job> jobs) => _writeList('monova.agri.jobs', [for (final j in jobs) jobToJson(j)]);
}
