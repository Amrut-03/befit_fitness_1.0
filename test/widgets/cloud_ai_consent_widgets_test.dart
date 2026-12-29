import 'package:bloc_test/bloc_test.dart';
import 'package:fitness_app/core/ai/cloud_ai_consent.dart';
import 'package:fitness_app/core/config/app_config.dart';
import 'package:fitness_app/core/l10n/locale_cubit.dart';
import 'package:fitness_app/core/widgets/cloud_ai_consent_card.dart';
import 'package:fitness_app/features/ai_insights/data/datasources/local/ai_insights_local_datasource.dart';
import 'package:fitness_app/features/ai_insights/data/datasources/remote/ai_insights_remote_datasource.dart';
import 'package:fitness_app/features/ai_insights/data/models/ai_insight_model.dart';
import 'package:fitness_app/features/ai_insights/data/repositories/ai_insights_repository_impl.dart';
import 'package:fitness_app/features/ai_insights/domain/usecases/generate_ai_insights.dart';
import 'package:fitness_app/features/ai_insights/presentation/bloc/ai_insights_bloc.dart';
import 'package:fitness_app/features/ai_insights/presentation/widgets/ai_insights_section.dart';
import 'package:fitness_app/features/auth/domain/entities/user_entity.dart';
import 'package:fitness_app/features/auth/domain/usecases/get_current_user.dart';
import 'package:fitness_app/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:fitness_app/features/health/presentation/bloc/health_bloc.dart';
import 'package:fitness_app/features/health/presentation/bloc/health_event.dart';
import 'package:fitness_app/features/health/presentation/bloc/health_state.dart';
import 'package:fitness_app/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:fitness_app/features/profile/presentation/widgets/profile_settings_section.dart';
import 'package:fitness_app/features/streak/presentation/bloc/streak_bloc.dart';
import 'package:fitness_app/features/streak/presentation/bloc/streak_event.dart';
import 'package:fitness_app/features/streak/presentation/bloc/streak_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:mocktail/mocktail.dart';

import '../core/ai/fake_cloud_ai_consent.dart';
import '../features/profile/profile_fixture.dart';
import 'a11y.dart';
import 'fake_url_launcher.dart';
import 'pump_app.dart';

class _Remote extends Mock implements AIInsightsRemoteDatasource {}

class _Profile extends MockBloc<ProfileEvent, ProfileState>
    implements ProfileBloc {}

class _Health extends MockBloc<HealthEvent, HealthState>
    implements HealthBloc {}

class _Streak extends MockBloc<StreakEvent, StreakState>
    implements StreakBloc {}

class _Auth extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

class _Locale extends MockCubit<Locale?> implements LocaleCubit {}

class _CurrentUser extends Mock implements GetCurrentUser {}

