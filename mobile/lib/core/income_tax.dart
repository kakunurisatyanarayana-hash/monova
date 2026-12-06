import 'dart:math' as math;

import 'i18n.dart';

/// Indian income tax estimate for an individual, from salary, rent, house property and other income.
///
/// Rules are kept per tax year in [taxYears]. Old-regime slabs, rebate and deduction limits are the same
/// in every year listed. Not covered: capital gains at special rates, senior-citizen slabs, other allowances
/// (LTA, meal and telephone), surcharge marginal relief, and advance-tax interest. Check the official rules on
/// incometax.gov.in before you file, and use your employer's Form 16 or payroll figures where you have them.
const _noLimit = 9000000000000000;

class TaxSlab {
  const TaxSlab(this.upTo, this.percent);

  /// Top of this band, in rupees.
  final int upTo;
  final int percent;
}

/// New-regime slabs from FY 2025-26: nil up to 4 lakh, then 5% to 30%.
const _newSlabs2526 = [
  TaxSlab(400000, 0),
  TaxSlab(800000, 5),
  TaxSlab(1200000, 10),
  TaxSlab(1600000, 15),
  TaxSlab(2000000, 20),
  TaxSlab(2400000, 25),
  TaxSlab(_noLimit, 30),
];

/// New-regime slabs for FY 2024-25: nil up to 3 lakh, then 5% to 30%.
const _newSlabs2425 = [
  TaxSlab(300000, 0),
  TaxSlab(700000, 5),
  TaxSlab(1000000, 10),
  TaxSlab(1200000, 15),
  TaxSlab(1500000, 20),
  TaxSlab(_noLimit, 30),
];

const oldRegimeSlabs = [
  TaxSlab(250000, 0),
  TaxSlab(500000, 5),
  TaxSlab(1000000, 20),
  TaxSlab(_noLimit, 30),
];

/// One tax year the calculator knows. The assessment year is the year the income is taxed in.
class TaxYear {
  const TaxYear({
    required this.financialYear,
    required this.assessmentYear,
    required this.newSlabs,
    required this.newRebateLimit,
    required this.newMaxRebate,
    required this.newStandardDeduction,
  });

  final String financialYear;
  final String assessmentYear;

  /// New-regime slabs for this year.
  final List<TaxSlab> newSlabs;

  /// Taxable income up to which the new-regime 87A rebate applies.
  final int newRebateLimit;

  /// Largest new-regime rebate in this year.
  final int newMaxRebate;

  /// Standard deduction from salary in the new regime.
  final int newStandardDeduction;

  String get label => '$financialYear ($assessmentYear)';
}

/// The years the calculator covers, newest first. The old regime rules are the same in all of them.
const taxYears = <TaxYear>[
  TaxYear(
    financialYear: 'FY 2026-27',
    assessmentYear: 'AY 2027-28',
    newSlabs: _newSlabs2526,
    newRebateLimit: 1200000,
    newMaxRebate: 60000,
    newStandardDeduction: 75000,
  ),
  TaxYear(
    financialYear: 'FY 2025-26',
    assessmentYear: 'AY 2026-27',
    newSlabs: _newSlabs2526,
    newRebateLimit: 1200000,
    newMaxRebate: 60000,
    newStandardDeduction: 75000,
  ),
  TaxYear(
    financialYear: 'FY 2024-25',
    assessmentYear: 'AY 2025-26',
    newSlabs: _newSlabs2425,
    newRebateLimit: 700000,
    newMaxRebate: 25000,
    newStandardDeduction: 75000,
  ),
];

/// Everything the person enters, in rupees a year.
class TaxInputs {
  const TaxInputs({
    this.salary = 0,
    this.basic = 0,
    this.hraReceived = 0,
    this.rentPaid = 0,
    this.metroCity = false,
    this.otherIncome = 0,
    this.savingsInterest = 0,
    this.professionalTax = 0,
    this.employerNps = 0,
    this.section80c = 0,
    this.section80d = 0,
    this.homeLoanInterest = 0,
    this.npsSelf = 0,
    this.housePropertyIncome = 0,
  });

  /// Gross salary for the year, including basic and HRA, before any deduction.
  final int salary;

  /// Basic salary for the year. Needed for HRA and employer NPS limits.
  final int basic;

  /// HRA the employer pays for the year.
  final int hraReceived;

  /// Rent you pay for the year, for the HRA exemption.
  final int rentPaid;

