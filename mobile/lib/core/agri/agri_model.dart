/// Agriculture and daily labour rules: crop weight deductions (tare), optional wages, actual attendance,
/// job closing and reopening, and edit history for money records. Pure Dart. Money is whole paise; weights are kg.

String dayKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// A change to a crop lot, job or attendance record. Kept forever, never edited.
class AgriEdit {
  const AgriEdit({required this.at, required this.reason, required this.before, required this.after});
  final DateTime at;
  final String reason;
  final String before;
  final String after;
}

/// Editing needs a real reason, as in the customer book.
String? checkEditReason(String reason) => reason.trim().replaceAll(RegExp(r'[^A-Za-z]'), '').length < 8
    ? 'Write the reason for this change (at least 8 letters).'
    : null;

// ---------------------------------------------------------------- Crop weight and tare deduction

enum DeductionMethod { none, perBag, per100Kg, manual }

String deductionLabel(DeductionMethod m) => switch (m) {
      DeductionMethod.none => 'No deduction',
      DeductionMethod.perBag => 'Per bag (empty bag weight)',
      DeductionMethod.per100Kg => 'Per 100 kg of gross',
      DeductionMethod.manual => 'Manual total',
    };

/// One deduction choice. Only the fields for the chosen [method] are used; the others are ignored.
class DeductionSetting {
  const DeductionSetting({
    this.method = DeductionMethod.none,
    this.bags = 0,
    this.bagWeightKg = 0,
    this.bagWeights = const [],
    this.kgPer100 = 0,
    this.manualKg = 0,
  });

  final DeductionMethod method;

  /// Number of bags, used when [bagWeights] is empty.
  final int bags;

  /// Empty weight of each bag, used when [bagWeights] is empty.
  final double bagWeightKg;

  /// Different empty weights for different bags. When given, each bag counts with its own weight.
  final List<double> bagWeights;

  /// Kilograms to deduct for every 100 kg of gross weight.
  final double kgPer100;

  /// The total deduction typed in by the user.
  final double manualKg;
}

/// The deduction in kg for this setting on this gross weight. Only the chosen method is applied.
double deductionKg(DeductionSetting s, double grossKg) => switch (s.method) {
      DeductionMethod.none => 0,
      DeductionMethod.perBag => s.bagWeights.isNotEmpty ? s.bagWeights.fold<double>(0, (a, b) => a + b) : s.bags * s.bagWeightKg,
      DeductionMethod.per100Kg => grossKg * s.kgPer100 / 100,
      DeductionMethod.manual => s.manualKg,
    };

/// The first problem with this setting for this gross weight, or null when it is usable.
String? checkDeduction(DeductionSetting s, double grossKg) {
  if (grossKg <= 0) return 'Gross weight must be more than 0 kg.';
  if (s.bags < 0 || s.bagWeightKg < 0 || s.kgPer100 < 0 || s.manualKg < 0) return 'Deduction values cannot be negative.';
  if (s.bagWeights.any((w) => w < 0)) return 'A bag weight cannot be negative.';
  if (s.method == DeductionMethod.perBag && s.bagWeights.isEmpty && s.bags == 0 && s.bagWeightKg == 0) {
    return null; // an empty per-bag setting is simply no deduction yet
  }
  final d = deductionKg(s, grossKg);
  if (d > grossKg) return 'The deduction (${d.toStringAsFixed(2)} kg) cannot be more than the gross weight (${grossKg.toStringAsFixed(2)} kg).';
  return null;
}

class CropLot {
  const CropLot({
    required this.id,
    required this.crop,
    required this.grossKg,
    this.deduction = const DeductionSetting(),
    this.ratePerKgPaise,
    this.edits = const [],
  });

  final String id;
  final String crop;
  final double grossKg;
  final DeductionSetting deduction;

  /// Price per kg of net weight, in paise. Null means the rate is not entered yet, so the value is Pending.
  final int? ratePerKgPaise;
  final List<AgriEdit> edits;

  double get deductionTotalKg => deductionKg(deduction, grossKg);
  double get netKg => grossKg - deductionTotalKg;

  /// Value of the net weight, or null while the rate is pending.
  int? get valuePaise => ratePerKgPaise == null ? null : (netKg * ratePerKgPaise!).round();
}

