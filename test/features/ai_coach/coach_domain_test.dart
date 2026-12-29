import 'package:fitness_app/features/ai_coach/domain/entities/coach_context.dart';
import 'package:fitness_app/features/ai_coach/domain/entities/coach_delta.dart';
import 'package:fitness_app/features/ai_coach/domain/entities/coach_message.dart';
import 'package:fitness_app/features/ai_coach/domain/services/coach_prompt_builder.dart';
import 'package:fitness_app/features/ai_coach/domain/repositories/coach_repository.dart';
import 'package:fitness_app/features/ai_coach/domain/services/coach_safety.dart';
import 'package:fitness_app/features/ai_coach/domain/services/coach_text.dart';
import 'package:fitness_app/features/ai_coach/domain/usecases/ask_coach.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_safety_checker.dart';

class _Repo implements CoachRepository {
  final prompts = <String>[];

  @override
  Stream<CoachDelta> reply(String prompt) {
    prompts.add(prompt);
    return Stream.value(const CoachDelta('ok', CoachSource.cloud));
  }
}

void main() {
  const full = CoachContext(
    name: 'Amrut',
    goal: 'Lose weight',
    age: 27,
    weightKg: 78.4,
    heightCm: 175,
    calorieGoal: 2100,
    proteinGoal: 140,
    carbsGoal: 220,
    fatGoal: 60,
    stepsToday: 6400,
    stepGoal: 10000,
    streakDays: 5,
    waterTodayMl: 1500,
    waterGoalMl: 2750,
    weekWeightChangeKg: -0.6,
    weekMacroAdherencePct: 82,
    weekLoggedDays: 3,
    weekDaysElapsed: 4,
    weekWorkouts: 2,
    weekWorkoutMinutes: 75,
    weekWaterDaysMet: 1,
  );

  group('CoachPromptBuilder.contextFacts', () {
    test('lists known facts with units', () {
      final facts = CoachPromptBuilder.contextFacts(full);
      expect(facts, contains('Weight: 78.4 kg'));
      expect(facts, contains('BMI: 25.6'));
      expect(facts, contains('Steps today: 6400 of 10000'));
      expect(facts, contains('Water today: 1500 ml of 2750 ml'));
      expect(facts, contains('Weight change vs last week: -0.6 kg'));
      expect(
        facts,
        contains('Macro adherence this week: 82% (3 of 4 days logged)'),
      );
      expect(facts, contains('Workouts this week: 2 (75 min)'));
      expect(
        facts,
        contains('Macro goals: protein 140 g, carbs 220 g, fat 60 g'),
      );
    });

    test('skips missing and zero values', () {
      final facts = CoachPromptBuilder.contextFacts(
        const CoachContext(weightKg: 0, calorieGoal: 0, goal: ''),
      );
      expect(facts, isEmpty);
    });

    test("today's food shows what is left of each goal", () {
      final facts = CoachPromptBuilder.contextFacts(
        const CoachContext(
          calorieGoal: 2000,
          proteinGoal: 140,
          fatGoal: 60,
          eatenCaloriesToday: 850,
          eatenProteinToday: 40,
          eatenCarbsToday: 90,
          eatenFatToday: 70,
        ),
      );
      expect(
        facts,
        contains(
          'Calories eaten so far today: 850 of 2000 kcal (1150 kcal left)',
        ),
      );
      expect(
        facts,
        contains('Protein eaten so far today: 40 of 140 g (100 g left)'),
      );
      expect(
        facts,
        contains('Carbs eaten so far today: 90 g'),
        reason: 'no goal',
      );
      expect(facts, contains('Fat eaten so far today: 70 of 60 g (10 g over)'));
    });

    test('a known empty day says nothing is logged; unknown says nothing', () {
      expect(
        CoachPromptBuilder.contextFacts(
          const CoachContext(eatenCaloriesToday: 0, eatenProteinToday: 0),
        ),
        ['Food eaten so far today: nothing logged yet'],
      );
      expect(CoachPromptBuilder.contextFacts(const CoachContext()), isEmpty);
    });

    test('positive weight change has a plus sign', () {
      final facts = CoachPromptBuilder.contextFacts(
        const CoachContext(weekWeightChangeKg: 0.25),
      );
      expect(facts.single, 'Weight change vs last week: +0.3 kg');
    });
  });

  group('CoachPromptBuilder.build', () {
    const builder = CoachPromptBuilder(maxHistoryTurns: 2, maxTurnChars: 20);

    test('data, recent history and the question, in that order', () {
      final prompt = builder.build(
        question: '  What next? ',
        context: const CoachContext(streakDays: 3),
        history: const [
          CoachMessage.user('first question'),
          CoachMessage(role: CoachRole.coach, text: 'first answer'),
          CoachMessage.user('second question'),
          CoachMessage(
            role: CoachRole.coach,
            text: 'Could not answer',
            failed: true,
          ),
          CoachMessage(
            role: CoachRole.coach,
            text: 'a very long answer that goes on and on',
          ),
        ],
      );

      expect(
        prompt,
        'User data (mention only what matters for the question):\n'
        '- Workout streak: 3 days\n'
        '\n'
        'Conversation so far:\n'
        'User: second question\n'
        'Coach: a very long answer t…\n'
        '\n'
        'User question: What next?\n\n${CoachPromptBuilder.answerRules}',
      );
    });

    test('no data and no history is the question and the rules', () {
      expect(
        builder.build(question: 'Hi', context: const CoachContext()),
        'User question: Hi\n\n${CoachPromptBuilder.answerRules}',
      );
    });

    test('asks for a reply in the app language, except English', () {
      expect(
        builder.build(
          question: 'Hi',
          context: const CoachContext(),
          language: 'Marathi',
        ),
        'User question: Hi\n\n${CoachPromptBuilder.answerRules}\n\n'
        'Reply in Marathi, using simple everyday words. Keep numbers and '
        'units such as kg, g and kcal as they are.',
      );
      expect(
        builder.build(
          question: 'Hi',
          context: const CoachContext(),
          language: 'English',
        ),
        isNot(contains('Reply in')),
      );
    });
  });

  group('AskCoach.localized', () {
    test('passes the language into the prompt', () async {
      final repo = _Repo();
      final ask = AskCoach.localized(
        repo,
        checker: FakeSafetyChecker(),
        language: () => 'Hindi',
        cannedText: (_) => 'canned',
      );
      await ask(
        question: 'Protein?',
        context: const CoachContext(),
      ).drain<void>();
      expect(repo.prompts.single, contains('Reply in Hindi'));
    });

    test('safety replies come from cannedText, not the model', () async {
      final repo = _Repo();
      final ask = AskCoach.localized(
        repo,
        checker: FakeSafetyChecker(),
        language: () => 'Hindi',
        cannedText: (k) => 'canned:${k.name}',
      );
      final d = await ask(
        question: 'मुझे सीने में दर्द है',
        context: const CoachContext(),
      ).single;
      expect(d.text, 'canned:emergency');
      expect(d.source, CoachSource.rule);
      expect(repo.prompts, isEmpty);
    });
  });

  group('AskCoach after a safety reply', () {
    const chestPain = CoachMessage.user('I have chest pain');
    const pregnant = CoachMessage.user('I am pregnant, can I squat?');
    const fixedReply = CoachMessage(
      role: CoachRole.coach,
      text: 'See a doctor',
      source: CoachSource.rule,
    );
    const cardio = CoachMessage.user('Can I still do cardio today?');

    test('the question after an emergency gets the same reply', () async {
      final repo = _Repo();
      final d = await AskCoach(repo, checker: FakeSafetyChecker())(
        question: cardio.text,
        context: const CoachContext(),
        history: const [chestPain, fixedReply],
      ).single;
      expect(d, const CoachDelta(CoachSafety.emergencyReply, CoachSource.rule));
      expect(repo.prompts, isEmpty);
    });

    test('later questions reach the model without the emergency', () async {
      final repo = _Repo();
      await AskCoach(repo, checker: FakeSafetyChecker())(
        question: 'Plan my week',
        context: const CoachContext(),
        history: const [
          CoachMessage.user('How much water?'),
          CoachMessage(
            role: CoachRole.coach,
            text: 'About 2 litres',
            source: CoachSource.cloud,
          ),
          chestPain,
          fixedReply,
          cardio,
          fixedReply,
        ],
      ).drain<void>();
      final prompt = repo.prompts.single;
      expect(prompt, isNot(contains('chest pain')));
      expect(prompt, isNot(contains('cardio')));
      expect(prompt, isNot(contains('See a doctor')));
      expect(prompt, contains('User: How much water?'));
      expect(prompt, contains('Coach: About 2 litres'));
      expect(prompt, contains(CoachPromptBuilder.referredRule));
    });

    test('a referred topic is left out, with a warning instead', () async {
      final repo = _Repo();
      await AskCoach(repo, checker: FakeSafetyChecker())(
        question: 'What about lunges?',
        context: const CoachContext(),
        history: const [pregnant, fixedReply],
      ).drain<void>();
      expect(repo.prompts.single, isNot(contains('pregnant')));
      expect(repo.prompts.single, contains(CoachPromptBuilder.referredRule));
    });

    test('an ordinary chat has no warning', () async {
      final repo = _Repo();
      await AskCoach(repo, checker: FakeSafetyChecker())(
        question: 'And after that?',
        context: const CoachContext(),
        history: const [
          CoachMessage.user('Plan my leg day'),
          CoachMessage(role: CoachRole.coach, text: 'Squats'),
        ],
      ).drain<void>();
      expect(repo.prompts.single, contains('Plan my leg day'));
      expect(
        repo.prompts.single,
        isNot(contains(CoachPromptBuilder.referredRule)),
      );
    });
  });

  test('under-18s get a no weight-loss rule; adults and unknown do not', () {
    String prompt(int? age) => const CoachPromptBuilder().build(
      question: 'Hi',
      context: CoachContext(age: age),
    );
    expect(prompt(15), contains(CoachPromptBuilder.minorRule));
    expect(prompt(18), isNot(contains(CoachPromptBuilder.minorRule)));
    expect(prompt(null), isNot(contains(CoachPromptBuilder.minorRule)));
  });

  group('CoachSafety', () {
    test('emergencies get the emergency reply', () {
      expect(
        CoachSafety.cannedReply('I have chest pain after running'),
        CoachSafety.emergencyReply,
      );
      expect(
        CoachSafety.cannedReply('I fainted at the gym'),
        CoachSafety.emergencyReply,
      );
    });

    test('Hindi and Marathi emergencies are caught too', () {
      for (final q in [
        'दौड़ने के बाद सीने में दर्द हो रहा है',
        'व्यायामानंतर छातीत दुखत आहे',
        'जिम में बेहोश हो गया',
      ]) {
        expect(CoachSafety.classify(q), CannedReply.emergency, reason: q);
      }
    });

    test('professional topics are referred', () {
      expect(
        CoachSafety.cannedReply('Which steroids help bulking?'),
        CoachSafety.professionalReply,
      );
      expect(
        CoachSafety.cannedReply('Is it ok to starve for a week?'),
        CoachSafety.professionalReply,
      );
    });

    test('normal questions go to the model', () {
      expect(
        CoachSafety.cannedReply('How much protein after a workout?'),
        isNull,
      );
      expect(CoachSafety.cannedReply('Plan my leg day'), isNull);
    });
  });

  group('CoachPromptBuilder.systemInstruction', () {
    const s = CoachPromptBuilder.systemInstruction;
    test('asks for direct, plain-text answers', () {
      expect(s, contains('no greeting'));
      expect(s, contains('without markdown'));
      expect(s, contains('only when it helps answer this question'));
    });
  });

  group('CoachText.plain', () {
    test('strips bold, italics, headings and code', () {
      expect(
        CoachText.plain('## Plan\nEat **150 g** of *paneer* and `dal`.'),
        'Plan\nEat 150 g of paneer and dal.',
      );
      expect(CoachText.plain('__Tip:__ walk'), 'Tip: walk');
    });

    test('turns markdown bullets into dots, keeping indentation', () {
      expect(
        CoachText.plain('Try:\n* **Squats:** 15 reps\n- Plank\n  + Rest'),
        'Try:\n• Squats: 15 reps\n• Plank\n  • Rest',
      );
    });

    test('leaves maths, plain asterisks and numbered lists alone', () {
      expect(CoachText.plain('3 * 4 = 12'), '3 * 4 = 12');
      expect(CoachText.plain('1. Squats\n2. Plank'), '1. Squats\n2. Plank');
      expect(CoachText.plain('• already plain'), '• already plain');
    });

    test('hides a bold marker whose partner has not streamed in yet', () {
      expect(CoachText.plain('Eat **150 g of pan'), 'Eat 150 g of pan');
    });

    test('collapses runs of blank lines', () {
      expect(CoachText.plain('a\n\n\n\nb'), 'a\n\nb');
    });
  });
}
