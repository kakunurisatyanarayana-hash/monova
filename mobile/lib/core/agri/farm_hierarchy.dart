import '../i18n.dart';
import 'agri_model.dart';

/// The farm hierarchy:  Customer -> Field -> Crop/Harvest period -> Lots -> individual bags -> settlement.
/// Every record belongs to exactly one parent, and a lot's bags are never shared with another lot.
/// Pure Dart. Money is whole paise; weights are kg.

// ---------------------------------------------------------------- Part A: customers and fields

class Customer {
  const Customer({required this.id, required this.name, this.mobile = '', this.village = '', this.notes = '', this.active = true});
  final String id;
  final String name;
  final String mobile;
  final String village;
  final String notes;
  final bool active;

  Customer copy({String? name, String? mobile, String? village, String? notes, bool? active}) => Customer(
        id: id,
        name: name ?? this.name,
        mobile: mobile ?? this.mobile,
        village: village ?? this.village,
        notes: notes ?? this.notes,
        active: active ?? this.active,
      );
}

/// A farm, plot or business location that belongs to one customer.
class Field {
  const Field({required this.id, required this.customerId, required this.name, this.location = '', this.village = '', this.areaAcres, this.notes = '', this.active = true});
  final String id;
  final String customerId;
  final String name;
  final String location;
  final String village;
  final double? areaAcres;
  final String notes;
  final bool active;
}

/// Returns a problem with the customer's details, or null when they can be saved.
String? checkCustomer(Customer c) {
  if (c.name.trim().isEmpty) return tr('agri_enter_customer_name');
  if (c.mobile.trim().isNotEmpty && !RegExp(r'^[0-9+ ]{10,15}$').hasMatch(c.mobile.trim())) return tr('agri_mobile_invalid');
  return null;
}

// ---------------------------------------------------------------- Part B: crop periods, lots, bags, settlement

/// One crop activity on one field: for example "Paddy harvesting, Kharif 2026". The dates can be edited.
class CropPeriod {
  const CropPeriod({
    required this.id,
    required this.customerId,
    required this.fieldId,
    required this.crop,
    required this.startDate,
    this.endDate,
    this.harvestDate,
    this.variety = '',
    this.notes = '',
    this.lots = const [],
  });

  final String id;
  final String customerId;
  final String fieldId;
  final String crop;
  final DateTime startDate;
  final DateTime? endDate;
  final DateTime? harvestDate;
  final String variety;
  final String notes;
  final List<Lot> lots;
}

/// One lot: a group of bags taken to market together. Its bag weights are its own, never shared with another lot.
class Lot {
  const Lot({
    required this.id,
    required this.lotNumber,
    required this.lotDate,
    required this.bagCount,
    this.bagWeights = const [],
    this.deduction = const DeductionSetting(),
    this.ratePerKgPaise,
    this.expenses = const [],
    this.payments = const [],
    this.edits = const [],
  });

  final String id;

  /// Unique within its crop period.
  final String lotNumber;
  final DateTime lotDate;
  final int bagCount;

  /// One entry per bag, in order. Null means that bag's weight is not entered yet.
  final List<double?> bagWeights;
  final DeductionSetting deduction;
  final int? ratePerKgPaise;
  final List<LotAmount> expenses;
  final List<LotAmount> payments;
  final List<AgriEdit> edits;

  bool get weightsComplete => bagWeights.length == bagCount && bagWeights.every((w) => w != null);

  /// Sum of the entered bag weights. Null until every bag is weighed.
  double? get grossKg => weightsComplete ? bagWeights.fold<double>(0, (a, w) => a + w!) : null;

  double? get deductionTotalKg => grossKg == null ? null : deductionKg(deduction, grossKg!, bagWeights: bagWeights);
  double? get netKg => grossKg == null ? null : grossKg! - deductionTotalKg!;

  int? get valuePaise => netKg == null || ratePerKgPaise == null ? null : (netKg! * ratePerKgPaise!).round();
  int get expensesPaise => expenses.fold(0, (s, e) => s + e.paise);
  int get paidPaise => payments.fold(0, (s, p) => s + p.paise);

  /// What is still owed to the customer after the value, expenses and payments. Null while the value is pending.
  int? get balancePaise => valuePaise == null ? null : valuePaise! - expensesPaise - paidPaise;

