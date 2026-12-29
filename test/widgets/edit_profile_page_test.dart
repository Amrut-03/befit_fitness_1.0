import 'dart:async';

import 'package:fitness_app/core/l10n/l10n.dart';
import 'package:fitness_app/core/l10n/profile_labels.dart';
import 'package:fitness_app/features/profile/domain/entities/profile_entity.dart';
import 'package:fitness_app/features/profile/domain/usecases/get_profile.dart';
import 'package:fitness_app/features/profile/domain/usecases/update_profile.dart';
import 'package:fitness_app/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:fitness_app/features/profile/presentation/pages/edit_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../features/profile/profile_fixture.dart';
import 'a11y.dart';
import 'pump_app.dart';

class _Get extends Mock implements GetProfile {}

class _Update extends Mock implements UpdateProfile {}

void main() {
  late _Get get;
  late _Update update;

  setUpAll(() => registerFallbackValue(testProfile()));

  setUp(() {
    get = _Get();
    update = _Update();
    when(() => get()).thenAnswer((_) async => testProfile());
    when(() => update(any())).thenAnswer((_) async {});
  });

  /// Opens Edit Profile from another page, so closing it can be seen.
  Future<void> open(
    WidgetTester t, {
    ProfileEntity? profile,
    Locale locale = const Locale('en'),
  }) async {
    final edited = profile ?? testProfile();
    final bloc = ProfileBloc(get, update);
    addTearDown(bloc.close);
    await t.pumpApp(
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => BlocProvider.value(
                value: bloc,
                child: EditProfilePage(profile: edited),
              ),
            ),
          ),
          child: const Text('OPEN'),
        ),
      ),
      locale: locale,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('OPEN'));
    await t.pumpAndSettle();
    expect(find.byType(EditProfilePage), findsOneWidget);
  }

  // Name, weight, height, age.
  Finder field(int i) => find.byType(TextField).at(i);

  Future<void> save(WidgetTester t) async {
    await t.ensureVisible(find.text('Save Profile'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save Profile'));
    await t.pump();
  }

  ProfileEntity saved() =>
      verify(() => update(captureAny())).captured.single as ProfileEntity;

  testWidgets('saving unchanged keeps decimals and closes the page', (t) async {
    await open(t, profile: testProfile(weight: 72.25, height: 170.5));
    expect(find.text('72.25'), findsOneWidget);
    expect(find.text('170.5'), findsOneWidget);

    await save(t);
    await t.pumpAndSettle();

    final p = saved();
    expect((p.weight, p.height, p.age), (72.25, 170.5, 22));
    expect(find.byType(EditProfilePage), findsNothing);
  });

  testWidgets('accepts "72,5" and saves goals for the new body', (t) async {
    await open(t);
    await t.enterText(field(1), '72,5');
    await save(t);
    await t.pumpAndSettle();

    final p = saved();
    expect(p.weight, 72.5);
    // (725 + 1062.5 - 110 + 5) × 1.375. BMI 25 is 72.25 kg, so 72.3125 kg
    // count: 130 g.
    expect((p.dailyCalorieGoal, p.proteinGoal), (2313, 130));
  });

  testWidgets('stays open until the save finishes', (t) async {
    final gate = Completer<void>();
    when(() => update(any())).thenAnswer((_) => gate.future);
    await open(t);

    await save(t);
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(EditProfilePage), findsOneWidget);
    await t.tap(find.text('Save Profile'));
    verify(() => update(any())).called(1);

    gate.complete();
    await t.pumpAndSettle();
    expect(find.byType(EditProfilePage), findsNothing);
  });

  testWidgets('a failed save keeps the page and the edits; retry works', (
    t,
  ) async {
    when(() => update(any())).thenThrow(StateError('denied'));
    await open(t);
    await t.enterText(field(1), '80');
    await save(t);
    await t.pumpAndSettle();

    expect(find.byType(EditProfilePage), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('80'), findsOneWidget);

    clearInteractions(update);
    when(() => update(any())).thenAnswer((_) async {});
    // Wait until the message no longer covers the button.
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await save(t);
    await t.pumpAndSettle();
    expect(saved().weight, 80);
    expect(find.byType(EditProfilePage), findsNothing);
  });

  group('ranges', () {
    const weight = 'Enter a weight between 30 and 250 kg';
    const height = 'Enter a height between 120 and 230 cm';
    const age = 'Enter an age between 18 and 100';
    for (final (index, text, message) in [
      (1, '29.9', weight),
      (1, '250.1', weight),
      (1, '', weight),
      (1, 'abc', weight),
      (2, '119.9', height),
      (2, '230,5', height),
      (3, '17', age),
      (3, '101', age),
      (3, '', age),
    ]) {
      testWidgets('"$text" is refused: $message', (t) async {
        await open(t);
        await t.enterText(field(index), text);
        await save(t);
        await t.pump(const Duration(milliseconds: 300));

        expect(find.text(message), findsOneWidget);
        verifyNever(() => update(any()));
        expect(find.byType(EditProfilePage), findsOneWidget);
      });
    }

    for (final (w, h, a) in [('30', '120', '18'), ('250', '230', '100')]) {
      testWidgets('$w kg, $h cm, $a years is accepted', (t) async {
        await open(t);
        await t.enterText(field(1), w);
        await t.enterText(field(2), h);
        await t.enterText(field(3), a);
        await save(t);
        await t.pumpAndSettle();

        final p = saved();
        expect(
          (p.weight, p.height, p.age),
          (double.parse(w), double.parse(h), double.parse(a)),
        );
      });
    }
  });

  testWidgets('gender and activity level can be changed', (t) async {
    await open(t);
    await t.ensureVisible(find.text('Prefer Not To Say'));
    await t.tap(find.text('Prefer Not To Say'));
    await t.ensureVisible(find.text('Lightly Active'));
    await t.pumpAndSettle();
    await t.tap(find.text('Lightly Active'));
    await t.pumpAndSettle();
    await t.tap(find.text('Athlete').last);
    await t.pumpAndSettle();
    await save(t);
    await t.pumpAndSettle();

    final p = saved();
    expect(p.gender, 'Prefer Not To Say');
    expect(p.activityLevel, 'Athlete');
    // (700 + 1062.5 - 110 - 78) × 1.9
    expect(p.dailyCalorieGoal, 2992);
  });

  testWidgets('an activity level the list lacks is kept', (t) async {
    await open(t, profile: testProfile(activityLevel: 'Moderate'));
    await save(t);
    await t.pumpAndSettle();
    expect(saved().activityLevel, 'Moderate');
  });

  testWidgets('meets accessibility guidelines', (t) async {
    final semantics = t.ensureSemantics();
    await open(t);
    await expectAccessible(t, semantics);
  });

  for (final code in ['en', 'hi', 'mr']) {
    testWidgets('largest text size in $code: no overflow, whole gender row', (
      t,
    ) async {
      useLargestText(t);
      await open(t, locale: Locale(code));
      final l10n = lookupAppLocalizations(Locale(code));
      for (final gender in ['Male', 'Female', 'Prefer Not To Say']) {
        await t.ensureVisible(find.text(genderLabel(l10n, gender)));
      }
      await t.pumpAndSettle();
      expectNoOverflow(t);
    });
  }
}
