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

enum DeductionMethod { none, perBag, per100Kg, manual, overLimit }

String deductionLabel(DeductionMethod m) => switch (m) {
      DeductionMethod.none => 'No deduction',
      DeductionMethod.perBag => 'Per bag (empty bag weight)',
      DeductionMethod.per100Kg => 'Per 100 kg of gross',
      DeductionMethod.manual => 'Manual total',
      DeductionMethod.overLimit => 'Bags heavier than a limit',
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
    this.limitKg = 0,
    this.cutKg = 0,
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

  /// Used by [DeductionMethod.overLimit]: a bag heavier than this many kg loses [cutKg].
  final double limitKg;

  /// Kilograms cut from every bag heavier than [limitKg].
  final double cutKg;
}

/// The deduction in kg for this setting on this gross weight. Only the chosen method is applied.
/// [bagWeights] is needed only for [DeductionMethod.overLimit], where each bag above the limit loses the cut.
double deductionKg(DeductionSetting s, double grossKg, {List<double?> bagWeights = const []}) => switch (s.method) {
      DeductionMethod.none => 0,
      DeductionMethod.perBag => s.bagWeights.isNotEmpty ? s.bagWeights.fold<double>(0, (a, b) => a + b) : s.bags * s.bagWeightKg,
      DeductionMethod.per100Kg => grossKg * s.kgPer100 / 100,
      DeductionMethod.manual => s.manualKg,
      DeductionMethod.overLimit => s.limitKg <= 0 || s.cutKg <= 0 ? 0 : bagWeights.where((w) => w != null && w > s.limitKg).length * s.cutKg,
    };

/// The first problem with this setting for this gross weight, or null when it is usable.
String? checkDeduction(DeductionSetting s, double grossKg, {List<double?> bagWeights = const []}) {
  if (grossKg <= 0) return 'Gross weight must be more than 0 kg.';
  if (s.bags < 0 || s.bagWeightKg < 0 || s.kgPer100 < 0 || s.manualKg < 0 || s.limitKg < 0 || s.cutKg < 0) return 'Deduction values cannot be negative.';
  if (s.bagWeights.any((w) => w < 0)) return 'A bag weight cannot be negative.';
  if (s.method == DeductionMethod.perBag && s.bagWeights.isEmpty && s.bags == 0 && s.bagWeightKg == 0) {
    return null; // an empty per-bag setting is simply no deduction yet
  }
  if (s.method == DeductionMethod.overLimit && (s.limitKg <= 0 || s.cutKg <= 0)) return 'Enter the bag weight limit and the kg to cut.';
  final d = deductionKg(s, grossKg, bagWeights: bagWeights);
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
  const Worker({required this.id, required this.name, this.defaultWagePaise, this.headcount = 1});
  final String id;
  final String name;

  /// Optional. Leave null and every day's wage is entered later, or per day.
  final int? defaultWagePaise;

  /// How many people this entry stands for, for example 3 for a family that always works together. Usually 1.
  final int headcount;
}

/// One worker (or one family, see [people]) on one day. A null [wagePaise] is Pending: never counted as zero.
class Attendance {
  const Attendance({this.present = true, this.wagePaise, this.additionsPaise = 0, this.people = 1, this.dayFraction = 1});
  final bool present;

  /// Wage for ONE person for a full day, in paise.
  final int? wagePaise;

  /// Extra payments for the day, such as an allowance. Counted only when the day's wage is entered.
  final int additionsPaise;

  /// How many people this line stands for. A family of three working is 3, and the wage is paid for each.
  final int people;

  /// 1 for a full day, 0.5 for a half day. Anything between 0 and 1 works for a part day.
  final double dayFraction;

  bool get wagePending => present && wagePaise == null;
  int get payablePaise => present && wagePaise != null ? (wagePaise! * people * dayFraction).round() + additionsPaise : 0;
}

