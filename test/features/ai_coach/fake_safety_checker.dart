import 'package:fitness_app/features/ai_coach/domain/repositories/coach_safety_checker.dart';

/// Scriptable [CoachSafetyChecker] for tests. Says "safe" by default.
class FakeSafetyChecker implements CoachSafetyChecker {
  FakeSafetyChecker([this.verdict = SafetyVerdict.safe]);

  SafetyVerdict verdict;
  Object? error;
  Future<void>? gate;
  final checked = <(String, String?)>[];

  @override
  Future<SafetyVerdict> check(
    String question, {
    String? previousQuestion,
  }) async {
    checked.add((question, previousQuestion));
    await gate;
    if (error != null) throw error!;
    return verdict;
  }
}