  /// Lives in Delhi, Mumbai, Kolkata, Chennai, Hyderabad, Bengaluru, Pune or Ahmedabad: HRA limit is 50% of basic, not 40%.
  final bool metroCity;

  /// Interest from other sources, freelance or business profit.
  final int otherIncome;

  /// Interest in savings bank accounts. Income in both regimes; the 80TTA deduction (old regime) takes up to 10,000 back off.
  final int savingsInterest;

  /// Professional tax paid, deducted in the old regime only, up to 2,500.
  final int professionalTax;

  /// Employer contribution to NPS, section 80CCD(2). Allowed in both regimes, with a limit on basic.
  final int employerNps;

  /// Section 80C: PF, life insurance, ELSS and similar. Limit 1,50,000.
  final int section80c;

  /// Section 80D: health insurance for self and family. Limit 25,000.
  final int section80d;

  /// Section 24(b): interest on a self-occupied home loan. Limit 2,00,000.
  final int homeLoanInterest;

  /// Section 80CCD(1B): NPS you add yourself. Limit 50,000.
  final int npsSelf;

  /// Net rent from let-out property: rent received less the 30% standard deduction and municipal tax.
  /// Added to income in both regimes. A loss is not set off here; enter zero for a loss.
  final int housePropertyIncome;
}

/// One deduction in a regime, with its label and the amount taken off.
class LineItem {
  const LineItem(this.label, this.amount);

  final String label;
  final int amount;
}

class TaxBreakdown {
  const TaxBreakdown({
    required this.taxableIncome,
    required this.slabTax,
    required this.rebate,
    required this.taxAfterRebate,
    required this.surcharge,
    required this.cess,
  });

  final int taxableIncome;

  /// Tax from the slabs before any rebate.
  final int slabTax;

  /// Reduction from the section 87A rebate, or marginal relief above the rebate limit.
  final int rebate;
  final int taxAfterRebate;
  final int surcharge;

  /// Health and education cess, 4% of tax plus surcharge.
  final int cess;

  int get total => taxAfterRebate + surcharge + cess;
}

class RegimeResult {
  const RegimeResult({
    required this.isNew,
    required this.income,
    required this.deductions,
    required this.taxable,
    required this.breakdown,
  });

  final bool isNew;

  /// Salary, other income, savings interest and house property, before deductions.
  final int income;
  final List<LineItem> deductions;
  final int taxable;
  final TaxBreakdown breakdown;

  int get total => breakdown.total;
}

/// Tax from the slabs alone, for a taxable income in rupees.
int slabTax(int income, List<TaxSlab> slabs) {
  var tax = 0.0;
  var lower = 0;
  for (final s in slabs) {
    if (income <= lower) break;
    final top = math.min(income, s.upTo);
    tax += (top - lower) * s.percent / 100;
    lower = s.upTo;
  }
  return tax.round();
}

/// Surcharge on tax, by total taxable income. The new regime stops at 25%.
int surchargePercent(int income, {required bool newRegime}) {
  if (income > 50000000) return newRegime ? 25 : 37;
  if (income > 20000000) return 25;
  if (income > 10000000) return 15;
  if (income > 5000000) return 10;
  return 0;
}

/// Full tax for one regime. [taxable] is the income after that regime's deductions.
TaxBreakdown computeTax({required int taxable, required bool newRegime, TaxYear? year}) {
  final y = year ?? taxYears.first;
  final slabs = newRegime ? y.newSlabs : oldRegimeSlabs;
  final rebateLimit = newRegime ? y.newRebateLimit : 500000;
  final maxRebate = newRegime ? y.newMaxRebate : 12500;
  final tax = slabTax(taxable, slabs);
  final int afterRebate;
  if (taxable <= rebateLimit) {
    // Section 87A: no tax up to the limit.
    afterRebate = _floorZero(tax - maxRebate);
  } else if (newRegime) {
    // New regime marginal relief: just above the rebate limit, tax cannot be more than the income above it.
    afterRebate = _least(tax, taxable - rebateLimit);
  } else {
    // Old regime: no marginal relief. Above 5 lakh the 87A rebate is lost, so the full slab tax applies.
    afterRebate = tax;
  }
  final surcharge = (afterRebate * surchargePercent(taxable, newRegime: newRegime) / 100).round();
  final cess = ((afterRebate + surcharge) * 4 / 100).round();
  return TaxBreakdown(
    taxableIncome: taxable,
    slabTax: tax,
    rebate: tax - afterRebate,
    taxAfterRebate: afterRebate,
    surcharge: surcharge,
    cess: cess,
  );
}

