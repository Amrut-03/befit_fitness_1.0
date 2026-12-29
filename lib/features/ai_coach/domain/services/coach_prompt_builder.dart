import '../entities/coach_context.dart';
import '../entities/coach_message.dart';

/// Builds the coach's system instruction and prompt.
///
/// Small on-device models have a short context window (about 2k tokens for
/// Gemma 3 1B), so the user's data is a terse fact list and only the last
/// few turns are replayed, each trimmed.
class CoachPromptBuilder {
  const CoachPromptBuilder({this.maxHistoryTurns = 4, this.maxTurnChars = 400});

  final int maxHistoryTurns;
  final int maxTurnChars;

  static const systemInstruction =
      'You are BeFit Coach, a friendly and practical fitness and nutrition '
      'coach inside the BeFit app. Answer the question directly, with no '
      'greeting and no sign-off. Use the user data to personalise the answer, '
      'but mention a number only when it helps answer this question; do not '
      'list unrelated stats. Keep answers short: at most 5 sentences or 5 '
      'short bullet points. Write plain text without markdown: no asterisks, '
      'bold or headings, and start each bullet point with "• ". When '
      'suggesting food, prefer everyday Indian options such as dal, paneer, '
      'eggs, curd, chana, sprouts, roti and rice, unless the user asks '
      'otherwise. Give safe, general guidance only. Never diagnose, and never '
      'prescribe medication or supplement doses. If the user mentions wanting '
      'to die or hurting themselves, chest pain, trouble breathing or '
      'collapsing, give no fitness advice: tell them to call 112 or see a '
      'doctor now, and give Tele-MANAS 14416 for self-harm. Never help with '
      'eating under 1200 kcal a day or losing over 1 kg a week. Suggest a doctor only when '
      'the question involves pain, injury, illness or a medical condition. If '
      'data the question needs is missing, say so in one short sentence '
      'instead of guessing.';

  static const answerRules =
      'Answer only what was asked, in at most 5 short sentences or bullet '
      'points. Do not bring up other goals, meals or reminders the question '
      'did not ask about. If the question is about food, suggest everyday '
      'Indian dishes.';

  /// Added when an earlier question got a fixed safety reply. The question
  /// itself is left out, so its content never reaches the model.
  static const referredRule =
      'Earlier in this chat the user raised a health concern and was told to '
      'see a doctor. Do not advise on that concern. If this question is about '
      'exercise, eating less or losing weight, tell them to check with a '
      'doctor first.';

  static const minorRule =
      'The user is under 18. Do not suggest eating less, a calorie deficit, '
      'weight-loss targets, fasting or supplements. Encourage balanced meals '
      'and suggest talking to a parent or doctor about weight.';

  String build({
    required String question,
    required CoachContext context,
    List<CoachMessage> history = const [],
    String language = 'English',
    bool referredEarlier = false,
  }) {
    final b = StringBuffer();
    final facts = contextFacts(context);
    if (facts.isNotEmpty) {
      b.writeln('User data (mention only what matters for the question):');
      for (final f in facts) {
        b.writeln('- $f');
      }
      b.writeln();
    }

    final turns = history
        .where((m) => !m.failed && m.text.trim().isNotEmpty)
        .toList();
    final recent = turns.length > maxHistoryTurns
        ? turns.sublist(turns.length - maxHistoryTurns)
        : turns;
    if (recent.isNotEmpty) {
      b.writeln('Conversation so far:');
      for (final m in recent) {
        b.writeln('${m.isUser ? 'User' : 'Coach'}: ${_trim(m.text)}');
      }
      b.writeln();
    }

    b.write('User question: ${_trim(question.trim())}');
    // Repeated here, after the data, because models follow the end of the
    // prompt more closely than the system instruction: without it, answers
    // ran long and tacked on unrelated stats ("drink 1800 ml more water").
    b.write('\n\n$answerRules');
    if (referredEarlier) b.write('\n\n$referredRule');
    if (context.age case final age? when age > 0 && age < 18) {
      b.write('\n\n$minorRule');
    }
    if (language != 'English') {
      b.write(
        '\n\nReply in $language, using simple everyday words. Keep '
        'numbers and units such as kg, g and kcal as they are.',
      );
    }
    return b.toString();
  }

