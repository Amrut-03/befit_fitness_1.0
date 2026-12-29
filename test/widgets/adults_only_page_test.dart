import 'package:bloc_test/bloc_test.dart';
import 'package:fitness_app/core/routes/routes.dart';
import 'package:fitness_app/features/auth/domain/entities/user_entity.dart';
import 'package:fitness_app/features/auth/domain/usecases/get_current_user.dart';
import 'package:fitness_app/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:fitness_app/features/profile/presentation/pages/adults_only_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import '../features/profile/profile_fixture.dart';
import 'a11y.dart';
import 'pump_app.dart';

class _Auth extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

class _CurrentUser extends Mock implements GetCurrentUser {}

void main() {
  late _Auth auth;
  final profile = testProfile(age: 16);

  setUp(() {
    auth = _Auth();
    when(() => auth.state).thenReturn(const AuthInitial());
    final user = _CurrentUser();
    when(
      () => user(),
    ).thenAnswer((_) async => const UserEntity(uid: 'alice', isGuest: false));
    GetIt.instance.registerSingleton<GetCurrentUser>(user);
  });

  tearDown(() => GetIt.instance.reset());

  Future<void> pump(
    WidgetTester t, {
    Locale locale = const Locale('en'),
  }) async {
    await t.pumpApp(
      BlocProvider<AuthBloc>.value(
        value: auth,
        child: AdultsOnlyPage(profile: profile),
      ),
      locale: locale,
    );
    await t.pumpAndSettle();
  }

  testWidgets('"Correct my age" opens Edit Profile with the profile', (
    t,
  ) async {
    Object? extra;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => AdultsOnlyPage(profile: profile),
        ),
        GoRoute(
          path: Routes.editProfile,
          builder: (_, state) {
            extra = state.extra;
            return const Text('EDIT');
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await t.pumpRouterApp(
      router,
      wrap: (child) => BlocProvider<AuthBloc>.value(value: auth, child: child),
    );
    await t.pumpAndSettle();

    await t.tap(find.text('Correct my age'));
    await t.pumpAndSettle();
    expect(find.text('EDIT'), findsOneWidget);
    expect(extra, profile);
  });

  testWidgets('logs out after confirmation', (t) async {
    await pump(t);
    await t.tap(find.text('Logout'));
    await t.pumpAndSettle();
    verifyNever(() => auth.add(const AuthLogoutRequested()));

    await t.tap(find.widgetWithText(ElevatedButton, 'Logout'));
    await t.pumpAndSettle();
    verify(() => auth.add(const AuthLogoutRequested())).called(1);
  });

  testWidgets('deletes the account after confirmation', (t) async {
    await pump(t);
    await t.tap(find.byIcon(Icons.delete_forever));
    await t.pumpAndSettle();
    verifyNever(() => auth.add(const AuthDeleteRequested()));

    await t.tap(find.widgetWithText(ElevatedButton, 'Delete'));
    await t.pumpAndSettle();
    verify(() => auth.add(const AuthDeleteRequested())).called(1);
  });

  testWidgets('meets accessibility guidelines', (t) async {
    final semantics = t.ensureSemantics();
    await pump(t);
    await expectAccessible(t, semantics);
  });

  for (final code in ['en', 'hi', 'mr']) {
    testWidgets('largest text size in $code: no overflow', (t) async {
      useLargestText(t);
      await pump(t, locale: Locale(code));
      expectNoOverflow(t);
    });
  }
}