/// HRA exemption under section 10(13A): the least of HRA received, rent paid above 10% of basic,
/// and 50% (metro) or 40% (other cities) of basic. Zero when any of the figures is missing.
int hraExemption({required int basic, required int hraReceived, required int rentPaid, required bool metroCity}) {
  if (basic <= 0 || hraReceived <= 0 || rentPaid <= 0) return 0;
  final rentAboveTenPercent = _floorZero(rentPaid - basic ~/ 10);
  final cityLimit = basic * (metroCity ? 50 : 40) ~/ 100;
  return _least(hraReceived, _least(rentAboveTenPercent, cityLimit));
}

/// Employer NPS deduction limit: 14% of basic in the new regime, 10% in the old.
int _employerNpsLimit(int basic, {required bool newRegime}) => basic * (newRegime ? 14 : 10) ~/ 100;

int _incomeOf(TaxInputs i) => i.salary + i.otherIncome + i.savingsInterest + i.housePropertyIncome;

RegimeResult _finish({required bool isNew, required int income, required List<LineItem> items, required TaxYear year}) {
  var taken = 0;
  for (final item in items) {
    taken += item.amount;
  }
  final taxable = _floorZero(income - taken);
  return RegimeResult(
    isNew: isNew,
    income: income,
    deductions: items,
    taxable: taxable,
    breakdown: computeTax(taxable: taxable, newRegime: isNew, year: year),
  );
}

/// New regime: standard deduction on salary, and employer NPS. No HRA, 80C or other chapter VI-A deductions.
RegimeResult newRegimeResult(TaxInputs i, {TaxYear? year}) {
  final y = year ?? taxYears.first;
  final items = <LineItem>[
    if (i.salary > 0) LineItem(tr('cfin_tax_standard'), y.newStandardDeduction),
  ];
  final nps = _least(i.employerNps, _employerNpsLimit(i.basic, newRegime: true));
  if (nps > 0) items.add(LineItem(tr('cfin_tax_nps_employer_new'), nps));
  return _finish(isNew: true, income: _incomeOf(i), items: items, year: y);
}

/// Old regime: standard deduction of 50,000, HRA exemption, professional tax and the chapter VI-A deductions.
RegimeResult oldRegimeResult(TaxInputs i, {TaxYear? year}) {
  final y = year ?? taxYears.first;
  final items = <LineItem>[];
  if (i.salary > 0) items.add(LineItem(tr('cfin_tax_standard'), 50000));
  final hra = hraExemption(basic: i.basic, hraReceived: i.hraReceived, rentPaid: i.rentPaid, metroCity: i.metroCity);
  if (hra > 0) items.add(LineItem(tr('cfin_tax_hra'), hra));
  final tax = _least(i.professionalTax, 2500);
  if (tax > 0) items.add(LineItem(tr('cfin_tax_prof'), tax));
  final c80 = _least(i.section80c, 150000);
  if (c80 > 0) items.add(LineItem(tr('cfin_tax_80c'), c80));
  final d80 = _least(i.section80d, 25000);
  if (d80 > 0) items.add(LineItem(tr('cfin_tax_80d'), d80));
  final homeLoan = _least(i.homeLoanInterest, 200000);
  if (homeLoan > 0) items.add(LineItem(tr('cfin_tax_24b'), homeLoan));
  final npsSelf = _least(i.npsSelf, 50000);
  if (npsSelf > 0) items.add(LineItem(tr('cfin_tax_80ccd1b'), npsSelf));
  final npsEmployer = _least(i.employerNps, _employerNpsLimit(i.basic, newRegime: false));
  if (npsEmployer > 0) items.add(LineItem(tr('cfin_tax_80ccd2'), npsEmployer));
  final savings = _least(i.savingsInterest, 10000);
  if (savings > 0) items.add(LineItem(tr('cfin_tax_80tta'), savings));
  return _finish(isNew: false, income: _incomeOf(i), items: items, year: y);
}

/// The smaller of two amounts.
int _least(int a, int b) => a < b ? a : b;

/// Zero for negative amounts, otherwise the amount.
int _floorZero(int value) => value < 0 ? 0 : value;
