import 'package:material_ui/material_ui.dart';

import 'fatigue_assessment.dart';
import 'health_assessment.dart';
import 'health_summary.dart';

/// Exercise, food, sleep and weekly-goal suggestions built from the results. Pure Dart, no network.
/// Suggestions are general and safe for most adults. They never promise fat loss from one area.

class ExerciseIdea {
  const ExerciseIdea({required this.name, required this.how, required this.icon, required this.why});

  final String name;
  final String how; // e.g. "20 min, 5 days a week"
  final IconData icon;
  final String why;
}

/// The body areas shown on the body map. Keys match the labels the user taps.
const mapAreas = <String>['Belly', 'Waist', 'Hips', 'Thighs', 'Arms', 'Chest'];

/// One short, honest tip for each area the user marked.
String areaTip(String area) => switch (area) {
      'Belly' || 'Waist' => 'Belly fat responds to overall fat loss, walking after meals and core work. Exercise cannot burn fat from one spot alone.',
      'Hips' || 'Thighs' => 'Leg and glute work (squats, step-ups) builds muscle in these areas. Fat loss still comes from the whole body.',
      'Arms' => 'Push-ups (or wall push-ups) and rows build the arms. Overall fat loss is what changes how they look.',
      'Chest' => 'Chest fat often reflects overall weight. Push-ups and steady cardio help over time.',
      _ => 'Keep a steady routine and check in again in a few weeks.',
    };

List<ExerciseIdea> exerciseIdeas({
  required BmiCategory? category,
  required ActivityLevel activity,
  required Set<String> areas,
  FatigueLevel? fatigue,
  bool isAdult = true,
}) {
  final ideas = <ExerciseIdea>[];
  final tired = fatigue == FatigueLevel.moderate || fatigue == FatigueLevel.high;

  if (!isAdult) {
    ideas.add(const ExerciseIdea(name: 'Play and active games', how: '60 min most days', icon: Icons.sports_soccer_rounded, why: 'Growing bodies need daily movement. Ask a doctor about the right amount.'));
    return ideas;
  }

  if (activity == ActivityLevel.low) {
    ideas.add(const ExerciseIdea(name: 'Daily walk', how: 'Start 15 min, build to 30 min', icon: Icons.directions_walk_rounded, why: 'The easiest way to start moving more.'));
    ideas.add(const ExerciseIdea(name: 'Chair sit-to-stand', how: '2 sets of 8, every day', icon: Icons.chair_alt_rounded, why: 'Builds leg strength with no equipment.'));
  } else {
    ideas.add(ExerciseIdea(
      name: 'Brisk walk',
      how: category == BmiCategory.overWeight || category == BmiCategory.obeseI || category == BmiCategory.obeseII ? '30 to 45 min, 5 days a week' : '30 min, 5 days a week',
      icon: Icons.directions_walk_rounded,
      why: 'Steady cardio helps heart health and weight control.',
    ));
  }

  if (category == BmiCategory.overWeight || category == BmiCategory.obeseI || category == BmiCategory.obeseII) {
    ideas.add(const ExerciseIdea(name: 'Cycling or swimming', how: '20 min, 2 to 3 days a week', icon: Icons.pedal_bike_rounded, why: 'Easy on the joints, good for the heart. Start slowly.'));
  }

  if (category == BmiCategory.underWeight) {
    ideas.add(const ExerciseIdea(name: 'Strength training', how: 'Bodyweight squats and push-ups, 2 days a week', icon: Icons.fitness_center_rounded, why: 'Builds muscle, which helps healthy weight gain.'));
  } else {
    ideas.add(const ExerciseIdea(name: 'Strength training', how: '2 short sessions a week', icon: Icons.fitness_center_rounded, why: 'Muscle burns more energy at rest and protects your joints.'));
  }

  if (areas.contains('Belly') || areas.contains('Waist')) {
    ideas.add(const ExerciseIdea(name: 'Core: plank and dead bug', how: 'Plank 10 to 20 sec, 3 rounds', icon: Icons.accessibility_new_rounded, why: 'Supports the back and posture. Core work does not burn belly fat alone.'));
  }
  if (areas.contains('Hips') || areas.contains('Thighs')) {
    ideas.add(const ExerciseIdea(name: 'Glute bridge and step-ups', how: '2 sets of 10 each', icon: Icons.directions_run_rounded, why: 'Strengthens the hips and thighs.'));
  }
  if (areas.contains('Arms') || areas.contains('Chest')) {
    ideas.add(const ExerciseIdea(name: 'Wall or knee push-ups', how: '2 sets of 8', icon: Icons.sports_gymnastics_rounded, why: 'Builds the chest, shoulders and arms at your own level.'));
  }

  if (tired) {
    ideas.insert(0, const ExerciseIdea(name: 'Gentle stretching or yoga', how: '10 to 15 min daily', icon: Icons.self_improvement_rounded, why: 'Your energy looks low, so keep effort light and build up slowly.'));
  }
  return ideas;
}