/// Sets the team on a job to exactly these workers: the people who usually work on this field.
/// Removing someone here does not delete their past attendance.
Job setJobTeam(Job job, List<String> workerIds) {
  if (job.closed) throw StateError('This job is closed. Reopen it to change the team.');
  return _copy(job, workerIds: workerIds.toSet().toList());
}

/// Money paid to one person on a labour job (wages or commission), kept with its date.
class Payout {
  const Payout({required this.id, required this.workerId, required this.paise, required this.date, this.note = ''});
  final String id;
  final String workerId;
  final int paise;
  final DateTime date;
  final String note;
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
    this.leaderId,
    this.leaderPercent = 0,
    this.leaderPerPersonPaise = 0,
    this.payouts = const [],
  });

  /// Payments made to people on this job. The bill closes only when nothing is owed.
  final List<Payout> payouts;

  final String id;
  final String title;

  /// The team leader (mestri) on this job, who earns commission. Null or empty when there is no leader.
  final String? leaderId;

  /// Commission as a percent of the other people's wages.
  final double leaderPercent;

  /// Commission as a fixed amount per person per full day, in paise.
  final int leaderPerPersonPaise;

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

  /// Money for the team: wages entered, people and days, and the leader's commission. Leader's own wage is not in the commission.
  ({int days, double personDays, int wagesPaise, int commissionPaise}) get teamSummary {
    var personDays = 0.0;
    var wages = 0;
    for (final day in days.values) {
      for (final e in day.entries) {
        if (e.key == leaderId || !e.value.present) continue;
        personDays += e.value.people * e.value.dayFraction;
        wages += e.value.payablePaise;
      }
    }
    return (days: actualDays, personDays: personDays, wagesPaise: wages, commissionPaise: leaderCommissionTotal);
  }

  /// The leader's commission for one day (yyyy-MM-dd). Each person who came earns it, as a percent of their wage and/or a fixed amount per person-day.
  int leaderCommissionForDay(String dayKey) {
    final day = days[dayKey];
    if (day == null) return 0;
    var total = 0;
    for (final e in day.entries) {
      if (e.key == leaderId || !e.value.present) continue;
      final units = e.value.people * e.value.dayFraction;
      final wage = e.value.wagePaise;
      if (wage != null) total += (wage * units * leaderPercent / 100).round();
      total += (leaderPerPersonPaise * units).round();
    }
    return total;
  }

  /// The leader's commission over all days of this job.
  int get leaderCommissionTotal => days.keys.fold(0, (sum, k) => sum + leaderCommissionForDay(k));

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
  int people = 1,
  double dayFraction = 1,
}) {
  if (job.closed) throw StateError('This job is closed. Reopen it to record attendance.');
  final d = dayOnly(date);
  if (d.isAfter(dayOnly(today))) throw ArgumentError('Attendance cannot be recorded for a future date.');
  if (!job.workerIds.contains(workerId)) throw ArgumentError('Add this worker to the job first.');
  if (wagePaise != null && wagePaise < 0) throw ArgumentError('A wage cannot be negative.');
  if (additionsPaise < 0) throw ArgumentError('Additional payments cannot be negative.');
  if (people < 1) throw ArgumentError('The number of people must be at least 1.');
  if (dayFraction <= 0 || dayFraction > 1) throw ArgumentError('A day must be more than 0 and at most a full day.');
  final key = dayKey(d);
  final day = Map<String, Attendance>.from(job.days[key] ?? const {});
  day[workerId] = Attendance(present: present, wagePaise: wagePaise, additionsPaise: additionsPaise, people: people, dayFraction: dayFraction);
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
    people: current.people,
    dayFraction: current.dayFraction,
  );
  final next = recordAttendance(
    job,
    date: date,
    workerId: workerId,
    today: today,
    present: updated.present,
    wagePaise: updated.wagePaise,
    additionsPaise: updated.additionsPaise,
    people: updated.people,
    dayFraction: updated.dayFraction,
  );
  final before = 'present ${current.present}, wage ${current.wagePaise ?? 'pending'}, additions ${current.additionsPaise}';
  final after = 'present ${updated.present}, wage ${updated.wagePaise ?? 'pending'}, additions ${updated.additionsPaise}';
  return _copy(next, edits: [...job.edits, AgriEdit(at: at, reason: reason.trim(), before: '$key $workerId: $before', after: '$key $workerId: $after')]);
}

