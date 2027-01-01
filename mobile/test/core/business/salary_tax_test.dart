import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/staff.dart';
import 'package:monova_app/core/business/salary_tax.dart';

void main() {
  test('new regime exemption, marginal relief, cess and unsupported cases', () {
    int tax(int rupees) =>
        SalaryTax.calculate(rupees * 100, old: false, year: 2026);
    expect(tax(1275000), 0);
    expect(tax(1276000), 104000);
    expect(tax(1675000), 12480000);
    expect(tax(2475000), 31200000);
    expect(() => tax(5075010), throwsArgumentError);
    expect(
      () => SalaryTax.calculate(100000, old: false, year: 2027),
      throwsArgumentError,
    );
  });
  test('old regime resident below sixty, standard and declared deductions', () {
    expect(
      SalaryTax.calculate(70000000, old: true, year: 2026, relief: 15000000),
      0,
    );
    expect(SalaryTax.calculate(105000000, old: true, year: 2026), 11700000);
  });
  test('state salary thresholds and February', () {
    int pt(String code, int rupees, [int m = 2]) =>
        SalaryTax.profession(code, rupees * 100, DateTime(2027, m));
    expect(pt('ka', 24999), 0);
    expect(pt('ka', 25000), 30000);
    expect(pt('ka', 25000, 1), 20000);
    expect(pt('mhWomen', 25000), 0);
    expect(pt('mhWomen', 25001), 30000);
    expect(pt('mhMen', 7500), 0);
    expect(pt('mhMen', 10000), 17500);
    expect(pt('mhMen', 10001, 1), 20000);
    expect(pt('ap', 15000), 0);
    expect(pt('ap', 20000), 15000);
    expect(pt('gj', 12000), 0);
    expect(pt('gj', 12001), 20000);
  });
  test(
    'YTD TDS is counted once, March clears balance, April needs renewal',
    () {
      final jan = DateTime(2027, 1);
      final p = PayMonth({'base': 2500000, 'rate': 0}, jan);
      final configured = p.configure({
        'tax': {'year': 2026, 'annual': 1000100, 'outside': 100000},
      }, {});
      final paid = PayMonth(configured, jan).change({}, settle: true);
      final feb = PayMonth(paid, DateTime(2027, 2));
      expect(feb.withheld, 400000);
      final mar = PayMonth(feb.change({}, settle: true), DateTime(2027, 3));
      expect(mar.withheld + mar.lines['TDS']!, 1000100);
      expect(PayMonth(paid, jan).withheld, 100000);
      final april = PayMonth(paid, DateTime(2027, 4));
      expect(april.needsReview, isTrue);
      expect(() => april.change({}, settle: true), throwsStateError);
      expect(SalaryTax.installment(10000, 20000, 2), 0);
    },
  );
  test(
    'employer costs are separate, frozen and absent from employee summary',
    () {
      final d = DateTime(2027, 1);
      final p = PayMonth({'base': 2000000, 'rate': 0}, d);
      final configured = p.configure({
        'companyPf': '12',
        'insurance': 'yes',
        'companyEsi': 'yes',
      }, {});
      final pay = PayMonth(configured, d);
      expect(pay.companyTotal, 252500);
      expect(pay.net, p.net);
      final settled = pay.change({}, settle: true);
      expect(PayMonth({...settled, 'base': 0}, d).companyTotal, 252500);
      expect(employeeSummary(settled).toString(), isNot(contains('EDLI')));
    },
  );
}
