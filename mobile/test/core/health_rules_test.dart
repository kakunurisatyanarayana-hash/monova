import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/fatigue_assessment.dart';
import 'package:monova_app/core/health_assessment.dart';
import 'package:monova_app/core/health_measures.dart';
import 'package:monova_app/core/health_summary.dart';

FatigueAnswers bestAnswers({int weeks = 0}) => FatigueAnswers(
      energyThroughDay: 0,
      tiredOnWaking: 0,
      tiredInNormalActivity: 0,
      sleepHours: 8,
      exerciseDaysPerWeek: 4,
      dailyActivity: 0,
      weeksWithFatigue: weeks,
    );

FatigueAnswers worstAnswers({int weeks = 0}) => FatigueAnswers(
      energyThroughDay: 3,
      tiredOnWaking: 3,
      tiredInNormalActivity: 3,
      sleepHours: 4,
      exerciseDaysPerWeek: 0,
      dailyActivity: 2,
      weeksWithFatigue: weeks,
    );

HealthInput input({int age = 28, bool? male = true, double heightCm = 160, double weightKg = 72, ActivityLevel activity = ActivityLevel.low, double? waistCm, double? hipCm, FatigueResult? fatigue}) =>
    HealthInput(age: age, male: male, heightCm: heightCm, weightKg: weightKg, activity: activity, waistCm: waistCm, hipCm: hipCm, fatigue: fatigue);