/// Replaces one person's attendance on one day with [next]. Needs a reason, which is kept in the job's history.
/// Unlike [editAttendance], this can also clear a wage back to Pending.
Job correctAttendance(
  Job job, {
  required DateTime date,
  required String workerId,
  required DateTime today,
  required String reason,
  required DateTime at,
  required Attendance next,
}) {
  if (job.closed) throw StateError('This job is closed. Reopen it to change a day.');
  final why = checkEditReason(reason);
  if (why != null) throw ArgumentError(why);
  if (next.dayFraction <= 0 || next.dayFraction > 1) throw ArgumentError('A day must be more than 0 and at most a full day.');
  if (next.people < 1) throw ArgumentError('The number of people must be at least 1.');
  final d = dayOnly(date);
  if (d.isAfter(dayOnly(today))) throw ArgumentError('Attendance cannot be changed for a future date.');
  final key = dayKey(d);
  final current = job.days[key]?[workerId];
  if (current == null) throw ArgumentError('No attendance is recorded for this person on this day.');
  final day = Map<String, Attendance>.from(job.days[key]!);
  day[workerId] = next;
  return _copy(
    job,
    days: {...job.days, key: day},
    edits: [...job.edits, AgriEdit(at: at, reason: reason.trim(), before: '$key $workerId: ${_describeAttendance(current)}', after: '$key $workerId: ${_describeAttendance(next)}')],
  );
}

/// Deletes one person's attendance on one day. Needs a reason, which is kept in the job's history.
Job removeAttendance(Job job, {required DateTime date, required String workerId, required String reason, required DateTime at}) {
  if (job.closed) throw StateError('This job is closed. Reopen it to delete a day.');
  final why = checkEditReason(reason);
  if (why != null) throw ArgumentError(why);
  final key = dayKey(dayOnly(date));
  final current = job.days[key]?[workerId];
  if (current == null) throw ArgumentError('No attendance is recorded for this person on this day.');
  final day = Map<String, Attendance>.from(job.days[key]!)..remove(workerId);
  final days = Map<String, Map<String, Attendance>>.from(job.days);
  if (day.isEmpty) {
    days.remove(key);
  } else {
    days[key] = day;
  }
  return _copy(
    job,
    days: days,
    edits: [...job.edits, AgriEdit(at: at, reason: reason.trim(), before: '$key $workerId: ${_describeAttendance(current)}', after: 'deleted')],
  );
}

String _describeAttendance(Attendance a) => a.present
    ? 'came, ${a.people} people, ${a.dayFraction == 1 ? 'full day' : '${a.dayFraction} day'}, wage ${a.wagePaise ?? 'pending'}, additions ${a.additionsPaise}'
    : 'absent';

/// Closes the job on the day the work actually ended. The end date cannot be before the start or in the future.
Job closeJob(Job job, {required DateTime endDate, required DateTime today}) {
  if (job.closed) throw StateError('This job is already closed.');
  final end = dayOnly(endDate);
  if (end.isAfter(dayOnly(today))) throw ArgumentError('The end date cannot be in the future.');
  if (job.actualStart != null && end.isBefore(job.actualStart!)) throw ArgumentError('The end date cannot be before the start date.');
  if (job.pendingWageCount > 0) throw ArgumentError('${job.pendingWageCount} wage${job.pendingWageCount == 1 ? ' is' : 's are'} still pending. Enter ${job.pendingWageCount == 1 ? 'it' : 'them'} before closing the bill.');
  final owed = amountStillOwed(job);
  if (owed > 0) throw ArgumentError('Rs. ${(owed / 100).toStringAsFixed(2)} is still owed. Pay it before closing the bill.');
  return _copy(job, closed: true, actualEnd: end);
}

