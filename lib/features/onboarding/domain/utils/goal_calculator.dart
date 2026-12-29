import 'dart:math';

/// What BeFit accepts for a body profile. The formulas below were derived
/// from adults, so BeFit is for people aged 18 and over.
abstract final class ProfileLimits {
  static const double minAge = 18;
  static const double maxAge = 100;
  static const double minWeight = 30;
  static const double maxWeight = 250;
  static const double minHeight = 120;
  static const double maxHeight = 230;

  static bool isValidAge(num? v) => v != null && v >= minAge && v <= maxAge;

  static bool isValidWeight(num? v) =>
      v != null && v >= minWeight && v <= maxWeight;

  static bool isValidHeight(num? v) =>
      v != null && v >= minHeight && v <= maxHeight;

  /// True for a known age under 18. 0 means the age isn't known.
  static bool isMinor(num age) => age > 0 && age < minAge;
}

/// The daily targets derived from a profile.
class DailyGoals {
  const DailyGoals({
    required this.steps,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  final int steps;
  final int calories;
  final int protein;
  final int carbs;
  final int fat;
}

/// The one place daily goals and protein targets are calculated. Onboarding,
/// Edit Profile, stored profiles and the protein calculator all use it.
abstract final class GoalCalculator {
  static DailyGoals dailyGoals({
    required String goal,
    required String gender,
    required double weight,
    required double height,
    required int age,
    required String activityLevel,
  }) {
    final calories = calculateDailyCalories(
      gender: gender,
      weight: weight,
      height: height,
      age: age,
      activityLevel: activityLevel,
    );
    final protein = proteinGrams(weight: weight, height: height, goal: goal);
    final fat = calories * _fatShare(goal) / 9;
    // Carbs take what's left, so the macros add up to the calorie goal.
    final carbs = max(0, (calories - protein * 4 - fat * 9) / 4);

    return DailyGoals(
      steps: calculateStepGoal(goal, activityLevel),
      calories: calories,
      protein: protein.round(),
      carbs: carbs.round(),
      fat: fat.round(),
    );
  }

  static int calculateStepGoal(String goal, String activityLevel) =>
      switch (goal) {
        'Lose Weight' => 12000,
        'Build Muscle' || 'Improve Strength' => 8000,
        'Improve Endurance' => 15000,
        _ => 10000,
      };

  /// Maintenance calories (Mifflin-St Jeor × activity), never below
  /// [calorieFloor].
  static int calculateDailyCalories({
    required String gender,
    required double weight,
    required double height,
    required int age,
    required String activityLevel,
  }) {
    final base = (10 * weight) + (6.25 * height) - (5 * age);
    final bmr = switch (gender) {
      'Male' => base + 5,
      'Female' => base - 161,
      _ => base - 78,
    };
    final multiplier = switch (activityLevel) {
      'Sedentary' => 1.2,
      'Lightly Active' || 'Light' => 1.375,
      'Active' => 1.725,
      'Athlete' => 1.9,
      _ => 1.55,
    };

    return max((bmr * multiplier).round(), calorieFloor(gender));
  }

  /// The lowest daily calorie goal BeFit suggests. Eating less than this
  /// needs medical supervision.
  static int calorieFloor(String gender) => switch (gender) {
    'Male' => 1500,
    'Female' => 1200,
    _ => 1350,
  };

  /// Daily protein: 1.6 to 2.0 g per kg depending on [goal], which takes the
  /// names used by profiles and by the protein calculator.
  ///
  /// With a [height], only a quarter of the weight above BMI 25 counts, since
  /// protein needs follow lean mass rather than body fat.
  static double proteinGrams({
    required double weight,
    double? height,
    required String goal,
  }) {
    final gramsPerKg = switch (goal) {
      'Lose Weight' || 'Fat Loss' => 1.8,
      'Build Muscle' || 'Improve Strength' || 'Muscle Gain' => 2.0,
      _ => 1.6,
    };

    var counted = weight;
    if (height != null && height > 0) {
      final reference = 25 * pow(height / 100, 2);
      if (weight > reference) {
        counted = reference + 0.25 * (weight - reference);
      }
    }
    return counted * gramsPerKg;
  }

  static double _fatShare(String goal) => switch (goal) {
    'Build Muscle' || 'Improve Strength' || 'Improve Endurance' => 0.25,
    _ => 0.30,
  };
}
