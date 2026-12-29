import 'package:flutter_test/flutter_test.dart';

import 'package:fitness_app/features/onboarding/domain/utils/goal_calculator.dart';

void main() {
  group('GoalCalculator', () {
    test('returns expected step goals for each goal', () {
      expect(
        GoalCalculator.calculateStepGoal('Lose Weight', 'Moderate'),
        12000,
      );
      expect(
        GoalCalculator.calculateStepGoal('Build Muscle', 'Moderate'),
        8000,
      );
      expect(GoalCalculator.calculateStepGoal('Stay Fit', 'Moderate'), 10000);
      expect(
        GoalCalculator.calculateStepGoal('Improve Endurance', 'Moderate'),
        15000,
      );
      expect(
        GoalCalculator.calculateStepGoal('Unknown Goal', 'Moderate'),
        10000,
      );
    });

    test('calculates daily calories for a sedentary male', () {
      final result = GoalCalculator.calculateDailyCalories(
        gender: 'Male',
        weight: 70,
        height: 175,
        age: 25,
        activityLevel: 'Sedentary',
      );

      expect(result, 2009);
    });

    test('calculates daily calories for a moderately active female', () {
      final result = GoalCalculator.calculateDailyCalories(
        gender: 'Female',
        weight: 60,
        height: 165,
        age: 30,
        activityLevel: 'Moderate',
      );

      expect(result, 2046);
    });
  });

  group('dailyGoals', () {
    DailyGoals goals({
      String goal = 'Stay Fit',
      String gender = 'Male',
      double weight = 70,
      double height = 175,
      int age = 25,
      String activity = 'Active',
    }) => GoalCalculator.dailyGoals(
      goal: goal,
      gender: gender,
      weight: weight,
      height: height,
      age: age,
      activityLevel: activity,
    );

    void expectGoals(
      DailyGoals g, {
      required int calories,
      required int protein,
      required int carbs,
      required int fat,
    }) => expect(
      (g.calories, g.protein, g.carbs, g.fat),
      (calories, protein, carbs, fat),
    );

    test('man, 70 kg, 170 cm, 22, Lightly Active, Lose Weight', () {
      final g = goals(
        goal: 'Lose Weight',
        height: 170,
        age: 22,
        activity: 'Lightly Active',
      );
      // (700 + 1062.5 - 110 + 5) × 1.375 = 2279; 70 × 1.8 = 126 g.
      expectGoals(g, calories: 2279, protein: 126, carbs: 273, fat: 76);
      expect(g.steps, 12000);
    });

    test('woman, 45 kg, 155 cm, 25, Active', () {
      // (450 + 968.75 - 125 - 161) × 1.725 = 1954; 45 × 1.6 = 72 g.
      expectGoals(
        goals(gender: 'Female', weight: 45, height: 155),
        calories: 1954,
        protein: 72,
        carbs: 270,
        fat: 65,
      );
    });

    test('woman, 35 kg, 140 cm, 75, Sedentary gets the 1200 floor', () {
      // The formula gives 827 kcal.
      expectGoals(
        goals(
          gender: 'Female',
          weight: 35,
          height: 140,
          age: 75,
          activity: 'Sedentary',
        ),
        calories: 1200,
        protein: 56,
        carbs: 154,
        fat: 40,
      );
    });

    test('the calorie floor depends on gender', () {
      int smallest(String gender) => goals(
        gender: gender,
        weight: 30,
        height: 120,
        age: 100,
        activity: 'Sedentary',
      ).calories;
      expect(smallest('Male'), 1500);
      expect(smallest('Female'), 1200);
      expect(smallest('Prefer Not To Say'), 1350);
      expect(smallest(''), 1350);
    });

    test('macros add up to the calories for every accepted body', () {
      // Each macro is rounded to a gram: at most 0.5 × (4 + 4 + 9) kcal off.
      for (final goal in ['Lose Weight', 'Build Muscle', 'Stay Fit']) {
        for (final gender in ['Male', 'Female', 'Prefer Not To Say']) {
          for (final activity in ['Sedentary', 'Athlete']) {
            for (final weight in [30.0, 45.0, 70.0, 132.0, 250.0]) {
              for (final height in [120.0, 150.0, 175.0, 230.0]) {
                for (final age in [18, 60, 100]) {
                  final g = goals(
                    goal: goal,
                    gender: gender,
                    activity: activity,
                    weight: weight,
                    height: height,
                    age: age,
                  );
                  final body =
                      '$goal $gender $activity $weight kg $height cm $age';
                  expect(g.carbs, greaterThanOrEqualTo(0), reason: body);
                  expect(
                    g.protein * 4 + g.carbs * 4 + g.fat * 9,
                    closeTo(g.calories, 8.5),
                    reason: body,
                  );
                }
              }
            }
          }
        }
      }
    });
  });

  group('proteinGrams', () {
    double protein(double weight, {double? height, String goal = 'Stay Fit'}) =>
        GoalCalculator.proteinGrams(weight: weight, height: height, goal: goal);

    test('grams per kg by goal', () {
      const perKg = {
        'Lose Weight': 1.8,
        'Fat Loss': 1.8,
        'Build Muscle': 2.0,
        'Improve Strength': 2.0,
        'Muscle Gain': 2.0,
        'Stay Fit': 1.6,
        'Maintain': 1.6,
        'Fitness Goal': 1.6,
      };
      perKg.forEach((goal, factor) {
        expect(protein(100, goal: goal), closeTo(100 * factor, 0.001));
      });
    });

    test('is continuous at BMI 25, then rises a quarter as fast', () {
      // BMI 25 at 200 cm is 100 kg.
      expect(protein(100, height: 200), closeTo(160, 0.001));
      expect(protein(99.99, height: 200), closeTo(160, 0.02));
      expect(protein(100.01, height: 200), closeTo(160, 0.02));
      expect(protein(104, height: 200), closeTo(161.6, 0.001));
    });

    test('an unknown height counts the full weight', () {
      expect(protein(140), closeTo(224, 0.001));
      expect(protein(140, height: 0), closeTo(224, 0.001));
    });
  });

  group('ProfileLimits', () {
    void edges(bool Function(num?) valid, num min, num max) {
      expect(valid(min), isTrue);
      expect(valid(max), isTrue);
      expect(valid(min - 0.1), isFalse);
      expect(valid(max + 0.1), isFalse);
      expect(valid(0), isFalse);
      expect(valid(null), isFalse);
    }

    test('age 18-100', () => edges(ProfileLimits.isValidAge, 18, 100));
    test('weight 30-250', () => edges(ProfileLimits.isValidWeight, 30, 250));
    test('height 120-230', () => edges(ProfileLimits.isValidHeight, 120, 230));

    test('a minor has a known age under 18', () {
      expect(ProfileLimits.isMinor(0), isFalse, reason: '0 is unknown');
      expect(ProfileLimits.isMinor(1), isTrue);
      expect(ProfileLimits.isMinor(17), isTrue);
      expect(ProfileLimits.isMinor(18), isFalse);
    });
  });
}
