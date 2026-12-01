import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/income_tax.dart';

/// Expected figures are worked out by hand from the published slabs (FY 2026-27, unchanged from FY 2025-26),
/// so these tests check the rules, not just the code's own answers.
void main() {
  group('new regime', () {
    test('salary of 12 lakh pays no tax (standard deduction, then the 87A rebate)', () {
      final r = newRegimeResult(const TaxInputs(salary: 1200000));
      expect(r.taxable, 1125000);
      expect(r.total, 0);
    });

    test('salary of 15 lakh: slab tax 93,750 plus 4% cess 3,750', () {
      final r = newRegimeResult(const TaxInputs(salary: 1500000));
      expect(r.taxable, 1425000);
      expect(r.breakdown.slabTax, 93750);
      expect(r.breakdown.cess, 3750);
      expect(r.total, 97500);
    });

    test('just above 12 lakh of taxable income, marginal relief caps the tax at the excess', () {
      final r = newRegimeResult(const TaxInputs(salary: 1285000));
      expect(r.taxable, 1210000);
      expect(r.breakdown.taxAfterRebate, 10000);
      expect(r.total, 10400);
    });

    test('employer NPS is limited to 14% of basic', () {
      final r = newRegimeResult(const TaxInputs(salary: 1500000, basic: 600000, employerNps: 200000));
      expect(r.deductions.firstWhere((d) => d.label.startsWith('Employer NPS')).amount, 84000);
    });
  });

  group('old regime', () {
    test('taxable income up to 5 lakh pays no tax (87A rebate of 12,500)', () {
      final r = oldRegimeResult(const TaxInputs(salary: 550000));
      expect(r.taxable, 500000);
      expect(r.total, 0);
    });

    test('just above 5 lakh the rebate is lost: no marginal relief, the full 12,500 plus cess applies', () {
      final r = oldRegimeResult(const TaxInputs(salary: 550001));
      expect(r.taxable, 500001);
      expect(r.breakdown.taxAfterRebate, 12500);
      expect(r.total, 13000);
    });

    test('savings interest counts as income, and 80TTA takes back up to 10,000 of it', () {
      final r = oldRegimeResult(const TaxInputs(salary: 600000, savingsInterest: 10000));
      expect(r.income, 610000);
      expect(r.taxable, 550000);
    });

    test('HRA exemption is the least of HRA, rent above 10% of basic, and the city limit', () {
      expect(hraExemption(basic: 500000, hraReceived: 250000, rentPaid: 300000, metroCity: true), 250000);
      expect(hraExemption(basic: 500000, hraReceived: 250000, rentPaid: 300000, metroCity: false), 200000);
      expect(hraExemption(basic: 500000, hraReceived: 250000, rentPaid: 0, metroCity: true), 0);
    });

    test('80C is capped at 1,50,000 and 80D at 25,000', () {
      final r = oldRegimeResult(const TaxInputs(salary: 1500000, section80c: 300000, section80d: 60000));
      expect(r.deductions.firstWhere((d) => d.label.startsWith('80C')).amount, 150000);
      expect(r.deductions.firstWhere((d) => d.label.startsWith('80D')).amount, 25000);
    });
  });

  group('surcharge and cess', () {
    test('surcharge bands: 10% above 50 lakh, 15% above 1 crore, 25% above 2 crore', () {
      expect(surchargePercent(6000000, newRegime: false), 10);
      expect(surchargePercent(15000000, newRegime: false), 15);
      expect(surchargePercent(25000000, newRegime: false), 25);
    });

    test('the top surcharge is 37% in the old regime and capped at 25% in the new', () {
      expect(surchargePercent(60000000, newRegime: false), 37);
      expect(surchargePercent(60000000, newRegime: true), 25);
    });
  });
}
