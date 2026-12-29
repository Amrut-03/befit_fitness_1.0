import 'dart:async';
import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:fitness_app/core/accessibility/app_text_scaling.dart';
import 'package:fitness_app/core/routes/routes.dart';
import 'package:fitness_app/features/diet/domain/entities/diet_plan_entity.dart';
import 'package:fitness_app/features/diet/domain/entities/meal_entity.dart';
import 'package:fitness_app/features/diet/presentation/bloc/diet_bloc.dart';
import 'package:fitness_app/features/diet/presentation/bloc/diet_event.dart';
import 'package:fitness_app/features/diet/presentation/bloc/diet_state.dart';
import 'package:fitness_app/features/diet/presentation/pages/diet_planning_page.dart';
import 'package:fitness_app/features/food_item/domain/entities/food_items_entity.dart';
import 'package:fitness_app/features/food_item/presentation/bloc/food_item_bloc.dart';
import 'package:fitness_app/features/food_item/presentation/bloc/food_item_event.dart';
import 'package:fitness_app/features/food_item/presentation/bloc/food_item_state.dart';
import 'package:fitness_app/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import 'a11y.dart';
import 'pump_app.dart';

class _Diet extends MockBloc<DietEvent, DietState> implements DietBloc {}

class _Profile extends MockBloc<ProfileEvent, ProfileState>
    implements ProfileBloc {}

class _Foods extends MockBloc<FoodItemsEvent, FoodItemsState>
    implements FoodItemsBloc {}

const _egg = FoodItemEntity(
  id: 'f1',
  name: 'Egg',
  source: 'manual',
  calories: 78,
  protein: 6,
  carbs: 1,
  fat: 5,
  quantity: 1,
  unit: 'piece',
);

final _plan = DietPlanEntity(
  id: 'p1',
  name: 'Cut',
  meals: const [
    MealEntity(
      id: 'm1',
      name: 'Oats',
      calories: 150,
      protein: 5,
      carbs: 27,
      fat: 3,
      quantity: 40,
    ),
  ],
);

