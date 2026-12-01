import 'fatigue_assessment.dart';
import 'health_assessment.dart';
import 'health_measures.dart';

enum ActivityLevel { low, light, moderate, high }

String activityLabel(ActivityLevel a) => switch (a) {
      ActivityLevel.low => 'Low (mostly sitting)',
      ActivityLevel.light => 'Light (on my feet some of the day)',
      ActivityLevel.moderate => 'Moderate (exercise 3 to 4 days a week)',
      ActivityLevel.high => 'High (active most days)',
    };

/// Everything the summary needs. Optional measurements are null when they were not entered.
class HealthInput {
  const HealthInput({
    required this.age,
    required this.male,
    required this.heightCm,
    required this.weightKg,
    required this.activity,
    this.waistCm,
    this.hipCm,
    this.fatigue,
  });

  final int age;
  final bool? male; // null when the user chose not to say
  final double heightCm;
  final double weightKg;
  final ActivityLevel activity;
  final double? waistCm;
  final double? hipCm;
  final FatigueResult? fatigue;
}

class HealthSummary {
  const HealthSummary({
    required this.isAdult,
    required this.headline,
    required this.bmi,
    required this.whoLabel,
    required this.asianLabel,
    required this.healthyRangeText,
    required this.differenceText,
    required this.waistToHeightText,
    required this.waistToHipText,
    required this.focusAreas,
    required this.actions,
    required this.targets,
    required this.urgentNote,
  });

  final bool isAdult;
  final String headline;
  final double? bmi;
  final String whoLabel;
  final String asianLabel;
  final String healthyRangeText;
  final String differenceText;
  final String? waistToHeightText;
  final String? waistToHipText;

  /// Where the user may want to focus. Written as the app's own observations, never as measured fat locations.
  final List<String> focusAreas;
  final List<String> actions;
  final List<String> targets;

  /// Set when a fatigue warning sign or a need for a doctor was found.
  final String? urgentNote;
}

/// Encouraging messages for each BMI result, from the product brief.
String encouragementFor(BmiCategory c) => switch (c) {
      BmiCategory.normal => 'Great! Your BMI is within the standard healthy range. Keep maintaining your healthy habits.',
      BmiCategory.underWeight => 'Your weight is below the healthy range. Eating a little more, with regular meals, can help. A doctor can check whether anything else is going on.',
      BmiCategory.overWeight => 'You\'re slightly above the standard healthy BMI range. Small changes in your daily routine can make a positive difference.',
      BmiCategory.obeseI || BmiCategory.obeseII => 'Taking this step matters. Start with small, steady changes, and a doctor can help you build a plan that fits your life.',
    };

String _activityMessage(ActivityLevel a) => switch (a) {
      ActivityLevel.low => 'Your body could benefit from a little more movement. Let\'s start with a 15-minute daily walk.',
      ActivityLevel.light => 'You are already on your feet some of the day. A 20 to 30 minute walk most days will add to that.',
      ActivityLevel.moderate => 'Good, you are already moving regularly. Keep it steady, and add one strength session a week.',
      ActivityLevel.high => 'Excellent activity level. Make sure you also get rest days and enough sleep.',
    };

String _walkingTarget(ActivityLevel a) => switch (a) {
      ActivityLevel.low => 'Walk 15 minutes a day for the first two weeks, then add 5 minutes each week until you reach 30 minutes.',
      ActivityLevel.light => 'Walk 20 to 30 minutes on most days.',
      ActivityLevel.moderate => 'Walk or cycle 30 minutes on at least 5 days.',
      ActivityLevel.high => 'Keep your current routine and add a short walk on rest days.',
    };

