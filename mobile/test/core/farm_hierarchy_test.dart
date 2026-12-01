import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_model.dart';
import 'package:monova_app/core/agri/farm_hierarchy.dart';

Lot weighedLot({String id = 'lot1', int bags = 3, List<double> weights = const [50, 51, 49.5], DeductionSetting deduction = const DeductionSetting()}) {
  var l = newLot(id: id, lotNumber: 'L-$id', lotDate: DateTime(2026, 11, 20), bagCount: bags);
  for (var i = 0; i < weights.length; i++) {
    l = setBagWeight(l, i + 1, weights[i]);
  }
  return setLotDeduction(l, deduction, reason: 'Starting deduction for this lot', at: DateTime(2026, 11, 20));
}

void main() {
  group('Part A: customers and fields', () {
    test('a customer needs a name', () {
      expect(checkCustomer(const Customer(id: 'c1', name: '  ')), isNotNull);
      expect(checkCustomer(const Customer(id: 'c1', name: 'Ramesh')), isNull);
    });

    test('a mobile number must look like a phone number when given', () {
      expect(checkCustomer(const Customer(id: 'c1', name: 'Ramesh', mobile: '12ab')), isNotNull);
      expect(checkCustomer(const Customer(id: 'c1', name: 'Ramesh', mobile: '+91 98480 12345')), isNull);
    });

    test('a customer can be made inactive without losing details', () {
      final c = const Customer(id: 'c1', name: 'Ramesh', village: 'Kothapalli').copy(active: false);
      expect(c.active, isFalse);
      expect(c.village, 'Kothapalli');
    });
  });

  group('Part B: crop periods', () {
    test('the end and harvest dates cannot be before the start', () {
      expect(checkPeriodDates(start: DateTime(2026, 10, 1), end: DateTime(2026, 9, 30)), isNotNull);
      expect(checkPeriodDates(start: DateTime(2026, 10, 1), harvest: DateTime(2026, 9, 1)), isNotNull);
      expect(checkPeriodDates(start: DateTime(2026, 10, 1), end: DateTime(2026, 12, 1), harvest: DateTime(2026, 11, 15)), isNull);
    });

    test('lot numbers are unique inside one crop period', () {
      final period = CropPeriod(id: 'p1', customerId: 'c1', fieldId: 'f1', crop: 'Paddy', startDate: DateTime(2026, 10, 1), lots: [weighedLot()]);
      expect(checkLotNumber(period, 'L-lot1'), isNotNull, reason: 'same number, different case');
      expect(checkLotNumber(period, 'L-lot2'), isNull);
    });
  });

  group('Part B: individual bag weight register', () {
    test('a lot of 100 bags starts with 100 empty weights to be entered one by one', () {
      final l = newLot(id: 'l', lotNumber: '1', lotDate: DateTime(2026, 11, 1), bagCount: 100);
      expect(l.bagWeights, hasLength(100));
      expect(l.weightsComplete, isFalse);
      expect(l.grossKg, isNull, reason: 'gross is not guessed while bags are missing');
    });

    test('a single bag weight is entered by bag number', () {
      final l = setBagWeight(newLot(id: 'l', lotNumber: '1', lotDate: DateTime(2026, 11, 1), bagCount: 3), 2, 51.5);
      expect(l.bagWeights, [null, 51.5, null]);
    });

    test('a bag number outside the lot or a zero weight is refused', () {
      final l = newLot(id: 'l', lotNumber: '1', lotDate: DateTime(2026, 11, 1), bagCount: 3);
      expect(() => setBagWeight(l, 4, 50), throwsArgumentError);
      expect(() => setBagWeight(l, 1, 0), throwsArgumentError);
    });

    test('pasting a list fills the bags in order and reports the bad entries', () {
      final l = newLot(id: 'l', lotNumber: '1', lotDate: DateTime(2026, 11, 1), bagCount: 3);
      final r = pasteBagWeights(l, '50, abc, 49.5, 48');
      expect(r.lot.bagWeights, [50, null, 49.5]);
      expect(r.problems.any((p) => p.contains('"abc"')), isTrue);
      expect(r.problems.any((p) => p.contains('4 weights')), isTrue, reason: 'too many weights is reported');
    });

    test('the gross weight is the sum of the bags once every bag is weighed', () {
      final l = weighedLot();
      expect(l.weightsComplete, isTrue);
      expect(l.grossKg, closeTo(150.5, 0.0001));
    });

    test('lots keep their own bags: changing one lot never changes another', () {
      final a = weighedLot(id: 'a');
      final b = setBagWeight(weighedLot(id: 'b'), 1, 99);
      expect(a.grossKg, closeTo(150.5, 0.0001));
      expect(b.grossKg, closeTo(199.5, 0.0001));
    });
  });

  group('Part B: deduction, rate and settlement', () {
    test('a per-bag tare reduces the net weight of the weighed lot', () {
      final l = weighedLot(deduction: const DeductionSetting(method: DeductionMethod.perBag, bags: 3, bagWeightKg: 0.5));
      expect(l.deductionTotalKg, closeTo(1.5, 0.0001));
      expect(l.netKg, closeTo(149, 0.0001));
    });

    test('a deduction larger than the gross is refused on a weighed lot', () {
      final l = weighedLot();
      expect(() => setLotDeduction(l, const DeductionSetting(method: DeductionMethod.manual, manualKg: 900), reason: 'Mistyped total', at: DateTime(2026, 11, 21)), throwsArgumentError);
    });

    test('the status moves from weights to rate to due to partly paid to settled', () {
      var l = newLot(id: 'l', lotNumber: '1', lotDate: DateTime(2026, 11, 1), bagCount: 2);
      expect(l.status, LotStatus.weightsIncomplete);
      l = setBagWeight(setBagWeight(l, 1, 50), 2, 50);
      expect(l.status, LotStatus.ratePending);
      l = setLotRate(l, 2000);
      expect(l.valuePaise, 100 * 2000);
      expect(l.status, LotStatus.due);
      l = addLotPayment(l, LotAmount(paise: 50000, date: DateTime(2026, 11, 25)));
      expect(l.status, LotStatus.partlyPaid);
      expect(l.balancePaise, 150000);
      l = addLotPayment(l, LotAmount(paise: 150000, date: DateTime(2026, 11, 26)));
      expect(l.status, LotStatus.settled);
      expect(l.balancePaise, 0);
    });

    test('expenses reduce the balance, and a payment larger than what is owed is refused', () {
      var l = setLotRate(weighedLot(), 1000);
      l = addLotExpense(l, LotAmount(paise: 20000, date: DateTime(2026, 11, 21), label: 'Transport'));
      expect(l.valuePaise, 150500);
      expect(l.balancePaise, 130500);
      expect(() => addLotPayment(l, LotAmount(paise: 130501, date: DateTime(2026, 11, 22))), throwsArgumentError);
    });

    test('a lot with weights missing never shows a value or a balance', () {
      final l = setLotRate(setBagWeight(newLot(id: 'l', lotNumber: '1', lotDate: DateTime(2026, 11, 1), bagCount: 2), 1, 50), 2000);
      expect(l.valuePaise, isNull);
      expect(l.balancePaise, isNull);
    });

    test('a deduction change keeps a history entry with a real reason', () {
      final l = weighedLot();
      expect(() => setLotDeduction(l, const DeductionSetting(), reason: 'fix', at: DateTime(2026, 11, 21)), throwsArgumentError);
      final edited = setLotDeduction(l, const DeductionSetting(method: DeductionMethod.manual, manualKg: 5), reason: 'Weighbridge slip corrected', at: DateTime(2026, 11, 21));
      expect(edited.edits.last.after, contains('Manual'));
    });
  });

  group('customer totals across fields and periods', () {
    test('totals add up over every field, and incomplete lots are counted', () {
      final paid = addLotPayment(setLotRate(weighedLot(id: 'a'), 1000), LotAmount(paise: 10000, date: DateTime(2026, 11, 22)));
      final incomplete = newLot(id: 'b', lotNumber: 'B', lotDate: DateTime(2026, 11, 2), bagCount: 4);
      final periods = [
        CropPeriod(id: 'p1', customerId: 'c1', fieldId: 'f1', crop: 'Paddy', startDate: DateTime(2026, 10, 1), lots: [paid]),
        CropPeriod(id: 'p2', customerId: 'c1', fieldId: 'f2', crop: 'Paddy', startDate: DateTime(2026, 10, 1), lots: [incomplete]),
      ];
      final t = customerTotals(periods);
      expect(t.lots, 2);
      expect(t.incompleteLots, 1);
      expect(t.paidPaise, 10000);
      expect(t.valuePaise, 150500);
      expect(t.duePaise, 140500);
    });
  });
}
