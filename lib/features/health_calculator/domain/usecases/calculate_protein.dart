import 'package:fitness_app/core/l10n/l10n.dart';
import 'package:fitness_app/features/health_calculator/domain/repositories/health_calculator_repository.dart';
import 'package:fitness_app/features/onboarding/domain/utils/goal_calculator.dart';

import '../entities/calculator_result_entity.dart';

class CalculateProtein {
  final HealthCalculatorRepository repository;

  CalculateProtein(this.repository);

  Future<CalculatorResultEntity> call({
    required double weight,

    double? height,

    required String goal,
  }) async {
    final protein = GoalCalculator.proteinGrams(
      weight: weight,
      height: height,
      goal: goal,
    );

    final result = CalculatorResultEntity(
      value: double.parse(protein.toStringAsFixed(0)),

      title: AppLocale.l10n.calcProteinResult,

      description: AppLocale.l10n.calcProteinDescription,
    );

    await repository.saveResult(result);

    return result;
  }
}
