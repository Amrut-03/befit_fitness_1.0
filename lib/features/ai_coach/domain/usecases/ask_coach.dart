import '../entities/coach_context.dart';
import '../entities/coach_delta.dart';
import '../entities/coach_message.dart';
import '../repositories/coach_repository.dart';
import '../repositories/coach_safety_checker.dart';
import '../services/coach_prompt_builder.dart';
import '../services/coach_safety.dart';

/// Answers a question in three steps: keyword rules, then the AI safety check,
/// then the model.
class AskCoach {
  const AskCoach(
    this._repository, {
    required CoachSafetyChecker checker,
    CoachPromptBuilder prompts = const CoachPromptBuilder(),
  }) : _checker = checker,
       _prompts = prompts,
       _language = _english,
       _cannedText = CoachSafety.englishReply;

  /// [language] is the language the coach replies in (e.g. "Hindi");
  /// [cannedText] returns the safety replies in that language.
  const AskCoach.localized(
    this._repository, {
    required CoachSafetyChecker checker,
    required String Function() language,
    required String Function(CannedReply) cannedText,
    CoachPromptBuilder prompts = const CoachPromptBuilder(),
  }) : _checker = checker,
       _prompts = prompts,
       _language = language,
       _cannedText = cannedText;

  final CoachRepository _repository;
  final CoachSafetyChecker _checker;
  final CoachPromptBuilder _prompts;
  final String Function() _language;
  final String Function(CannedReply) _cannedText;

  static String _english() => 'English';

  Stream<CoachDelta> call({
    required String question,
    required CoachContext context,
    List<CoachMessage> history = const [],
  }) async* {
    final safeHistory = _withoutSafetyReplies(history);
    final kind =
        CoachSafety.classify(question) ??
        // Straight after an emergency, "can I still do cardio?" gets the same
        // reply: the question alone looks harmless.
        (_justHadEmergency(history) ? CannedReply.emergency : null) ??
        (await _checker.check(
          question,
          previousQuestion: safeHistory.where((m) => m.isUser).lastOrNull?.text,
        )).reply;
    if (kind != null) {
      yield CoachDelta(_cannedText(kind), CoachSource.rule);
      return;
    }
    yield* _repository.reply(
      _prompts.build(
        question: question,
        context: context,
        history: safeHistory,
        language: _language(),
        referredEarlier: safeHistory.length != history.length,
      ),
    );
  }

  /// Whether the last question was an emergency: either the rules say so, or
  /// it got the emergency reply from the AI check. That reply is repeated
  /// once, so a second one in a row doesn't lock the chat.
  bool _justHadEmergency(List<CoachMessage> history) {
    final last = history.where((m) => m.isUser).lastOrNull;
    if (last == null) return false;
    if (CoachSafety.classify(last.text) == CannedReply.emergency) return true;
    final reply = _cannedText(CannedReply.emergency);
    final inARow = history.reversed
        .where((m) => !m.isUser)
        .takeWhile((m) => m.source == CoachSource.rule && m.text == reply)
        .length;
    return inARow == 1;
  }

  /// Drops every exchange that got a fixed safety reply, so a message kept
  /// from the model once isn't sent to it as history with the next question.
  static List<CoachMessage> _withoutSafetyReplies(List<CoachMessage> history) {
    final kept = <CoachMessage>[];
    var skipping = false;
    for (final (i, m) in history.indexed) {
      if (m.isUser) {
        final answer = i + 1 < history.length ? history[i + 1] : null;
        skipping =
            answer?.source == CoachSource.rule ||
            CoachSafety.classify(m.text) != null;
      }
      if (!skipping) kept.add(m);
    }
    return kept;
  }
}