void main() {
  group('unit conversions', () {
    test('feet and inches to centimetres', () {
      expect(feetInchesToCm(feet: 5, inches: 7), closeTo(170.18, 0.01));
      expect(feetInchesToCm(feet: 5, inches: 0), closeTo(152.4, 0.01));
    });

    test('pounds to kilograms and back', () {
      expect(poundsToKg(154.32), closeTo(70.0, 0.05));
      expect(kgToPounds(poundsToKg(100)), closeTo(100, 0.0001));
    });
  });

  group('input checks (boundaries)', () {
    test('age accepts 1 to 120 only', () {
      expect(checkAge(0), isNotNull);
      expect(checkAge(1), isNull);
      expect(checkAge(120), isNull);
      expect(checkAge(121), isNotNull);
    });

    test('height accepts 100 to 250 cm only', () {
      expect(checkHeightCm(99.9), isNotNull);
      expect(checkHeightCm(100), isNull);
      expect(checkHeightCm(250), isNull);
      expect(checkHeightCm(250.1), isNotNull);
    });

    test('weight accepts 20 to 300 kg only', () {
      expect(checkWeightKg(19.9), isNotNull);
      expect(checkWeightKg(20), isNull);
      expect(checkWeightKg(300), isNull);
      expect(checkWeightKg(300.1), isNotNull);
    });

    test('waist and hip have their own limits', () {
      expect(checkWaistCm(39.9), isNotNull);
      expect(checkWaistCm(40), isNull);
      expect(checkWaistCm(200.1), isNotNull);
      expect(checkHipCm(49.9), isNotNull);
      expect(checkHipCm(50), isNull);
    });
  });

  group('BMI and the WHO bands', () {
    test('the spec example: 160 cm and 72 kg gives 28.1 and overweight', () {
      final bmi = bmiOf(weightKg: 72, heightCm: 160);
      expect(bmi.toStringAsFixed(1), '28.1');
      expect(categoryOf(bmi), BmiCategory.overWeight);
    });

    test('boundaries: 18.5, 25, 30 and 35 each start the higher band', () {
      expect(categoryOf(18.4999), BmiCategory.underWeight);
      expect(categoryOf(18.5), BmiCategory.normal);
      expect(categoryOf(24.9999), BmiCategory.normal);
      expect(categoryOf(25), BmiCategory.overWeight);
      expect(categoryOf(30), BmiCategory.obeseI);
      expect(categoryOf(35), BmiCategory.obeseII);
    });
  });

  group('Asian Indian bands (shown separately from WHO)', () {
    test('boundaries: 18.5, 23 and 25', () {
      expect(asianBandOf(18.4), AsianBmiBand.underWeight);
      expect(asianBandOf(18.5), AsianBmiBand.normal);
      expect(asianBandOf(22.9), AsianBmiBand.normal);
      expect(asianBandOf(23), AsianBmiBand.overweight);
      expect(asianBandOf(24.9), AsianBmiBand.overweight);
      expect(asianBandOf(25), AsianBmiBand.obese);
    });

    test('the same BMI can be normal by WHO and above the Asian range', () {
      const bmi = 23.5;
      expect(categoryOf(bmi), BmiCategory.normal);
      expect(asianBandOf(bmi), AsianBmiBand.overweight);
    });
  });

  group('waist, hip and waist-to-height', () {
    test('ratios are calculated from the measurements', () {
      expect(waistToHipRatio(waistCm: 90, hipCm: 100), closeTo(0.9, 0.0001));
      expect(waistToHeightRatio(waistCm: 95, heightCm: 160), closeTo(0.594, 0.001));
    });

    test('high-risk waist limits differ for men and women', () {
      expect(highWaist(male: true, waistCm: 102), isFalse);
      expect(highWaist(male: true, waistCm: 102.1), isTrue);
      expect(highWaist(male: false, waistCm: 88), isFalse);
      expect(highWaist(male: false, waistCm: 88.1), isTrue);
    });

    test('high waist-to-hip limits differ for men and women', () {
      expect(highWaistToHip(male: true, ratio: 0.90), isFalse);
      expect(highWaistToHip(male: true, ratio: 0.91), isTrue);
      expect(highWaistToHip(male: false, ratio: 0.85), isFalse);
      expect(highWaistToHip(male: false, ratio: 0.86), isTrue);
    });
  });

  group('fatigue scoring', () {
    test('the best answers score 0 and give good energy', () {
      final r = assessFatigue(bestAnswers());
      expect(r.score, 0);
      expect(r.level, FatigueLevel.good);
      expect(r.needsDoctor, isFalse);
    });

    test('the worst answers score 15 and give high fatigue, with a doctor recommendation', () {
      final r = assessFatigue(worstAnswers());
      expect(r.score, 15);
      expect(r.level, FatigueLevel.high);
      expect(r.needsDoctor, isTrue);
    });

    test('level boundaries: 3 good, 4 mild, 7 mild, 8 moderate, 11 moderate, 12 high', () {
      expect(levelOf(3), FatigueLevel.good);
      expect(levelOf(4), FatigueLevel.mild);
      expect(levelOf(7), FatigueLevel.mild);
      expect(levelOf(8), FatigueLevel.moderate);
      expect(levelOf(11), FatigueLevel.moderate);
      expect(levelOf(12), FatigueLevel.high);
    });

    test('sleep scoring: under 6 hours is worst, 7 to 9 is best, 10 or more is a small penalty', () {
      FatigueAnswers withSleep(double h) => FatigueAnswers(
            energyThroughDay: 0, tiredOnWaking: 0, tiredInNormalActivity: 0, sleepHours: h,
            exerciseDaysPerWeek: 4, dailyActivity: 0, weeksWithFatigue: 0,
          );
      expect(assessFatigue(withSleep(5.5)).score, 2);
      expect(assessFatigue(withSleep(6.5)).score, 1);
      expect(assessFatigue(withSleep(8)).score, 0);
      expect(assessFatigue(withSleep(10)).score, 1);
    });

    test('out-of-range answers are clamped, never crash', () {
      final r = assessFatigue(const FatigueAnswers(
        energyThroughDay: 9, tiredOnWaking: -2, tiredInNormalActivity: 3, sleepHours: 8,
        exerciseDaysPerWeek: 40, dailyActivity: 7, weeksWithFatigue: 0,
      ));
      // 3 + 0 + 3 + 0 (sleep) + 0 (exercise, clamped to 7 days) + 2 (daily, clamped) = 8
      expect(r.score, 8);
    });

    test('tiredness for 12 weeks or more is persistent and needs a doctor, whatever the score', () {
      final r = assessFatigue(bestAnswers(weeks: 12));
      expect(r.persistent, isTrue);
      expect(r.needsDoctor, isTrue);
      expect(r.message, contains('12 weeks'));
    });

    test('the warning signs cover the urgent symptoms from the brief', () {
      final all = urgentWarningSigns.join(' ').toLowerCase();
      expect(all, contains('chest pain'));
      expect(all, contains('breathlessness'));
      expect(all, contains('fainting'));
      expect(all, contains('confusion'));
      expect(emergencyMessage, contains('112'));
    });
  });

  group('Indian waist limits (2009 consensus)', () {
    test('men at 90 cm or more and women at 80 cm or more are above the limit', () {
      expect(highWaistIndian(male: true, waistCm: 89.9), isFalse);
      expect(highWaistIndian(male: true, waistCm: 90), isTrue);
      expect(highWaistIndian(male: false, waistCm: 79.9), isFalse);
      expect(highWaistIndian(male: false, waistCm: 80), isTrue);
    });

    test('a waist can be above the Indian limit and below the WHO limit', () {
      expect(highWaist(male: true, waistCm: 95), isFalse);
      expect(highWaistIndian(male: true, waistCm: 95), isTrue);
      final s = buildHealthSummary(input(waistCm: 95));
      expect(s.focusAreas.any((f) => f.contains('Indian limits')), isTrue);
    });
  });

  group('personal summary', () {
    test('the spec example (28, 160 cm, 72 kg, waist 95 cm, low activity) gives the overweight headline and abdominal focus', () {
      final s = buildHealthSummary(input(waistCm: 95));
      expect(s.isAdult, isTrue);
      expect(s.headline, contains('28.1'));
      expect(s.headline.toLowerCase(), contains('overweight'));
      expect(s.focusAreas.any((f) => f.startsWith('Abdominal health')), isTrue);
      expect(s.focusAreas.any((f) => f.startsWith('Physical activity')), isTrue);
    });

    test('under 18 gives no adult category and asks for a professional assessment', () {
      final s = buildHealthSummary(input(age: 15));
      expect(s.isAdult, isFalse);
      expect(s.whoLabel, 'Not applicable under 18');
      expect(s.asianLabel, 'Not applicable under 18');
      expect(s.headline, contains('age and sex charts'));
    });

    test('a normal BMI gets the encouraging normal message and no overweight target', () {
      final s = buildHealthSummary(input(heightCm: 170, weightKg: 65, activity: ActivityLevel.moderate));
      expect(s.whoLabel, 'Healthy weight');
      expect(encouragementLines(input(heightCm: 170, weightKg: 65), 22.5).first, contains('within the standard healthy range'));
      expect(s.targets.any((t) => t.contains('0.25 to 0.5 kg a week')), isFalse);
    });

    test('an obese BMI gets a 5 to 7 percent first goal, not a crash diet', () {
      final s = buildHealthSummary(input(heightCm: 160, weightKg: 95));
      expect(s.targets.any((t) => t.contains('5 to 7 percent')), isTrue);
      final all = [...s.actions, ...s.targets].join(' ').toLowerCase();
      expect(all, isNot(contains('crash')));
      expect(all, isNot(contains('supplement')));
    });

    test('a missing waist or hip leaves those lines out, with no error', () {
      final s = buildHealthSummary(input());
      expect(s.waistToHeightText, isNull);
      expect(s.waistToHipText, isNull);
    });

    test('persistent fatigue puts an urgent note on the summary', () {
      final s = buildHealthSummary(input(fatigue: assessFatigue(bestAnswers(weeks: 14))));
      expect(s.urgentNote, contains('12 weeks'));
    });

    test('expected weight-loss pace is stated as a range, and fat distribution is explained', () {
      final s = buildHealthSummary(input(heightCm: 160, weightKg: 72));
      expect(s.targets.any((t) => t.contains('0.25 to 0.5 kg a week')), isTrue);
      expect(s.targets.any((t) => t.contains('not from one area')), isTrue);
    });
  });
}