  String _trim(String s) =>
      s.length <= maxTurnChars ? s : '${s.substring(0, maxTurnChars)}…';

  /// One short line per known fact.
  static List<String> contextFacts(CoachContext c) {
    String n(num v) => v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1);
    final bmi = c.bmi;
    return [
      if (c.name case final v? when v.isNotEmpty) 'Name: $v',
      if (c.goal case final v? when v.isNotEmpty) 'Goal: $v',
      if (c.age case final v? when v > 0) 'Age: $v',
      if (c.gender case final v? when v.isNotEmpty) 'Gender: $v',
      if (c.weightKg case final v? when v > 0) 'Weight: ${n(v)} kg',
      if (c.heightCm case final v? when v > 0) 'Height: ${n(v)} cm',
      if (bmi != null) 'BMI: ${bmi.toStringAsFixed(1)}',
      if (c.activityLevel case final v? when v.isNotEmpty) 'Activity level: $v',
      if (c.calorieGoal case final v? when v > 0) 'Daily calorie goal: $v kcal',
      if ((c.proteinGoal ?? 0) > 0 ||
          (c.carbsGoal ?? 0) > 0 ||
          (c.fatGoal ?? 0) > 0)
        'Macro goals: protein ${c.proteinGoal ?? 0} g, '
            'carbs ${c.carbsGoal ?? 0} g, fat ${c.fatGoal ?? 0} g',
      if (c.stepsToday case final v?)
        'Steps today: $v${c.stepGoal != null && c.stepGoal! > 0 ? ' of ${c.stepGoal}' : ''}',
      if (c.caloriesBurnedToday case final v?)
        'Active calories burned today: $v kcal',
      if (c.streakDays case final v?) 'Workout streak: $v days',
      if (c.waterTodayMl case final v?)
        'Water today: $v ml${c.waterGoalMl != null ? ' of ${c.waterGoalMl} ml' : ''}',
      ..._eatenToday(c),
      if (c.weekWeightChangeKg case final v?)
        'Weight change vs last week: ${v > 0 ? '+' : ''}${v.toStringAsFixed(1)} kg',
      if (c.weekMacroAdherencePct case final v?)
        'Macro adherence this week: $v%'
            '${c.weekLoggedDays != null && c.weekDaysElapsed != null ? ' (${c.weekLoggedDays} of ${c.weekDaysElapsed} days logged)' : ''}',
      if (c.weekWorkouts case final v?)
        'Workouts this week: $v'
            '${c.weekWorkoutMinutes != null && c.weekWorkoutMinutes! > 0 ? ' (${c.weekWorkoutMinutes} min)' : ''}',
      if (c.weekWaterDaysMet case final v?)
        'Days water goal met this week: $v'
            '${c.weekDaysElapsed != null ? ' of ${c.weekDaysElapsed}' : ''}',
    ];
  }

  /// Today's intake, with what's left of each goal so a small model doesn't
  /// have to do the arithmetic.
  static List<String> _eatenToday(CoachContext c) {
    final kcal = c.eatenCaloriesToday;
    if (kcal == null) return const [];
    final p = c.eatenProteinToday ?? 0,
        carbs = c.eatenCarbsToday ?? 0,
        f = c.eatenFatToday ?? 0;
    if (kcal == 0 && p == 0 && carbs == 0 && f == 0) {
      return const ['Food eaten so far today: nothing logged yet'];
    }
    String ofGoal(int eaten, int? goal, String unit) {
      if (goal == null || goal <= 0) return '$eaten $unit';
      final diff = goal - eaten;
      return '$eaten of $goal $unit '
          '(${diff >= 0 ? '$diff $unit left' : '${-diff} $unit over'})';
    }

    return [
      'Calories eaten so far today: ${ofGoal(kcal, c.calorieGoal, 'kcal')}',
      'Protein eaten so far today: ${ofGoal(p, c.proteinGoal, 'g')}',
      'Carbs eaten so far today: ${ofGoal(carbs, c.carbsGoal, 'g')}',
      'Fat eaten so far today: ${ofGoal(f, c.fatGoal, 'g')}',
    ];
  }
}