/// What one person has earned on this job: their wages, plus the leader's commission if they are the leader.
int earnedByWorker(Job job, String workerId) => job.confirmedFor(workerId) + (workerId == job.leaderId ? job.leaderCommissionTotal : 0);

/// What has been paid to one person on this job.
int paidToWorker(Job job, String workerId) => job.payouts.where((p) => p.workerId == workerId).fold(0, (s, p) => s + p.paise);

/// What is still owed to one person on this job (earned minus paid). Pending wages are not counted until they are entered.
int balanceForWorker(Job job, String workerId) => earnedByWorker(job, workerId) - paidToWorker(job, workerId);

/// Everyone on the job (the team, and anyone with a recorded day) who is still owed money.
int amountStillOwed(Job job) {
  final ids = {...job.workerIds, for (final day in job.days.values) ...day.keys, if (job.leaderId != null && job.leaderId!.isNotEmpty) job.leaderId!};
  var total = 0;
  for (final id in ids) {
    final b = balanceForWorker(job, id);
    if (b > 0) total += b;
  }
  return total;
}

/// Records a payment to one person. Refused when more than is owed is paid, on a closed bill, or for someone with no work here.
Job addPayout(Job job, {required String workerId, required int paise, required DateTime date, required DateTime today, String note = ''}) {
  if (job.closed) throw StateError('This bill is closed. Reopen it to pay.');
  if (paise <= 0) throw ArgumentError('The payment must be more than zero.');
  if (dayOnly(date).isAfter(dayOnly(today))) throw ArgumentError('The payment date cannot be in the future.');
  final worked = job.workerIds.contains(workerId) || job.days.values.any((d) => d.containsKey(workerId));
  if (!worked) throw ArgumentError('This person has no work on this bill.');
  final owed = balanceForWorker(job, workerId);
  if (paise > owed) throw ArgumentError('The payment is more than the Rs. ${(owed / 100).toStringAsFixed(2)} still owed to them.');
  final payout = Payout(id: '${DateTime.now().microsecondsSinceEpoch}-$workerId', workerId: workerId, paise: paise, date: dayOnly(date), note: note.trim());
  return _copy(job, payouts: [...job.payouts, payout]);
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
  String? leaderId,
  double? leaderPercent,
  int? leaderPerPersonPaise,
  List<Payout>? payouts,
}) =>
    Job(
      payouts: payouts ?? j.payouts,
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
      leaderId: leaderId ?? j.leaderId,
      leaderPercent: leaderPercent ?? j.leaderPercent,
      leaderPerPersonPaise: leaderPerPersonPaise ?? j.leaderPerPersonPaise,
    );

/// Sets the team leader (mestri) and how the commission is worked out. The leader must be on the team.
/// Setting the leader to null removes the commission.
Job setJobLeader(Job job, {String? leaderId, double percent = 0, int perPersonPaise = 0}) {
  if (job.closed) throw StateError('This job is closed. Reopen it to change the leader.');
  if (percent < 0 || percent > 100) throw ArgumentError('The commission percent must be between 0 and 100.');
  if (perPersonPaise < 0) throw ArgumentError('The commission per person cannot be negative.');
  if (leaderId != null && !job.workerIds.contains(leaderId)) throw ArgumentError('The leader must be on the team first.');
  if (leaderId == null) return _copy(job, leaderId: '', leaderPercent: 0, leaderPerPersonPaise: 0);
  return _copy(job, leaderId: leaderId, leaderPercent: percent, leaderPerPersonPaise: perPersonPaise);
}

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
