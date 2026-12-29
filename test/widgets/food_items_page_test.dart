import 'package:bloc_test/bloc_test.dart';
import 'package:fitness_app/features/food_item/domain/entities/food_items_entity.dart';
import 'package:fitness_app/features/food_item/presentation/bloc/food_item_bloc.dart';
import 'package:fitness_app/features/food_item/presentation/bloc/food_item_event.dart';
import 'package:fitness_app/features/food_item/presentation/bloc/food_item_state.dart';
import 'package:fitness_app/features/food_item/presentation/pages/food_item_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'pump_app.dart';

class _Foods extends MockBloc<FoodItemsEvent, FoodItemsState>
    implements FoodItemsBloc {}

void main() {
  late _Foods foods;

  setUp(() => foods = _Foods());

  Future<void> pump(WidgetTester tester, FoodItemsState state) async {
    when(() => foods.state).thenReturn(state);
    await tester.pumpApp(
      BlocProvider<FoodItemsBloc>.value(
        value: foods,
        child: const FoodItemsPage(),
      ),
    );
    await tester.pumpForLoaders();
  }

  testWidgets('a failed load shows the error, and Retry loads again', (
    tester,
  ) async {
    await pump(
      tester,
      const FoodItemsState(error: 'Failed to load food items'),
    );
    expect(find.text('Failed to load food items'), findsOneWidget);
    expect(find.text('No Food Items'), findsNothing);
    verify(() => foods.add(const LoadFoodItems())).called(1); // on open

    await tester.tap(find.widgetWithText(ElevatedButton, 'Retry'));
    verify(() => foods.add(const LoadFoodItems())).called(1);
  });

  testWidgets('an error keeps foods that are already listed', (tester) async {
    await pump(
      tester,
      const FoodItemsState(
        items: [FoodItemEntity(id: 'f1', name: 'Rice', source: 'manual')],
        error: 'Failed to load food items',
      ),
    );
    expect(find.text('Rice'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('an empty list without an error is not a failure', (
    tester,
  ) async {
    await pump(tester, const FoodItemsState());
    expect(find.text('No Food Items'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });
}