/// Changes a lot, keeping a history entry. Refused without a reason or when the new deduction is not valid.
CropLot editLot(CropLot lot, {required DeductionSetting deduction, double? grossKg, int? ratePerKgPaise, required String reason, required DateTime at}) {
  final why = checkEditReason(reason);
  if (why != null) throw ArgumentError(why);
  final gross = grossKg ?? lot.grossKg;
  final problem = checkDeduction(deduction, gross);
  if (problem != null) throw ArgumentError(problem);
  final before = 'gross ${lot.grossKg} kg, ${deductionLabel(lot.deduction.method)} ${deductionKg(lot.deduction, lot.grossKg)} kg, rate ${lot.ratePerKgPaise ?? 'pending'}';
  final after = 'gross $gross kg, ${deductionLabel(deduction.method)} ${deductionKg(deduction, gross)} kg, rate ${ratePerKgPaise ?? lot.ratePerKgPaise ?? 'pending'}';
  return CropLot(
    id: lot.id,
    crop: lot.crop,
    grossKg: gross,
    deduction: deduction,
    ratePerKgPaise: ratePerKgPaise ?? lot.ratePerKgPaise,
    edits: [...lot.edits, AgriEdit(at: at, reason: reason.trim(), before: before, after: after)],
  );
}

// ---------------------------------------------------------------- Labour: workers, jobs, attendance

class Worker {
  const Worker({required this.id, required this.name, this.defaultWagePaise});
  final String id;
  final String name;

  /// Optional. Leave null and every day's wage is entered later, or per day.
  final int? defaultWagePaise;
}

/// One worker on one day. A null [wagePaise] is Pending: never counted as zero, never counted as payable.
class Attendance {
  const Attendance({this.present = true, this.wagePaise, this.additionsPaise = 0});
  final bool present;
  final int? wagePaise;

  /// Extra payments for the day, such as an allowance. Counted only when the day's wage is entered.
  final int additionsPaise;

  bool get wagePending => present && wagePaise == null;
  int get payablePaise => present && wagePaise != null ? wagePaise! + additionsPaise : 0;
}

class Job {
  const Job({
    required this.id,
    required this.title,
    this.plannedStart,
    this.expectedDays,
    this.commissionPaise,
    this.actualStart,
    this.actualEnd,
    this.closed = false,
    this.workerIds = const [],
    this.days = const {},
    this.edits = const [],
  });

  final String id;
  final String title;

  /// Optional planning fields. Expected days only guide the plan; the actual wage comes from attendance.
  final DateTime? plannedStart;
  final int? expectedDays;
  final int? commissionPaise;

  final DateTime? actualStart;
  final DateTime? actualEnd;
  final bool closed;
  final List<String> workerIds;

  /// Attendance by day (yyyy-MM-dd), then by worker id.
  final Map<String, Map<String, Attendance>> days;
  final List<AgriEdit> edits;

  /// Days on which anyone was present. This is the actual working days, never the expected days.
  int get actualDays => days.entries.where((e) => e.value.values.any((a) => a.present)).length;

  /// Wages entered for present days, including additions. Pending wages are not included.
  int get confirmedPaise => days.values.fold(0, (sum, day) => sum + day.values.fold(0, (s, a) => s + a.payablePaise));

  /// Present days where the wage has not been entered yet.
  int get pendingWageCount => days.values.fold(0, (sum, day) => sum + day.values.where((a) => a.wagePending).length);

  int daysFor(String workerId) => days.values.where((day) => day[workerId]?.present == true).length;

  int confirmedFor(String workerId) => days.values.fold(0, (sum, day) => sum + (day[workerId]?.payablePaise ?? 0));
}

/// Adds a worker to the job. Refused on a closed job.
Job addWorkerToJob(Job job, String workerId) {
  if (job.closed) throw StateError('This job is closed. Reopen it to change the team.');
  if (job.workerIds.contains(workerId)) return job;
  return _copy(job, workerIds: [...job.workerIds, workerId]);
}

