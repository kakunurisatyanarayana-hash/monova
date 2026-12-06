import '../i18n.dart';
import 'agri_model.dart';
import 'farm_hierarchy.dart';
import 'farm_store_json.dart';

/// Everything the one-page harvest entry collects. Money in paise, weights in kg.
/// [bagWeights] has one entry per bag; null means that bag is not weighed yet.
class QuickEntry {
  const QuickEntry({
    required this.customerName,
    this.customerMobile = '',
    required this.fieldName,
    required this.crop,
    this.variety = '',
    required this.lotNumber,
    required this.lotDate,
    required this.bagWeights,
    this.ratePerKgPaise,
    this.paidPaise = 0,
    this.deduction = const DeductionSetting(),
  });

  final DeductionSetting deduction;
  final String customerName;
  final String customerMobile;
  final String fieldName;
  final String crop;
  final String variety;
  final String lotNumber;
  final DateTime lotDate;
  final List<double?> bagWeights;
  final int? ratePerKgPaise;
  final int paidPaise;

  int get bagCount => bagWeights.length;
}

/// Saves one harvest entry in one go. Returns null on success, or a short message for the user.
/// Nothing is written unless every check passes. Customers, fields and crop periods are created
/// the first time they are named, and matched by name after that (names are not case-sensitive).
Future<String?> saveQuickEntry(FarmStore store, QuickEntry e, {required String Function() newId}) async {
  final customerName = e.customerName.trim();
  final fieldName = e.fieldName.trim();
  final crop = e.crop.trim();
  if (customerName.isEmpty) return tr('agri_enter_customer_name');
  if (fieldName.isEmpty) return tr('agri_enter_field_name');
  if (crop.isEmpty) return tr('agri_choose_crop');
  if (e.bagCount <= 0) return tr('agri_enter_bag_count');
  if (e.lotNumber.trim().isEmpty) return tr('agri_quick_lot_number');
  if (e.paidPaise < 0) return tr('agri_payment_negative');

  final customers = [...await store.customers()];
  var customer = _findByName(customers, customerName, (c) => c.name);
  final newCustomer = customer == null;
  customer ??= Customer(id: newId(), name: customerName, mobile: e.customerMobile.trim());
  if (newCustomer) {
    final problem = checkCustomer(customer);
    if (problem != null) return problem;
  }

  final fields = [...await store.fields()];
  var field = _findByName(fields.where((f) => f.customerId == customer!.id).toList(), fieldName, (f) => f.name);
  final newField = field == null;
  field ??= Field(id: newId(), customerId: customer.id, name: fieldName);

  final periods = [...await store.periods()];
  var period = _findByName(periods.where((p) => p.fieldId == field!.id).toList(), crop, (p) => p.crop);
  final newPeriod = period == null;
  period ??= CropPeriod(id: newId(), customerId: customer.id, fieldId: field.id, crop: crop, variety: e.variety.trim(), startDate: e.lotDate);

  final lotProblem = checkLotNumber(period, e.lotNumber);
  if (lotProblem != null) return lotProblem;

  // Build the lot completely before anything is written.
  Lot lot;
  try {
    lot = newLot(id: newId(), lotNumber: e.lotNumber, lotDate: e.lotDate, bagCount: e.bagCount);
    for (var i = 0; i < e.bagWeights.length; i++) {
      final kg = e.bagWeights[i];
      if (kg != null) lot = setBagWeight(lot, i + 1, kg);
    }
    if (e.deduction.method != DeductionMethod.none) {
      lot = setLotDeduction(lot, e.deduction, reason: 'Set when the lot was entered', at: e.lotDate);
    }
    if (e.ratePerKgPaise != null) lot = setLotRate(lot, e.ratePerKgPaise!);
    if (e.paidPaise > 0) lot = addLotPayment(lot, LotAmount(paise: e.paidPaise, date: e.lotDate, label: 'Paid at harvest'));
  } on ArgumentError catch (err) {
    return '${err.message}';
  }

  final updatedPeriod = CropPeriod(
    id: period.id,
    customerId: period.customerId,
    fieldId: period.fieldId,
    crop: period.crop,
    variety: period.variety,
    startDate: period.startDate,
    endDate: period.endDate,
    harvestDate: period.harvestDate,
    notes: period.notes,
    lots: [...period.lots, lot],
  );
  final savedPeriods = newPeriod ? [...periods, updatedPeriod] : [for (final p in periods) p.id == period.id ? updatedPeriod : p];

  if (newCustomer) customers.add(customer);
  if (newField) fields.add(field);
  await store.saveCustomers(customers);
  await store.saveFields(fields);
  await store.savePeriods(savedPeriods);
  return null;
}

T? _findByName<T>(List<T> items, String name, String Function(T) nameOf) {
  final wanted = name.trim().toLowerCase();
  for (final item in items) {
    if (nameOf(item).trim().toLowerCase() == wanted) return item;
  }
  return null;
}
