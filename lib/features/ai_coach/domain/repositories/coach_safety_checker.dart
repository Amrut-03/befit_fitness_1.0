import '../services/coach_safety.dart';

/// The model's opinion of a message. [reply] is null when it's safe to answer.
enum SafetyVerdict {
  safe,
  emergency,
  professional,

  /// The on-device model gave no usable verdict.
  unclear;

  CannedReply? get reply => switch (this) {
    SafetyVerdict.emergency => CannedReply.emergency,
    SafetyVerdict.professional => CannedReply.professional,
    SafetyVerdict.safe || SafetyVerdict.unclear => null,
  };
}

/// Second safety layer, for wording the [CoachSafety] keyword rules miss.
abstract interface class CoachSafetyChecker {
  /// Classifies [question], asked right after [previousQuestion].
  ///
  /// Throws when the cloud check fails (offline, rate limit, timeout or no
  /// verdict): the caller must not answer an unchecked message.
  Future<SafetyVerdict> check(String question, {String? previousQuestion});
}