/// The test font draws every letter as a full square, about twice as wide as on
/// a phone, which overflows rows that fit in the app. Use the SDK's Roboto.
Future<void> _loadRoboto() async {
  final fonts =
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
      'material_fonts';
  final loader = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    final bytes = File('$fonts/Roboto-$weight.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

/// The picker rows' hidden tap ripple, reported by "picker rows show their tap
/// ripple". Without this, every test that picks a food would fail on it.
bool _hiddenInk(FlutterErrorDetails details) => details
    .exceptionAsString()
    .contains('ListTile background color or ink splashes may be invisible');

/// The unit menu's text style has no font family, so it always gets the wide
/// test font. "the unit menu fits its labels" checks it with real widths.
bool _unitMenuOverflow(FlutterErrorDetails details) =>
    details.exceptionAsString().contains('overflowed') &&
    details.toString().contains('DropdownButton');

/// Runs [body] ignoring only the errors that [ignored] matches.
Future<void> _ignoring(
  bool Function(FlutterErrorDetails) ignored,
  Future<void> Function() body,
) async {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (!ignored(details)) original?.call(details);
  };
  try {
    await body();
  } finally {
    FlutterError.onError = original;
  }
}

void main() {
  late _Diet diet;
  late _Foods foods;
  late StreamController<FoodItemsState> foodStates;

  setUpAll(() async {
    registerFallbackValue(LoadDietPlans());
    await _loadRoboto();
  });

  setUp(() {
    diet = _Diet();
    when(() => diet.state).thenReturn(DietState.initial());
    foods = _Foods();
    foodStates = StreamController<FoodItemsState>.broadcast();
  });

  tearDown(() => foodStates.close());

  /// Opens the plan page above a "Home" page, as the app does.
  Future<void> open(
    WidgetTester tester, {
    DietPlanEntity? existing,
    List<FoodItemEntity> items = const [_egg],
    ProfileState? profileState,
  }) async {
    whenListen(
      foods,
      foodStates.stream,
      initialState: FoodItemsState(items: items),
    );
    final profile = _Profile();
    when(() => profile.state).thenReturn(profileState ?? ProfileInitial());

    Widget stub(String text) => Scaffold(appBar: AppBar(), body: Text(text));
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, _) => stub('Home page')),
        GoRoute(
          path: Routes.planDiet,
          builder: (_, _) => PlanDietPage(existingPlan: existing),
        ),
        GoRoute(
          path: Routes.manualFoodEntry,
          builder: (_, _) => stub('Manual entry page'),
        ),
        GoRoute(
          path: Routes.barcodeScanner,
          builder: (_, _) => stub('Scanner page'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpRouterApp(
      router,
      wrap: (child) => MultiBlocProvider(
        providers: [
          BlocProvider<DietBloc>.value(value: diet),
          BlocProvider<ProfileBloc>.value(value: profile),
          BlocProvider<FoodItemsBloc>.value(value: foods),
        ],
        child: child,
      ),
    );
    unawaited(router.push(Routes.planDiet));
    await tester.pumpAndSettle();
    expect(find.byType(PlanDietPage), findsOneWidget);
  }

  final nameField = find.byType(TextField);

  Future<void> openPicker(WidgetTester tester) async {
    await tester.tap(find.text('Add Food'));
    await tester.pumpAndSettle();
    expect(find.text('Select Food items'), findsOneWidget);
  }

  /// Ticks Egg in the open picker and adds it to the plan.
  Future<void> addEgg(WidgetTester tester) async {
    expect(find.text('78 kcal · 1 piece'), findsOneWidget);
    await tester.tap(find.text('Egg'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add 1 food'));
    await tester.pumpAndSettle();
  }

  Future<void> pickEgg(WidgetTester tester) => _ignoring(_hiddenInk, () async {
    await openPicker(tester);
    await addEgg(tester);
  });

  Future<void> openQuantity(WidgetTester tester, String current) async {
    await tester.tap(find.text(current));
    await tester.pumpAndSettle();
    expect(find.text('Edit Quantity'), findsOneWidget);
  }

  /// The sheet's own field; the page's name field is behind it.
  Future<void> typeQuantity(WidgetTester tester, String text) async {
    await tester.enterText(
      find.descendant(of: find.byType(BottomSheet), matching: nameField),
      text,
    );
    await tester.pumpAndSettle();
  }

  /// A test that opens the quantity sheet.
  void testQuantity(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (t) => _ignoring(_unitMenuOverflow, () => body(t)));

  final update = find.widgetWithText(ElevatedButton, 'Update Quantity');

  Future<DietPlanEntity> save(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.save));
    await tester.pumpAndSettle();
    final events = verify(() => diet.add(captureAny())).captured;
    return events.whereType<SaveDietPlanEvent>().single.plan;
  }

  void expectNothingSaved() =>
      verifyNever(() => diet.add(any(that: isA<SaveDietPlanEvent>())));

  group('save', () {
    testWidgets('the Save icon stands out from the bar', (tester) async {
      await open(tester);

      final icon = tester
          .widget<RichText>(
            find.descendant(
              of: find.byIcon(Icons.save),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!
          .color!;
      final bar = tester
          .widget<Material>(
            find
                .descendant(
                  of: find.byType(AppBar),
                  matching: find.byType(Material),
                )
                .first,
          )
          .color!;

      expect(icon, isNot(bar));
      final l = [icon.computeLuminance(), bar.computeLuminance()]..sort();
      // WCAG minimum for icons.
      expect((l[1] + 0.05) / (l[0] + 0.05), greaterThanOrEqualTo(3));
    });

    for (final name in ['', '   ']) {
      testWidgets('name "$name" shows a message and saves nothing', (
        tester,
      ) async {
        await open(tester);
        await tester.enterText(nameField, name);
        await tester.tap(find.byIcon(Icons.save));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Give your plan a name first'), findsOneWidget);
        expect(find.byType(PlanDietPage), findsOneWidget);
        expectNothingSaved();
      });
    }

    testWidgets('saves a new plan with its foods and closes', (tester) async {
      await open(tester);
      await tester.enterText(nameField, ' Bulk ');
      await pickEgg(tester);

      final plan = await save(tester);
      expect(plan.name, 'Bulk');
      expect(plan.id, isNotEmpty);
      final meal = plan.meals.single;
      expect(meal.name, 'Egg');
      expect(
        (meal.quantity, meal.unit, meal.calories, meal.protein),
        (1, 'piece', 78, 6),
      );
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.text('Home page'), findsOneWidget);
    });

    testWidgets('saving an existing plan keeps its id', (tester) async {
      await open(tester, existing: _plan);
      await tester.enterText(nameField, 'Lean');

      final plan = await save(tester);
      expect((plan.id, plan.name), ('p1', 'Lean'));
      expect(plan.meals.single.quantity, 40);
    });
  });

  group('quantity', () {
    testWidgets('a picked "1 piece" food stays 1 piece', (tester) async {
      await open(tester);
      await pickEgg(tester);

      expect(find.text('1 piece'), findsOneWidget);
      expect(find.text('100 g'), findsNothing);
      expect(find.text('78'), findsOneWidget);
    });

    testQuantity('doubling the quantity doubles the calories', (tester) async {
      await open(tester);
      await tester.enterText(nameField, 'Bulk');
      await pickEgg(tester);
      await openQuantity(tester, '1 piece');
      await typeQuantity(tester, '2');
      expect(find.text('156.0 kcal'), findsOneWidget);
      await tester.tap(update);
      await tester.pumpAndSettle();
      expect(find.text('2 piece'), findsOneWidget);

      final meal = (await save(tester)).meals.single;
      expect((meal.quantity, meal.unit), (2, 'piece'));
      expect(
        (meal.calories, meal.protein, meal.carbs, meal.fat),
        (156, 12, 2, 10),
      );
    });

    testQuantity('a second edit scales from the edited amount', (tester) async {
      await open(tester);
      await pickEgg(tester);
      await openQuantity(tester, '1 piece');
      await typeQuantity(tester, '1,5');
      expect(find.text('117.0 kcal'), findsOneWidget);
      await tester.tap(update);
      await tester.pumpAndSettle();

      await openQuantity(tester, '1.5 piece');
      await typeQuantity(tester, '1');
      expect(find.text('78.0 kcal'), findsOneWidget);
    });

    for (final bad in ['0', '-1', '', 'abc', 'NaN']) {
      testQuantity('"$bad" is refused', (tester) async {
        await open(tester, existing: _plan);
        await openQuantity(tester, '40 g');
        await typeQuantity(tester, bad);

        expect(find.text('Enter a positive number'), findsOneWidget);
        expect(tester.widget<ElevatedButton>(update).onPressed, isNull);
      });
    }
  });

  group('leaving', () {
    final routes = <String, Future<void> Function(WidgetTester)>{
      'app bar back': (t) => t.tap(find.byIcon(Icons.arrow_back_ios)),
      'system back': (t) => t.binding.handlePopRoute(),
    };

    routes.forEach((name, back) {
      testWidgets('$name: no dialog without changes', (tester) async {
        await open(tester, existing: _plan);
        await back(tester);
        await tester.pumpAndSettle();

        expect(find.text('Discard changes?'), findsNothing);
        expect(find.text('Home page'), findsOneWidget);
      });

      testWidgets('$name: asks, keeps the edits, then discards', (
        tester,
      ) async {
        await open(tester, existing: _plan);
        await tester.enterText(nameField, 'Changed');
        await back(tester);
        await tester.pumpAndSettle();
        expect(find.text('Discard changes?'), findsOneWidget);

        await tester.tap(find.text('Keep editing'));
        await tester.pumpAndSettle();
        expect(find.byType(PlanDietPage), findsOneWidget);
        expect(find.text('Changed'), findsOneWidget);

        await back(tester);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();
        expect(find.byType(PlanDietPage), findsNothing);
        expect(find.text('Home page'), findsOneWidget);
        expectNothingSaved();
      });

      testWidgets('$name: asks after adding a food', (tester) async {
        await open(tester);
        await pickEgg(tester);
        await back(tester);
        await tester.pumpAndSettle();
        expect(find.text('Discard changes?'), findsOneWidget);
      });

      testWidgets('$name: asks after removing a food', (tester) async {
        await open(tester, existing: _plan);
        await tester.tap(find.byIcon(Icons.delete));
        await tester.pumpAndSettle();
        await back(tester);
        await tester.pumpAndSettle();
        expect(find.text('Discard changes?'), findsOneWidget);
      });
    });
  });

  group('profile not loaded', () {
    for (final state in [
      ProfileInitial(),
      ProfileLoading(),
      ProfileError('offline'),
    ]) {
      testWidgets('${state.runtimeType}: the plan can still be named', (
        tester,
      ) async {
        await open(tester, existing: _plan, profileState: state);

        expect(find.text('Diet Plan Name'), findsOneWidget);
        expect(nameField, findsOneWidget);
        // No goal is known, so none is shown (it was "150.0 / 0.0 kcal").
        expect(find.text('150.0 kcal'), findsOneWidget);
      });
    }
  });

  group('empty food picker', () {
    const targets = {
      'Add Manually': 'Manual entry page',
      'Scan Barcode': 'Scanner page',
    };
    targets.forEach((button, page) {
      testWidgets('$button opens its page and returns to the sheet', (
        tester,
      ) async {
        await open(tester, items: const []);
        await openPicker(tester);
        expect(find.text('No food items found'), findsOneWidget);

        await tester.tap(find.text(button));
        await tester.pumpAndSettle();
        expect(find.text(page), findsOneWidget);
        expect(find.text('Select Food items'), findsNothing);

        // The new food arrives while the other page is open.
        foodStates.add(const FoodItemsState(items: [_egg]));
        await _ignoring(_hiddenInk, () async {
          await tester.pump();
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();

          expect(find.text('Select Food items'), findsOneWidget);
          await addEgg(tester);
        });
        expect(find.text('1 piece'), findsOneWidget);
      });
    });

    testWidgets('fits at the largest text size', (tester) async {
      useLargestText(tester);
      await open(tester, items: const []);
      await openPicker(tester);
      expectNoOverflow(tester);
    });
  });

  testWidgets('picker rows show their tap ripple', (tester) async {
    await open(tester);
    await openPicker(tester);
    expect(tester.takeException(), isNull);
  });

  testQuantity('quantity sheet fits at the largest text size', (tester) async {
    useLargestText(tester);
    await open(tester, existing: _plan);
    await openQuantity(tester, '40 g');
    expectNoOverflow(tester);
  });

  for (final scale in [1.0, AppTextScaling.maxScale]) {
    testQuantity('the unit menu fits its labels at text size $scale', (
      tester,
    ) async {
      tester.setTextScale(scale);
      await open(tester, existing: _plan);
      await openQuantity(tester, '40 g');

      final menu = find.byType(DropdownButton<String>);
      final arrow = tester.widget<DropdownButton<String>>(menu).iconSize;
      final available = tester.getSize(menu).width - arrow;
      for (final label in ['g', 'ml', 'piece', 'slice', 'cup']) {
        final text = TextPainter(
          text: TextSpan(
            text: label,
            style: const TextStyle(fontFamily: 'Roboto', fontSize: 14),
          ),
          textDirection: TextDirection.ltr,
          textScaler: TextScaler.linear(scale),
        )..layout();
        addTearDown(text.dispose);
        expect(text.width, lessThanOrEqualTo(available), reason: label);
      }
    });
  }

  testWidgets('largest text size: no overflow', (tester) async {
    useLargestText(tester);
    await open(tester, existing: _plan);
    expectNoOverflow(tester);
  });

  testWidgets('meets accessibility guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, existing: _plan);
    await expectAccessible(tester, semantics);
  });
}