void main() {
  late CloudAiConsentStore store;

  /// Pumps [child] in a scrollable page with a real consent cubit.
  Future<void> pump(
    WidgetTester t,
    Widget child, {
    bool allowed = false,
    Locale locale = const Locale('en'),
  }) async {
    store = await consentStore(allowed: allowed);
    await t.pumpApp(
      BlocProvider(
        create: (_) => CloudAiConsentCubit(store),
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
      locale: locale,
    );
    await t.pumpForLoaders();
  }

  group('AI insights on Home', () {
    late _Remote remote;

    Future<int> requests() async => verify(
      () => remote.generateInsights(
        steps: any(named: 'steps'),
        calories: any(named: 'calories'),
        streak: any(named: 'streak'),
        bmi: any(named: 'bmi'),
      ),
    ).callCount;

    void verifyNothingSent() => verifyNever(
      () => remote.generateInsights(
        steps: any(named: 'steps'),
        calories: any(named: 'calories'),
        streak: any(named: 'streak'),
        bmi: any(named: 'bmi'),
      ),
    );

    Future<void> pumpSection(WidgetTester t, {bool allowed = false}) async {
      remote = _Remote();
      when(
        () => remote.generateInsights(
          steps: any(named: 'steps'),
          calories: any(named: 'calories'),
          streak: any(named: 'streak'),
          bmi: any(named: 'bmi'),
        ),
      ).thenAnswer(
        (_) async => const [
          AIInsightModel(title: 'Nice', message: 'Keep walking', emoji: '🔥'),
        ],
      );
      final profile = _Profile();
      when(() => profile.state).thenReturn(ProfileLoaded(testProfile()));
      final health = _Health();
      when(() => health.state).thenReturn(const HealthError(message: ''));
      final streak = _Streak();
      when(() => streak.state).thenReturn(StreakState.initial());

      await pump(
        t,
        MultiBlocProvider(
          providers: [
            BlocProvider<ProfileBloc>.value(value: profile),
            BlocProvider<HealthBloc>.value(value: health),
            BlocProvider<StreakBloc>.value(value: streak),
            BlocProvider(
              create: (_) => AIInsightsBloc(
                GenerateAIInsights(
                  AIInsightsRepositoryImpl(
                    remoteDatasource: remote,
                    localDatasource: AIInsightsLocalDatasource(MemoryBox()),
                    consent: store,
                    currentUid: () => 'alice',
                    now: () => DateTime(2026, 12, 29, 9),
                  ),
                ),
              ),
            ),
          ],
          child: const AIInsightsSection(),
        ),
        allowed: allowed,
      );
    }

    testWidgets('asks first, then loads once it is turned on', (t) async {
      await pumpSection(t);

      expect(find.byType(CloudAiConsentCard), findsOneWidget);
      expect(find.textContaining('Health Connect'), findsOneWidget);
      verifyNothingSent();

      await t.ensureVisible(find.text('Turn on'));
      await t.pump();
      await t.tap(find.text('Turn on'));
      await t.pumpForLoaders();

      expect(store.isAllowed, isTrue);
      expect(find.byType(CloudAiConsentCard), findsNothing);
      expect(find.text('Keep walking'), findsOneWidget);
      expect(await requests(), 1);
    });

    testWidgets('loads without asking when already on', (t) async {
      await pumpSection(t, allowed: true);

      expect(find.byType(CloudAiConsentCard), findsNothing);
      expect(find.text('Keep walking'), findsOneWidget);
      expect(await requests(), 1);
    });
  });

  group('CloudAiConsentCard', () {
    testWidgets('links to the privacy policy without giving consent', (
      t,
    ) async {
      final opened = mockUrlLauncher(t);
      await pump(t, const CloudAiConsentCard());

      await t.tap(find.text('Privacy Policy'));
      await t.pumpForLoaders();

      expect(opened, [AppConfig.privacyPolicyUrl]);
      expect(store.isAllowed, isFalse);
    });

    testWidgets('meets accessibility guidelines', (t) async {
      final semantics = t.ensureSemantics();
      await pump(t, const CloudAiConsentCard());
      await expectAccessible(t, semantics);
    });

    for (final code in ['en', 'hi', 'mr']) {
      testWidgets('largest text size in $code: no overflow', (t) async {
        useLargestText(t);
        await pump(t, const CloudAiConsentCard(), locale: Locale(code));
        expectNoOverflow(t);
      });
    }
  });

  group('Profile settings', () {
    setUp(() {
      final user = _CurrentUser();
      when(
        () => user(),
      ).thenAnswer((_) async => const UserEntity(uid: 'alice', isGuest: false));
      GetIt.instance.registerSingleton<GetCurrentUser>(user);
    });

    tearDown(() => GetIt.instance.reset());

    Future<void> pumpSettings(
      WidgetTester t, {
      bool allowed = false,
      Locale locale = const Locale('en'),
    }) {
      final auth = _Auth();
      when(() => auth.state).thenReturn(const AuthInitial());
      final language = _Locale();
      when(() => language.state).thenReturn(null);
      return pump(
        t,
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: auth),
            BlocProvider<LocaleCubit>.value(value: language),
          ],
          child: ProfileSettingsSection(profile: testProfile()),
        ),
        allowed: allowed,
        locale: locale,
      );
    }

    testWidgets('the switch turns cloud AI off and on', (t) async {
      await pumpSettings(t, allowed: true);
      expect(t.widget<Switch>(find.byType(Switch)).value, isTrue);

      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      expect(store.isAllowed, isFalse);
      expect(t.widget<Switch>(find.byType(Switch)).value, isFalse);

      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      expect(store.isAllowed, isTrue);
    });

    testWidgets('links to the privacy policy', (t) async {
      final opened = mockUrlLauncher(t);
      await pumpSettings(t);

      await t.tap(find.text('Privacy Policy'));
      await t.pumpForLoaders();
      expect(opened, [AppConfig.privacyPolicyUrl]);
    });

    for (final code in ['en', 'hi', 'mr']) {
      testWidgets('largest text size in $code: no overflow', (t) async {
        useLargestText(t);
        await pumpSettings(t, locale: Locale(code));
        expectNoOverflow(t);
      });
    }
  });
}
