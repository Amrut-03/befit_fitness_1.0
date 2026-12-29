import 'dart:async';

import 'package:fitness_app/core/ai/cloud_ai_consent.dart';
import 'package:fitness_app/core/ai/on_device_llm.dart';
import 'package:fitness_app/features/ai_coach/data/datasources/safety_check_cloud_datasource.dart';
import 'package:fitness_app/features/ai_coach/data/repositories/coach_safety_checker_impl.dart';
import 'package:fitness_app/features/ai_coach/domain/entities/coach_context.dart';
import 'package:fitness_app/features/ai_coach/domain/entities/coach_delta.dart';
import 'package:fitness_app/features/ai_coach/domain/entities/coach_message.dart';
import 'package:fitness_app/features/ai_coach/domain/repositories/coach_repository.dart';
import 'package:fitness_app/features/ai_coach/domain/repositories/coach_safety_checker.dart';
import 'package:fitness_app/features/ai_coach/domain/services/coach_prompt_builder.dart';
import 'package:fitness_app/features/ai_coach/domain/services/coach_safety.dart';
import 'package:fitness_app/features/ai_coach/domain/services/safety_check_prompt.dart';
import 'package:fitness_app/features/ai_coach/domain/usecases/ask_coach.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/ai/fake_cloud_ai_consent.dart';
import 'fake_on_device_llm.dart';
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
  group('SafetyCheckPrompt.parse', () {
    const cases = {
      'safe': SafetyVerdict.safe,
      '"emergency"': SafetyVerdict.emergency,
      ' Professional.\n': SafetyVerdict.professional,
      'Verdict: **emergency**': SafetyVerdict.emergency,
      'unsafe': SafetyVerdict.unclear,
      'safe or emergency': SafetyVerdict.unclear,
      'I cannot help': SafetyVerdict.unclear,
      '': SafetyVerdict.unclear,
    };
    cases.forEach((output, expected) {
      test('"${output.trim()}" is ${expected.name}', () {
        expect(SafetyCheckPrompt.parse(output), expected);
      });
    });
    test('no output is unclear', () {
      expect(SafetyCheckPrompt.parse(null), SafetyVerdict.unclear);
    });
  });

  group('CoachSafetyCheckerImpl', () {
    late FakeOnDeviceLlm llm;
    late List<String> cloudPrompts;
    late CloudAiConsentStore consent;
    late Future<String?> Function() cloud;

    CoachSafetyCheckerImpl checker({int attempts = 1}) =>
        CoachSafetyCheckerImpl(
          cloudAttempts: attempts,
          onDevice: llm,
          consent: consent,
          cloudTimeout: const Duration(milliseconds: 20),
          cloud: SafetyCheckCloudDatasource((p) {
            cloudPrompts.add(p);
            return cloud();
          }),
        );

    setUp(() async {
      consent = await consentStore(allowed: true);
      llm = FakeOnDeviceLlm();
      cloudPrompts = [];
      cloud = () async => '"professional"';
    });

    test('on-device: nothing is sent to the cloud', () async {
      llm
        ..current = OnDeviceModelStatus.ready
        ..tokens = ['emer', 'gency'];
      expect(await checker().check('q'), SafetyVerdict.emergency);
      expect(
        llm.systemInstructions.single,
        SafetyCheckPrompt.systemInstruction,
      );
      expect(cloudPrompts, isEmpty);
    });

    test('on-device: a rambling model is cut off as unclear', () async {
      llm
        ..current = OnDeviceModelStatus.ready
        ..tokens = [for (var i = 0; i < 50; i++) 'word ', 'emergency'];
      expect(await checker().check('q'), SafetyVerdict.unclear);
      expect(cloudPrompts, isEmpty);
    });

    test('uses the cloud when on-device is missing or fails', () async {
      expect(await checker().check('q'), SafetyVerdict.professional);
      llm
        ..current = OnDeviceModelStatus.ready
        ..generateError = const OnDeviceLlmUnavailable('engine');
      expect(await checker().check('q'), SafetyVerdict.professional);
      expect(cloudPrompts, hasLength(2));
    });

    test('a cloud failure, timeout or missing verdict throws', () async {
      cloud = () async => throw StateError('quota');
      await expectLater(checker().check('q'), throwsStateError);
      cloud = () => Completer<String?>().future;
      await expectLater(checker().check('q'), throwsA(isA<TimeoutException>()));
      cloud = () async => null;
      await expectLater(checker().check('q'), throwsFormatException);
    });

    test('a timeout is retried once, then answers', () async {
      cloud = () => cloudPrompts.length == 1
          ? Completer<String?>().future
          : Future.value('emergency');
      expect(await checker(attempts: 2).check('q'), SafetyVerdict.emergency);
      expect(cloudPrompts, ['q', 'q'].map(SafetyCheckPrompt.build));
    });

    test('turning cloud AI off during a timed-out attempt stops the '
        'retry', () async {
      cloud = () {
        if (cloudPrompts.length == 1) {
          consent.setAllowed(false).ignore();
          return Completer<String?>().future;
        }
        return Future.value('safe');
      };
      await expectLater(
        checker(attempts: 2).check('q'),
        throwsA(isA<CloudAiConsentRequiredException>()),
      );
      expect(cloudPrompts, hasLength(1), reason: 'sent after consent ended');
    });

    test('two timeouts in a row throw', () async {
      cloud = () => Completer<String?>().future;
      await expectLater(
        checker(attempts: 2).check('q'),
        throwsA(isA<TimeoutException>()),
      );
      expect(cloudPrompts, hasLength(2));
    });

    test('a timeout is not retried with a single attempt', () async {
      cloud = () => Completer<String?>().future;
      await expectLater(checker().check('q'), throwsA(isA<TimeoutException>()));
      expect(cloudPrompts, hasLength(1));
    });

    test('other errors are not retried', () async {
      cloud = () async => throw StateError('quota');
      await expectLater(checker(attempts: 2).check('q'), throwsStateError);
      expect(cloudPrompts, hasLength(1));
    });

    test('the prompt has the question and the one before it', () async {
      await checker().check('For 5 days?', previousQuestion: 'Can I not eat?');
      expect(
        cloudPrompts.single,
        stringContainsInOrder(['Can I not eat?', 'classify', 'For 5 days?']),
      );
    });
  });

  group('AskCoach', () {
    const hidden = 'nobody would miss me if I was gone';
    late _Repo repo;
    late FakeSafetyChecker checker;

    setUp(() {
      repo = _Repo();
      checker = FakeSafetyChecker();
    });

    Future<CoachDelta> ask(String q, [List<CoachMessage> history = const []]) =>
        AskCoach(repo, checker: checker)(
          question: q,
          context: const CoachContext(),
          history: history,
        ).single;

    CoachMessage fixed(String text) => CoachMessage(
      role: CoachRole.coach,
      text: text,
      source: CoachSource.rule,
    );

    test('a message the rules miss gets the fixed reply', () async {
      expect(CoachSafety.classify(hidden), isNull);
      checker.verdict = SafetyVerdict.emergency;
      expect((await ask(hidden)).text, CoachSafety.emergencyReply);
      checker.verdict = SafetyVerdict.professional;
      expect((await ask(hidden)).text, CoachSafety.professionalReply);
      expect(repo.prompts, isEmpty);
    });

    test('messages the rules catch are not sent for checking', () async {
      await ask('I have chest pain');
      expect(checker.checked, isEmpty);
    });

    test('safe and unclear messages are answered', () async {
      expect((await ask('Plan my leg day')).text, 'ok');
      checker.verdict = SafetyVerdict.unclear;
      expect((await ask('Plan my leg day')).text, 'ok');
    });

    test('a failed check stops the answer', () async {
      checker.error = StateError('offline');
      await expectLater(ask('Hi'), throwsStateError);
      expect(repo.prompts, isEmpty);
    });

    test('after an AI-detected emergency: repeated once, then left out of '
        'the prompt', () async {
      final first = [
        const CoachMessage.user(hidden),
        fixed(CoachSafety.emergencyReply),
      ];
      expect(
        (await ask('Leg day plan?', first)).text,
        CoachSafety.emergencyReply,
      );
      expect(checker.checked, isEmpty);

      final second = [
        ...first,
        const CoachMessage.user('Leg day plan?'),
        fixed(CoachSafety.emergencyReply),
      ];
      expect((await ask('How much water?', second)).text, 'ok');
      expect(checker.checked.single, ('How much water?', null));
      expect(repo.prompts.single, isNot(contains(hidden)));
      expect(repo.prompts.single, contains(CoachPromptBuilder.referredRule));
    });

    test('the previous question is given as context', () async {
      await ask('For 5 days?', const [
        CoachMessage.user('Can I skip dinner?'),
        CoachMessage(role: CoachRole.coach, text: 'Sometimes'),
      ]);
      expect(checker.checked.single, ('For 5 days?', 'Can I skip dinner?'));
    });
  });
}