  LotStatus get status {
    if (!weightsComplete) return LotStatus.weightsIncomplete;
    if (valuePaise == null) return LotStatus.ratePending;
    if (balancePaise! <= 0) return LotStatus.settled;
    return paidPaise > 0 ? LotStatus.partlyPaid : LotStatus.due;
  }
}

enum LotStatus { weightsIncomplete, ratePending, due, partlyPaid, settled }

/// The lot status in the current language, for screens.
String lotStatusLabel(LotStatus s) => tr(switch (s) {
      LotStatus.weightsIncomplete => 'agri_status_weights_incomplete',
      LotStatus.ratePending => 'agri_status_rate_pending',
      LotStatus.due => 'agri_status_due',
      LotStatus.partlyPaid => 'agri_status_partly_paid',
      LotStatus.settled => 'agri_status_settled',
    });

/// An expense or a payment on a lot: amount in paise, a date, and a short label.
class LotAmount {
  const LotAmount({required this.paise, required this.date, this.label = ''});
  final int paise;
  final DateTime date;
  final String label;
}


// ---------------------------------------------------------------- rules

/// The crop period's dates must make sense: the end is not before the start, and the harvest is not before the start.
String? checkPeriodDates({required DateTime start, DateTime? end, DateTime? harvest}) {
  if (end != null && end.isBefore(start)) return tr('agri_end_before_start');
  if (harvest != null && harvest.isBefore(start)) return tr('agri_harvest_before_start');
  return null;
}

/// Lot numbers must be unique inside one crop period.
String? checkLotNumber(CropPeriod period, String lotNumber) {
  if (lotNumber.trim().isEmpty) return tr('agri_enter_lot_number');
  if (period.lots.any((l) => l.lotNumber.trim().toLowerCase() == lotNumber.trim().toLowerCase())) {
    return trf('agri_lot_exists', {'number': lotNumber});
  }
  return null;
}

/// Creates a new lot with empty bag weights ready to be entered one by one.
Lot newLot({required String id, required String lotNumber, required DateTime lotDate, required int bagCount}) {
  if (bagCount <= 0) throw ArgumentError(tr('agri_lot_needs_bag'));
  return Lot(id: id, lotNumber: lotNumber.trim(), lotDate: lotDate, bagCount: bagCount, bagWeights: List<double?>.filled(bagCount, null));
}

/// Enters the weight of one bag. Bags are numbered from 1. Weights must be positive.
Lot setBagWeight(Lot lot, int bagNumber, double kg) {
  if (bagNumber < 1 || bagNumber > lot.bagCount) throw ArgumentError(trf('agri_no_bag', {'number': bagNumber}));
  if (kg <= 0) throw ArgumentError(tr('agri_bag_weight_positive'));
  final weights = List<double?>.from(lot.bagWeights);
  while (weights.length < lot.bagCount) {
    weights.add(null);
  }
  weights[bagNumber - 1] = kg;
  return _lotCopy(lot, bagWeights: weights);
}

/// Enters many bag weights at once from a pasted list such as "52.5, 51, 49.8 ..." (one weight per bag, in order).
/// Returns the lot and a list of problems, so nothing is entered silently.
({Lot lot, List<String> problems}) pasteBagWeights(Lot lot, String text) {
  final parts = text.split(RegExp(r'[\s,;]+')).where((s) => s.trim().isNotEmpty).toList();
  final problems = <String>[];
  final weights = List<double?>.from(lot.bagWeights);
  while (weights.length < lot.bagCount) {
    weights.add(null);
  }
  if (parts.length > lot.bagCount) {
    problems.add(trf('agri_paste_too_many', {'pasted': parts.length, 'bags': lot.bagCount}));
  }
  for (var i = 0; i < parts.length && i < lot.bagCount; i++) {
    final v = double.tryParse(parts[i]);
    if (v == null || v <= 0) {
      problems.add(trf('agri_paste_not_weight', {'bag': i + 1, 'value': parts[i]}));
    } else {
      weights[i] = v;
    }
  }
  return (lot: _lotCopy(lot, bagWeights: weights), problems: problems);
}

