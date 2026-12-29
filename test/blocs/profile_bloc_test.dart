import 'package:bloc_test/bloc_test.dart';
import 'package:fitness_app/features/profile/domain/usecases/get_profile.dart';
import 'package:fitness_app/features/profile/domain/usecases/update_profile.dart';
import 'package:fitness_app/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../features/profile/profile_fixture.dart';

class _Get extends Mock implements GetProfile {}

class _Update extends Mock implements UpdateProfile {}

void main() {
  late _Get get;
  late _Update update;
  final before = testProfile();
  final after = testProfile(weight: 72.5);

  setUpAll(() => registerFallbackValue(testProfile()));

  setUp(() {
    get = _Get();
    update = _Update();
  });

  Matcher loaded(Object profile) =>
      isA<ProfileLoaded>().having((s) => s.profile, 'profile', profile);

  blocTest<ProfileBloc, ProfileState>(
    'a save shows the stored profile',
    setUp: () {
      when(() => update(any())).thenAnswer((_) async {});
      when(() => get()).thenAnswer((_) async => after);
    },
    build: () => ProfileBloc(get, update),
    seed: () => ProfileLoaded(before),
    act: (b) => b.add(UpdateProfileEvent(after)),
    expect: () => [loaded(after)],
    verify: (_) => verify(() => update(after)).called(1),
  );

  blocTest<ProfileBloc, ProfileState>(
    'a failed save reports it, then keeps the loaded profile',
    setUp: () => when(() => update(any())).thenThrow(StateError('denied')),
    build: () => ProfileBloc(get, update),
    seed: () => ProfileLoaded(before),
    act: (b) => b.add(UpdateProfileEvent(after)),
    expect: () => [
      isA<ProfileError>().having(
        (s) => s.message,
        'message',
        isNot(contains('denied')),
      ),
      loaded(before),
    ],
  );

  blocTest<ProfileBloc, ProfileState>(
    'a failed save with nothing loaded only reports it',
    setUp: () => when(() => update(any())).thenThrow(StateError('denied')),
    build: () => ProfileBloc(get, update),
    act: (b) => b.add(UpdateProfileEvent(after)),
    expect: () => [isA<ProfileError>()],
  );
}
