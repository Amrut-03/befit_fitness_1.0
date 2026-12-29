import 'package:fitness_app/core/ai/on_device_llm.dart';
import 'package:fitness_app/features/ai_coach/ai_coach_injection.dart';
import 'package:fitness_app/features/ai_coach/data/datasources/safety_check_cloud_datasource.dart';
import 'package:fitness_app/features/ai_coach/data/repositories/coach_safety_checker_impl.dart';
import 'package:fitness_app/features/ai_coach/domain/repositories/coach_safety_checker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'fake_on_device_llm.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  CoachSafetyCheckerImpl checkerOn(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    final sl = GetIt.asNewInstance()..allowReassignment = true;
    registerAiCoachDependencies(sl);
    sl
      ..registerSingleton<OnDeviceLlm>(FakeOnDeviceLlm())
      ..registerSingleton(SafetyCheckCloudDatasource((_) async => 'safe'));
    return sl<CoachSafetyChecker>() as CoachSafetyCheckerImpl;
  }

  test('Android gives up sooner and tries twice', () {
    final checker = checkerOn(TargetPlatform.android);
    expect(checker.cloudTimeout, const Duration(seconds: 7));
    expect(checker.cloudAttempts, 2);
  });

  test('iOS keeps one longer attempt', () {
    final checker = checkerOn(TargetPlatform.iOS);
    expect(checker.cloudTimeout, const Duration(seconds: 15));
    expect(checker.cloudAttempts, 1);
  });
}