/// Builds the personal summary. Adult categories are used only for adults; under-18s get a note to see a professional.
HealthSummary buildHealthSummary(HealthInput input) {
  final heightM = input.heightCm / 100;
  final bmi = input.weightKg / (heightM * heightM);
  final isAdult = input.age >= 18;
  final whoCategory = categoryOf(bmi);
  final healthy = healthyWeightRange(input.heightCm);
  final diff = input.weightKg < healthy.minKg
      ? 'About ${(healthy.minKg - input.weightKg).toStringAsFixed(1)} kg below the healthy range.'
      : input.weightKg > healthy.maxKg
          ? 'About ${(input.weightKg - healthy.maxKg).toStringAsFixed(1)} kg above the healthy range.'
          : 'Within the healthy weight range for your height.';

  final waist = input.waistCm;
  final hip = input.hipCm;
  final waistHeight = waist == null ? null : waistToHeightRatio(waistCm: waist, heightCm: input.heightCm);
  final waistHip = (waist != null && hip != null) ? waistToHipRatio(waistCm: waist, hipCm: hip) : null;

  final focus = <String>[];
  final actions = <String>[];
  final targets = <String>[];

  if (waistHeight != null && waistHeight > 0.5) {
    focus.add('Abdominal health: your waist is above half your height, which is linked with more fat around the middle.');
  }
  if (waist != null && input.male != null && highWaist(male: input.male!, waistCm: waist)) {
    focus.add('Abdominal health: the waist measurement is above the usual limit for your sex.');
  }
  if (waist != null && input.male != null && highWaistIndian(male: input.male!, waistCm: waist)) {
    focus.add('Abdominal health (Indian limits): your waist is at or above 90 cm for men or 80 cm for women, the 2009 Indian consensus limit.');
  }
  if (waistHip != null && input.male != null && highWaistToHip(male: input.male!, ratio: waistHip)) {
    focus.add('Fat distribution: the waist-to-hip ratio is above the usual limit.');
  }
  if (whoCategory != BmiCategory.normal && whoCategory != BmiCategory.underWeight) {
    focus.add('Overall body composition: your weight is above the healthy range for your height.');
  }
  if (input.activity == ActivityLevel.low || input.activity == ActivityLevel.light) {
    focus.add('Physical activity: a little more daily movement will help most.');
  }
  final fatigue = input.fatigue;
  if (fatigue != null && fatigue.level != FatigueLevel.good) {
    focus.add('Sleep and recovery: your energy answers point to sleep and recovery as the first place to look.');
  }
  if (focus.isEmpty) focus.add('Keep up your current habits. Consistency matters more than perfection.');

  actions
    ..add(_walkingTarget(input.activity))
    ..add('Beginner exercises (10 minutes, 3 days a week): marching on the spot for 2 minutes, wall push-ups (2 sets of 8), chair sit-to-stand (2 sets of 8), and a slow 2-minute stretch.')
    ..add('Food: fill half your plate with vegetables and fruit, include protein (dal, eggs, paneer, curd or fish) at each meal, and cut sugary drinks first.')
    ..add('Water: drink a glass of water with each meal and one between meals, unless your doctor has given you a different limit.')
    ..add('Sleep: aim for 7 to 9 hours, at the same times each day, with screens off for the last 30 minutes.');
  if (fatigue != null) {
    actions.addAll(fatigue.recommendations.take(2));
  }

  if (isAdult) {
    if (whoCategory == BmiCategory.overWeight) {
      targets.add('Lose about 0.25 to 0.5 kg a week, which is a realistic pace. Expect the number to move slowly and unevenly.');
    } else if (whoCategory == BmiCategory.obeseI || whoCategory == BmiCategory.obeseII) {
      targets.add('A first goal of 5 to 7 percent of your body weight over about six months is a strong, realistic start. Work out the steps with a doctor.');
    } else if (whoCategory == BmiCategory.underWeight) {
      targets.add('Gain weight slowly, around 0.25 to 0.5 kg a week, and check the plan with a doctor.');
    } else {
      targets.add('Hold your weight steady within the healthy range.');
    }
  }
  targets
    ..add('Weekly goals: 5 walks, 2 short strength sessions, 5 nights of 7 hours or more sleep, and one week with no sugary drinks.')
    ..add('Track your weight and waist once a week, at the same time of day. Compare over months, not days.')
    ..add('Expect fat loss to be overall, not from one area. Where your body loses fat first varies from person to person.');

  String? urgent;
  if (fatigue != null && fatigue.needsDoctor) {
    urgent = fatigue.persistent
        ? 'Tiredness that has lasted 12 weeks or more should be checked by a doctor.'
        : 'Your fatigue answers suggest seeing a doctor soon.';
  }

  final headline = isAdult
      ? 'Your BMI is ${bmi.toStringAsFixed(1)}, which falls in the ${categoryLabel(whoCategory).toLowerCase()} range under standard adult BMI classification.'
      : 'For people under 18, BMI is judged against age and sex charts, not adult bands. Please ask a doctor or paediatrician for a proper assessment.';

  return HealthSummary(
    isAdult: isAdult,
    headline: headline,
    bmi: bmi,
    whoLabel: isAdult ? categoryLabel(whoCategory) : 'Not applicable under 18',
    asianLabel: isAdult ? asianBandLabel(asianBandOf(bmi)) : 'Not applicable under 18',
    healthyRangeText: isAdult
        ? 'Healthy weight for your height: ${healthy.minKg.toStringAsFixed(1)} to ${healthy.maxKg.toStringAsFixed(1)} kg'
        : 'Use a growth chart for your age and sex',
    differenceText: isAdult ? diff : 'Ask a doctor for the right range for your age.',
    waistToHeightText: waistHeight == null ? null : 'Waist-to-height ratio ${waistHeight.toStringAsFixed(2)} (aim below 0.5). ${waistNote(waistHeight)}',
    waistToHipText: waistHip == null ? null : 'Waist-to-hip ratio ${waistHip.toStringAsFixed(2)}',
    focusAreas: focus,
    actions: actions,
    targets: targets,
    urgentNote: urgent,
  );
}

/// The friendly lines shown under the headline, chosen from the actual results.
List<String> encouragementLines(HealthInput input, double bmi) {
  final lines = <String>[encouragementFor(categoryOf(bmi)), _activityMessage(input.activity)];
  final fatigue = input.fatigue;
  if (fatigue != null && fatigue.level != FatigueLevel.good) lines.add(fatigue.message);
  return lines;
}
