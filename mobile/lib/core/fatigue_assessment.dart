/// The fatigue questions, scoring and warning signs. Pure Dart.
///
/// The score is a simple self-check written for this app. It is not a validated medical scale and it never diagnoses.
/// Any persistent or severe fatigue, or a warning sign, leads to a recommendation to see a doctor.
library;

enum FatigueLevel { good, mild, moderate, high }

String fatigueLevelLabel(FatigueLevel l) => switch (l) {
      FatigueLevel.good => 'Good energy',
      FatigueLevel.mild => 'Mild fatigue',
      FatigueLevel.moderate => 'Moderate fatigue',
      FatigueLevel.high => 'High fatigue',
    };

/// How the answers are scored. Each answer gives 0 (best) to 3 (worst). Maximum total: 15.
class FatigueAnswers {
  const FatigueAnswers({
    required this.energyThroughDay,
    required this.tiredOnWaking,
    required this.tiredInNormalActivity,
    required this.sleepHours,
    required this.exerciseDaysPerWeek,
    required this.dailyActivity,
    required this.weeksWithFatigue,
  });

  /// 0 = energy good all day, 1 = dips in the afternoon, 2 = low most of the day, 3 = very low all day.
  final int energyThroughDay;

  /// 0 = wake up refreshed, 1 = a little tired, 2 = tired for much of the morning, 3 = hard to get up at all.
  final int tiredOnWaking;

  /// 0 = no tiredness in normal tasks, 1 = after longer tasks, 2 = after short tasks, 3 = even when resting.
  final int tiredInNormalActivity;

  final double sleepHours;

  /// Days of exercise (brisk walking counts) in a typical week.
  final int exerciseDaysPerWeek;

  /// 0 = active job or regular movement, 1 = mostly standing or light work, 2 = mostly sitting.
  final int dailyActivity;

  /// How long the tiredness has lasted, in weeks.
  final int weeksWithFatigue;
}

class FatigueResult {
  const FatigueResult({
    required this.score,
    required this.level,
    required this.persistent,
    required this.recommendations,
    required this.needsDoctor,
    required this.message,
  });

  final int score;
  final FatigueLevel level;

  /// True when the tiredness has lasted 12 weeks or more.
  final bool persistent;
  final List<String> recommendations;
  final bool needsDoctor;
  final String message;
}

int _sleepScore(double hours) {
  if (hours < 6) return 2;
  if (hours < 7) return 1;
  if (hours <= 9) return 0;
  return 1; // Very long sleep can also be a sign of something to check.
}

int _exerciseScore(int days) {
  if (days >= 3) return 0;
  if (days >= 1) return 1;
  return 2;
}

FatigueLevel levelOf(int score) {
  if (score <= 3) return FatigueLevel.good;
  if (score <= 7) return FatigueLevel.mild;
  if (score <= 11) return FatigueLevel.moderate;
  return FatigueLevel.high;
}

/// Scores the answers. Input values outside their range are clamped to the nearest valid value first.
FatigueResult assessFatigue(FatigueAnswers a) {
  int clamp3(int v) => v.clamp(0, 3);
  final score = clamp3(a.energyThroughDay) +
      clamp3(a.tiredOnWaking) +
      clamp3(a.tiredInNormalActivity) +
      _sleepScore(a.sleepHours) +
      _exerciseScore(a.exerciseDaysPerWeek.clamp(0, 7)) +
      a.dailyActivity.clamp(0, 2);
  final level = levelOf(score);
  final persistent = a.weeksWithFatigue >= 12;
  final needsDoctor = persistent || level == FatigueLevel.high;

  final recs = <String>[
    if (a.sleepHours < 7) 'Aim for 7 to 9 hours of sleep. Keep the same bedtime and wake time each day.',
    if (a.exerciseDaysPerWeek < 3) 'Add a 15-minute walk on most days. Build up slowly.',
    if (a.dailyActivity == 2) 'Stand up and walk for two minutes every hour when you sit for long.',
    'Drink water through the day, and eat regular meals so your energy does not drop.',
    if (a.tiredOnWaking >= 2) 'Keep phones out of the bedroom at night and dim the lights an hour before sleep.',
  ];

  final message = switch (level) {
    FatigueLevel.good => 'Your energy looks good. Keep the habits that are working for you.',
    FatigueLevel.mild => 'Your energy seems a little low. Let\'s pay attention to your sleep, daily activity, and recovery.',
    FatigueLevel.moderate => 'You have been feeling tired quite often. Start with sleep and daily movement, and watch how you feel over the next few weeks.',
    FatigueLevel.high => 'You have been very tired for much of the time. Please see a doctor so the cause can be checked.',
  };

  return FatigueResult(
    score: score,
    level: level,
    persistent: persistent,
    recommendations: recs,
    needsDoctor: needsDoctor,
    message: persistent
        ? 'Tiredness that lasts 12 weeks or more should be checked by a doctor, whatever the score.'
        : message,
  );
}

/// Warning signs that need urgent care. If any is ticked, the app shows the emergency message first.
const urgentWarningSigns = <String>[
  'Chest pain or pressure',
  'Severe breathlessness, or breathlessness at rest',
  'Fainting, or nearly fainting',
  'New confusion, or being hard to wake',
  'Sudden weakness or numbness on one side, or trouble speaking',
];

const emergencyMessage =
    'Some of these signs can be serious. Please call 112 (emergency) now or go to the nearest hospital. Do not wait for the app.';