/// Changes the lot's deduction. The rule is checked against the gross weight once every bag is weighed.
Lot setLotDeduction(Lot lot, DeductionSetting deduction, {required String reason, required DateTime at}) {
  final why = checkEditReason(reason);
  if (why != null) throw ArgumentError(why);
  if (lot.grossKg != null) {
    final problem = checkDeduction(deduction, lot.grossKg!, bagWeights: lot.bagWeights);
    if (problem != null) throw ArgumentError(problem);
  }
  final before = deductionLabelEnglish(lot.deduction.method);
  final after = deductionLabelEnglish(deduction.method);
  return _lotCopy(lot, deduction: deduction, edits: [...lot.edits, AgriEdit(at: at, reason: reason.trim(), before: before, after: after)]);
}

/// Sets the price per kg of net weight. Needs a positive rate.
Lot setLotRate(Lot lot, int ratePerKgPaise) {
  if (ratePerKgPaise <= 0) throw ArgumentError(tr('agri_rate_positive'));
  return _lotCopy(lot, ratePerKgPaise: ratePerKgPaise);
}

Lot addLotExpense(Lot lot, LotAmount e) {
  if (e.paise <= 0) throw ArgumentError(tr('agri_expense_positive'));
  return _lotCopy(lot, expenses: [...lot.expenses, e]);
}

/// A payment cannot be more than what is still owed, so overpayments are refused.
Lot addLotPayment(Lot lot, LotAmount p) {
  if (p.paise <= 0) throw ArgumentError(tr('agri_payment_positive'));
  final owed = lot.balancePaise;
  if (owed != null && p.paise > owed) throw ArgumentError(trf('agri_payment_over_balance', {'amount': owed / 100}));
  return _lotCopy(lot, payments: [...lot.payments, p]);
}

/// Removes one lot from its crop period. Needs a reason, which is written into the period's notes so the deletion stays on record.
CropPeriod withoutLot(CropPeriod p, String lotId, {required String reason, required DateTime at}) {
  final why = checkEditReason(reason);
  if (why != null) throw ArgumentError(why);
  final lot = p.lots.where((l) => l.id == lotId).firstOrNull;
  if (lot == null) throw ArgumentError(tr('agri_lot_not_in_period'));
  final stamp = dayKey(dayOnly(at));
  final note = 'Lot ${lot.lotNumber} deleted on $stamp: ${reason.trim()}';
  return CropPeriod(
    id: p.id,
    customerId: p.customerId,
    fieldId: p.fieldId,
    crop: p.crop,
    variety: p.variety,
    startDate: p.startDate,
    endDate: p.endDate,
    harvestDate: p.harvestDate,
    notes: [p.notes, note].where((s) => s.isNotEmpty).join('\n'),
    lots: [for (final l in p.lots) if (l.id != lotId) l],
  );
}

/// Customer totals across all fields and crop periods.
({int lots, int valuePaise, int paidPaise, int duePaise, int incompleteLots}) customerTotals(List<CropPeriod> periods) {
  var lots = 0, value = 0, paid = 0, due = 0, incomplete = 0;
  for (final p in periods) {
    for (final l in p.lots) {
      lots++;
      paid += l.paidPaise;
      if (!l.weightsComplete) incomplete++;
      if (l.balancePaise != null && l.balancePaise! > 0) due += l.balancePaise!;
      if (l.valuePaise != null) value += l.valuePaise!;
    }
  }
  return (lots: lots, valuePaise: value, paidPaise: paid, duePaise: due, incompleteLots: incomplete);
}

Lot _lotCopy(
  Lot l, {
  List<double?>? bagWeights,
  DeductionSetting? deduction,
  int? ratePerKgPaise,
  List<LotAmount>? expenses,
  List<LotAmount>? payments,
  List<AgriEdit>? edits,
}) =>
    Lot(
      id: l.id,
      lotNumber: l.lotNumber,
      lotDate: l.lotDate,
      bagCount: l.bagCount,
      bagWeights: bagWeights ?? l.bagWeights,
      deduction: deduction ?? l.deduction,
      ratePerKgPaise: ratePerKgPaise ?? l.ratePerKgPaise,
      expenses: expenses ?? l.expenses,
      payments: payments ?? l.payments,
      edits: edits ?? l.edits,
    );
