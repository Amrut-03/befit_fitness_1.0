import 'package:fitness_app/features/health_calculator/domain/entities/calculator_result_entity.dart';
import 'package:fitness_app/features/health_calculator/domain/repositories/health_calculator_repository.dart';
import 'package:fitness_app/features/health_calculator/domain/usecases/calculate_bmi.dart';
import 'package:fitness_app/features/health_calculator/domain/usecases/calculate_calories.dart';
import 'package:fitness_app/features/health_calculator/domain/usecases/calculate_protein.dart';
import 'package:fitness_app/features/health_calculator/domain/usecases/calculate_water_intake.dart';
import 'package:fitness_app/features/health_calculator/presentation/bloc/health_calculator_bloc.dart';
import 'package:fitness_app/features/health_calculator/presentation/pages/health_calculator_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:mocktail/mocktail.dart';

import 'a11y.dart';
import 'pump_app.dart';

class _Repo extends Mock implements HealthCalculatorRepository {}

void main() {
  late _Repo repo;

  setUpAll(
    () => registerFallbackValue(
      const CalculatorResultEntity(value: 0, title: '', description: ''),
    ),
  );

  setUp(() {
    repo = _Repo();
    when(() => repo.saveResult(any())).thenAnswer((_) async {});
    GetIt.instance.registerFactory(
      () => HealthCalculatorBloc(
        CalculateBMI(repo),
        CalculateWaterIntake(repo),
        CalculateProtein(repo),
        CalculateCalories(repo),
      ),
    );
  });

  tearDown(() => GetIt.instance.reset());

  /// Fills the fields in order and taps Calculate.
  Future<void> calculate(
    WidgetTester t,
    String type,
    List<String> values,
  ) async {
    await t.pumpApp(HealthCalculatorPage(type: type));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(values.length));
    for (final (i, v) in values.indexed) {
      await t.enterText(find.byType(TextField).at(i), v);
    }
    await t.ensureVisible(find.text('Calculate'));
    await t.tap(find.text('Calculate'));
    await t.pump(const Duration(milliseconds: 400));
  }

  double result() =>
      (verify(() => repo.saveResult(captureAny())).captured.single
              as CalculatorResultEntity)
          .value;

  testWidgets('protein asks for height and uses it', (t) async {
    // BMI 25 at 200 cm is 100 kg, so 110 kg count × 1.6.
    await calculate(t, 'Protein', ['140', '200']);
    expect(result(), 176);
  });

  testWidgets('accepts a comma as the decimal separator', (t) async {
    await calculate(t, 'BMI', ['72,5', '170']);
    expect(result(), 25.1);
  });

  const weight = 'Enter a weight between 30 and 250 kg';
  const height = 'Enter a height between 120 and 230 cm';
  const age = 'Enter an age between 18 and 100';
  for (final (type, values, message) in [
    ('Water Intake', ['29'], weight),
    ('BMI', ['70', '1.7'], height),
    ('Protein', ['251', '170'], weight),
    ('Protein', ['70', ''], height),
    ('Calories', ['70', '170', '17'], age),
    ('Calories', ['70', '170', '101'], age),
  ]) {
    testWidgets('$type refuses $values', (t) async {
      await calculate(t, type, values);
      expect(find.text(message), findsOneWidget);
      verifyNever(() => repo.saveResult(any()));
    });
  }

  for (final type in ['BMI', 'Water Intake', 'Protein', 'Calories']) {
    testWidgets('$type shows the medical note and fits the largest text', (
      t,
    ) async {
      useLargestText(t);
      await t.pumpApp(HealthCalculatorPage(type: type));
      await t.pumpAndSettle();
      expect(find.textContaining('not medical advice'), findsOneWidget);
      expectNoOverflow(t);
    });
  }
}