List<String> foodTips(BmiCategory? category) {
  switch (category) {
    case BmiCategory.underWeight:
      return ['Eat three regular meals and two snacks.', 'Add dal, paneer, eggs, nuts and curd.', 'Include some healthy fats such as nuts and ghee in small amounts.'];
    case BmiCategory.overWeight:
    case BmiCategory.obeseI:
    case BmiCategory.obeseII:
      return ['Fill half the plate with vegetables.', 'Switch sugary drinks for water or unsweetened tea.', 'Choose protein at each meal: dal, eggs, paneer, fish or chicken.', 'Keep fried snacks for occasional days.'];
    default:
      return ['Keep a balanced plate: vegetables, protein and whole grains.', 'Drink water through the day.', 'Eat slowly and stop when comfortably full.'];
  }
}

/// The weekly goals shown as progress rows.
class WeeklyGoal {
  const WeeklyGoal(this.label, this.target, this.unit);
  final String label;
  final int target;
  final String unit;
}

List<WeeklyGoal> weeklyGoals({required ActivityLevel activity, BmiCategory? category}) => [
      WeeklyGoal('Walks', activity == ActivityLevel.low ? 4 : 5, 'days'),
      const WeeklyGoal('Strength sessions', 2, 'sessions'),
      const WeeklyGoal('Nights with 7+ hours sleep', 5, 'nights'),
      WeeklyGoal('Days without sugary drinks', category == BmiCategory.overWeight || category == BmiCategory.obeseI || category == BmiCategory.obeseII ? 7 : 4, 'days'),
    ];

/// Simple sleep and water guidance.
const sleepTip = 'Aim for 7 to 9 hours. Keep the same bedtime and wake time, and put screens away 30 minutes before bed.';
const waterTip = 'About 2 litres a day, more in heat or when you are active, unless your doctor has given a different limit.';

/// What a goal weight means for BMI and time. Pace is a safe 0.25 to 0.5 kg a week.
class GoalPlan {
  const GoalPlan({
    required this.bmiNow,
    required this.bmiGoal,
    required this.categoryNow,
    required this.categoryGoal,
    required this.kgToChange,
    required this.weeksFast,
    required this.weeksSlow,
  });

  final double bmiNow;
  final double bmiGoal;
  final BmiCategory categoryNow;
  final BmiCategory categoryGoal;

  /// Positive means losing weight, negative means gaining.
  final double kgToChange;

  /// Weeks at 0.5 kg a week (the faster safe pace). Zero when there is no change.
  final int weeksFast;

  /// Weeks at 0.25 kg a week (the slower safe pace).
  final int weeksSlow;
}

GoalPlan goalPlan({required double heightCm, required double weightKg, required double goalKg}) {
  final change = weightKg - goalKg;
  final size = change.abs();
  return GoalPlan(
    bmiNow: bmiOf(weightKg: weightKg, heightCm: heightCm),
    bmiGoal: bmiOf(weightKg: goalKg, heightCm: heightCm),
    categoryNow: categoryOf(bmiOf(weightKg: weightKg, heightCm: heightCm)),
    categoryGoal: categoryOf(bmiOf(weightKg: goalKg, heightCm: heightCm)),
    kgToChange: change,
    weeksFast: size == 0 ? 0 : (size / 0.5).ceil(),
    weeksSlow: size == 0 ? 0 : (size / 0.25).ceil(),
  );
}
