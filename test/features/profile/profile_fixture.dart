import 'package:fitness_app/features/profile/data/models/profile_model.dart';

/// A valid adult profile: man, 70 kg, 170 cm, 22, Lightly Active, Lose
/// Weight. The default goals are the ones an older version stored.
ProfileModel testProfile({
  String name = 'Amrut',
  double weight = 70,
  double height = 170,
  double age = 22,
  String gender = 'Male',
  String goal = 'Lose Weight',
  String activityLevel = 'Lightly Active',
  int calories = 2279,
  int protein = 228,
  int carbs = 171,
  int fat = 76,
}) => ProfileModel(
  name: name,
  email: 'a@example.com',
  goal: goal,
  streak: 3,
  weight: weight,
  height: height,
  age: age,
  gender: gender,
  dailyStepGoal: 12000,
  dailyCalorieGoal: calories,
  proteinGoal: protein,
  carbsGoal: carbs,
  fatGoal: fat,
  activityLevel: activityLevel,
);