/// Records attendance for one worker on one day. Future dates are refused. The first day starts the job.
Job recordAttendance(
  Job job, {
  required DateTime date,
  required String workerId,
  required DateTime today,
  bool present = true,
  int? wagePaise,
  int additionsPaise = 0,
}) {
  if (job.closed) throw StateError('This job is closed. Reopen it to record attendance.');
  final d = dayOnly(date);
  if (d.isAfter(dayOnly(today))) throw ArgumentError('Attendance cannot be recorded for a future date.');
  if (!job.workerIds.contains(workerId)) throw ArgumentError('Add this worker to the job first.');
  if (wagePaise != null && wagePaise < 0) throw ArgumentError('A wage cannot be negative.');
  if (additionsPaise < 0) throw ArgumentError('Additional payments cannot be negative.');
  final key = dayKey(d);
  final day = Map<String, Attendance>.from(job.days[key] ?? const {});
  day[workerId] = Attendance(present: present, wagePaise: wagePaise, additionsPaise: additionsPaise);
  final start = job.actualStart == null || d.isBefore(job.actualStart!) ? d : job.actualStart;
  return _copy(job, days: {...job.days, key: day}, actualStart: start);
}

/// Changes an existing attendance record (for example, to add a wage later). Keeps a history entry.
Job editAttendance(
  Job job, {
  required DateTime date,
  required String workerId,
  required DateTime today,
  required String reason,
  required DateTime at,
  bool? present,
  int? wagePaise,
  int? additionsPaise,
}) {
  final why = checkEditReason(reason);
  if (why != null) throw ArgumentError(why);
  final key = dayKey(dayOnly(date));
  final current = job.days[key]?[workerId];
  if (current == null) throw ArgumentError('No attendance is recorded for this worker on this day.');
  final updated = Attendance(
    present: present ?? current.present,
    wagePaise: wagePaise ?? current.wagePaise,
    additionsPaise: additionsPaise ?? current.additionsPaise,
  );
  final next = recordAttendance(job, date: date, workerId: workerId, today: today, present: updated.present, wagePaise: updated.wagePaise, additionsPaise: updated.additionsPaise);
  final before = 'present ${current.present}, wage ${current.wagePaise ?? 'pending'}, additions ${current.additionsPaise}';
  final after = 'present ${updated.present}, wage ${updated.wagePaise ?? 'pending'}, additions ${updated.additionsPaise}';
  return _copy(next, edits: [...job.edits, AgriEdit(at: at, reason: reason.trim(), before: '$key $workerId: $before', after: '$key $workerId: $after')]);
}

/// Closes the job on the day the work actually ended. The end date cannot be before the start or in the future.
Job closeJob(Job job, {required DateTime endDate, required DateTime today}) {
  if (job.closed) throw StateError('This job is already closed.');
  final end = dayOnly(endDate);
  if (end.isAfter(dayOnly(today))) throw ArgumentError('The end date cannot be in the future.');
  if (job.actualStart != null && end.isBefore(job.actualStart!)) throw ArgumentError('The end date cannot be before the start date.');
  return _copy(job, closed: true, actualEnd: end);
}

/// Reopens a closed job for corrections. Needs a reason, which is kept in the history.
Job reopenJob(Job job, {required String reason, required DateTime at}) {
  if (!job.closed) throw StateError('This job is already open.');
  final why = checkEditReason(reason);
  if (why != null) throw ArgumentError(why);
  return _copy(job, closed: false, edits: [...job.edits, AgriEdit(at: at, reason: reason.trim(), before: 'closed', after: 'reopened')]);
}

Job _copy(
  Job j, {
  List<String>? workerIds,
  Map<String, Map<String, Attendance>>? days,
  DateTime? actualStart,
  DateTime? actualEnd,
  bool? closed,
  List<AgriEdit>? edits,
}) =>
    Job(
      id: j.id,
      title: j.title,
      plannedStart: j.plannedStart,
      expectedDays: j.expectedDays,
      commissionPaise: j.commissionPaise,
      actualStart: actualStart ?? j.actualStart,
      actualEnd: actualEnd ?? j.actualEnd,
      closed: closed ?? j.closed,
      workerIds: workerIds ?? j.workerIds,
      days: days ?? j.days,
      edits: edits ?? j.edits,
    );

/// Money for the job: the wages entered (confirmed), the commission, and what is still pending.
({int confirmedPaise, int commissionPaise, int totalPaise, int pendingWages}) jobSettlement(Job job) {
  final commission = job.commissionPaise ?? 0;
  return (
    confirmedPaise: job.confirmedPaise,
    commissionPaise: commission,
    totalPaise: job.confirmedPaise + commission,
    pendingWages: job.pendingWageCount,
  );
}
