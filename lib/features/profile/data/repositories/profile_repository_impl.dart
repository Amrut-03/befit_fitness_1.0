import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitness_app/features/onboarding/domain/utils/goal_calculator.dart';
import 'package:fitness_app/features/profile/data/datasources/local/profile_local_datasources.dart';
import 'package:fitness_app/features/profile/data/datasources/remote/profile_remote_datasources.dart';
import 'package:flutter/foundation.dart';

import '../../domain/entities/profile_entity.dart';
import '../../domain/repositories/profile_repository.dart';
import '../models/profile_model.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  final ProfileLocalDatasource localDatasource;

  final ProfileRemoteDatasource remoteDatasource;

  final FirebaseAuth auth;

  static const _saveTimeout = Duration(seconds: 5);

  ProfileRepositoryImpl(this.localDatasource, this.remoteDatasource, this.auth);

  @override
  Future<ProfileEntity> getProfile() async {
    final uid = auth.currentUser?.uid;

    if (uid == null) {
      throw Exception("User not logged in");
    }

    final remoteProfile = await remoteDatasource.getProfile(uid);

    if (remoteProfile != null) {
      final profile = _withCurrentGoals(remoteProfile);
      await localDatasource.saveProfile(profile);

      if (profile != remoteProfile) {
        // Not awaited: Firestore queues the write while offline.
        unawaited(
          remoteDatasource.updateProfile(uid, profile).catchError((Object e) {
            debugPrint('Saving recalculated goals failed: ${e.runtimeType}');
          }),
        );
      }

      return profile;
    }

    final localProfile = await localDatasource.getProfile();

    if (localProfile != null) {
      return localProfile;
    }

    return const ProfileModel(
      name: '',

      email: '',

      goal: 'Fitness Goal',

      streak: 0,

      weight: 0,

      height: 0,

      age: 0,

      gender: 'Male',

      dailyStepGoal: 0,

      dailyCalorieGoal: 0,

      proteinGoal: 0,

      carbsGoal: 0,

      fatGoal: 0,

      activityLevel: 'Sedentary',
    );
  }

  /// Goals are stored with the profile, so profiles saved by an older version
  /// still hold targets from its formulas. They're always derived, never
  /// typed in, so recalculating them loses nothing.
  static ProfileModel _withCurrentGoals(ProfileModel p) {
    if (!ProfileLimits.isValidWeight(p.weight) ||
        !ProfileLimits.isValidHeight(p.height) ||
        !ProfileLimits.isValidAge(p.age)) {
      return p;
    }
    return p.withGoals(
      GoalCalculator.dailyGoals(
        goal: p.goal,
        gender: p.gender,
        weight: p.weight,
        height: p.height,
        age: p.age.round(),
        activityLevel: p.activityLevel,
      ),
    );
  }

  @override
  Future<void> updateProfile(ProfileEntity profile) async {
    final uid = auth.currentUser?.uid;

    if (uid == null) {
      throw Exception("User not logged in");
    }

    final model = ProfileModel(
      name: profile.name,

      email: profile.email,

      goal: profile.goal,

      streak: profile.streak,

      weight: profile.weight,

      height: profile.height,

      age: profile.age,

      gender: profile.gender,

      photoUrl: profile.photoUrl,

      dailyStepGoal: profile.dailyStepGoal,

      dailyCalorieGoal: profile.dailyCalorieGoal,
      proteinGoal: profile.proteinGoal,
      carbsGoal: profile.carbsGoal,
      fatGoal: profile.fatGoal,
      activityLevel: profile.activityLevel,
    );

    try {
      await remoteDatasource.updateProfile(uid, model).timeout(_saveTimeout);
    } on TimeoutException {
      // Offline: Firestore has the write queued and serves it from its own
      // cache until it syncs, so the change isn't lost.
    }

    await localDatasource.saveProfile(model);
  }
}
