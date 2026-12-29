import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitness_app/features/profile/data/datasources/local/profile_local_datasources.dart';
import 'package:fitness_app/features/profile/data/datasources/remote/profile_remote_datasources.dart';
import 'package:fitness_app/features/profile/data/models/profile_model.dart';
import 'package:fitness_app/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../core/ai/fake_cloud_ai_consent.dart';
import 'profile_fixture.dart';

class _User extends Mock implements User {}

class _Auth extends Mock implements FirebaseAuth {}

/// Keeps the stored profile and records every write.
class _Remote implements ProfileRemoteDatasource {
  _Remote(this.stored);

  ProfileModel? stored;
  final writes = <(String, ProfileModel)>[];

  /// What a write waits for or fails with. The value is stored right away,
  /// as Firestore's own cache does.
  Future<void> Function() onWrite = () async {};

  @override
  Future<ProfileModel?> getProfile(String uid) async => stored;

  @override
  Future<void> updateProfile(String uid, ProfileModel profile) {
    writes.add((uid, profile));
    stored = profile;
    return onWrite();
  }
}

(int, int, int, int, int) goalsOf(ProfileModel p) => (
  p.dailyStepGoal,
  p.dailyCalorieGoal,
  p.proteinGoal,
  p.carbsGoal,
  p.fatGoal,
);

void main() {
  late ProfileLocalDatasourceImpl local;
  late _Remote remote;

  ProfileRepositoryImpl repo() {
    final user = _User();
    when(() => user.uid).thenReturn('alice');
    final auth = _Auth();
    when(() => auth.currentUser).thenReturn(user);
    return ProfileRepositoryImpl(local, remote, auth);
  }

  Future<ProfileModel> load() async =>
      await repo().getProfile() as ProfileModel;

  setUp(() {
    local = ProfileLocalDatasourceImpl(MemoryBox());
    remote = _Remote(testProfile());
  });

  group('goals from an older version', () {
    test('are recalculated, cached and written back exactly once', () async {
      final loaded = await load();

      expect(goalsOf(loaded), (12000, 2279, 126, 273, 76));
      expect(await local.getProfile(), loaded);
      expect(remote.writes, [('alice', loaded)]);

      expect(await load(), loaded);
      expect(await load(), loaded);
      expect(remote.writes, hasLength(1));
    });

    test('nothing but the goals changes', () async {
      final old = testProfile(weight: 72.5, height: 170.5, age: 22.4);
      remote.stored = old;

      final loaded = await load();

      Map<String, dynamic> withoutGoals(ProfileModel p) => p.toJson()
        ..removeWhere((k, _) => k.startsWith('daily') || k.endsWith('Goal'));
      expect(withoutGoals(loaded), withoutGoals(old));
    });

    test('loading does not wait for the write', () async {
      remote.onWrite = () => Completer<void>().future;
      expect((await load()).proteinGoal, 126);
      expect(remote.writes, hasLength(1));
    });

    test('a failed write does not fail loading', () async {
      remote.onWrite = () async => throw StateError('denied');
      expect((await load()).proteinGoal, 126);
      await pumpEventQueue();
    });
  });

  group('left alone, with no write:', () {
    final profiles = {
      'under 18': testProfile(age: 17),
      'unknown age': testProfile(age: 0),
      'over 100': testProfile(age: 101),
      'no weight': testProfile(weight: 0),
      'weight out of range': testProfile(weight: 251),
      'height out of range': testProfile(height: 119),
    };
    profiles.forEach((name, profile) {
      test(name, () async {
        remote.stored = profile;
        expect(await load(), profile);
        expect(remote.writes, isEmpty);
      });
    });
  });

  test('ages 18 and 100 are recalculated', () async {
    for (final age in [18.0, 100.0]) {
      remote = _Remote(testProfile(age: age));
      expect((await load()).proteinGoal, 126);
      expect(remote.writes, hasLength(1));
    }
  });

  group('updateProfile', () {
    // testWidgets for its fake clock.
    testWidgets('offline: succeeds after 5 s and is kept locally', (t) async {
      remote.onWrite = () => Completer<void>().future;
      final edited = testProfile(weight: 72.5);
      var saved = false;
      unawaited(repo().updateProfile(edited).then((_) => saved = true));

      await t.pump(const Duration(milliseconds: 4900));
      expect(saved, isFalse);
      await t.pump(const Duration(milliseconds: 200));
      expect(saved, isTrue);
      expect(await local.getProfile(), edited);
      expect(remote.writes, [('alice', edited)]);
    });

    test('other errors surface and nothing is cached', () async {
      remote.onWrite = () async =>
          throw FirebaseException(plugin: 'x', code: 'permission-denied');

      await expectLater(
        repo().updateProfile(testProfile()),
        throwsA(isA<FirebaseException>()),
      );
      expect(await local.getProfile(), isNull);
    });
  });
}
