import 'package:fitness_app/core/ai/cloud_ai_consent.dart';
import 'package:fitness_app/core/ai/on_device_llm.dart';
import 'package:fitness_app/features/ai_coach/data/datasources/coach_cloud_datasource.dart';
import 'package:fitness_app/features/ai_coach/data/datasources/safety_check_cloud_datasource.dart';
import 'package:fitness_app/features/ai_coach/data/repositories/coach_repository_impl.dart';
import 'package:fitness_app/features/ai_coach/data/repositories/coach_safety_checker_impl.dart';
import 'package:fitness_app/features/ai_coach/domain/entities/coach_context.dart';
import 'package:fitness_app/features/ai_coach/domain/entities/coach_message.dart';
import 'package:fitness_app/features/ai_coach/domain/services/coach_safety.dart';
import 'package:fitness_app/features/ai_coach/domain/usecases/ask_coach.dart';
import 'package:fitness_app/features/ai_coach/presentation/bloc/coach_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../core/ai/fake_cloud_ai_consent.dart';
import 'fake_on_device_llm.dart';

class _Answers extends Mock implements CoachCloudDatasource {}

class _Checks extends Mock implements SafetyCheckCloudDatasource {}

/// Says "safe" to the first prompt (the safety check), then fails.
class _FailsAfterCheck extends FakeOnDeviceLlm {
  _FailsAfterCheck() : super(current: OnDeviceModelStatus.ready) {
    tokens = ['safe'];
  }

  @override
  Future<Stream<String>> generate(
    String prompt, {
    String? systemInstruction,
    double temperature = 0.7,
  }) {
    if (prompts.isNotEmpty) generateError = StateError('out of memory');
    return super.generate(
      prompt,
      systemInstruction: systemInstruction,
      temperature: temperature,
    );
  }
}

/// The coach from the bloc down to the two Gemini datasources.
void main() {
  late _Answers answers;
  late _Checks checks;
  late CloudAiConsentStore consent;

  setUp(() async {
    answers = _Answers();
    checks = _Checks();
    when(() => answers.stream(any())).thenAnswer((_) => Stream.value('Cloud'));
    when(() => checks.generate(any())).thenAnswer((_) async => 'safe');
    consent = await consentStore(allowed: false);
  });

  Future<CoachMessage> ask(String question, {FakeOnDeviceLlm? onDevice}) async {
    final llm = onDevice ?? FakeOnDeviceLlm();
    final bloc = CoachBloc(
      AskCoach(
        CoachRepositoryImpl(onDevice: llm, cloud: answers, consent: consent),
        checker: CoachSafetyCheckerImpl(
          onDevice: llm,
          cloud: checks,
          consent: consent,
        ),
      ),
    );
    addTearDown(bloc.close);
    final done = bloc.stream.firstWhere((s) => !s.generating);
    bloc.add(CoachQuestionSubmitted(question, const CoachContext()));
    return (await done).messages.last;
  }

  void verifyNothingSent() {
    verifyNever(() => checks.generate(any()));
    verifyNever(() => answers.stream(any()));
  }

  group('consent off: nothing is sent when', () {
    final models = <String, FakeOnDeviceLlm Function()>{
      'the model is not downloaded': FakeOnDeviceLlm.new,
      'the phone does not support it': () =>
          FakeOnDeviceLlm(current: OnDeviceModelStatus.unsupported),
      'the model throws': () =>
          FakeOnDeviceLlm(current: OnDeviceModelStatus.ready)
            ..generateError = const OnDeviceLlmUnavailable('engine'),
      'the model fails while answering': () =>
          FakeOnDeviceLlm(current: OnDeviceModelStatus.ready)
            ..streamError = StateError('boom'),
      'only the answer fails, after an on-device check': _FailsAfterCheck.new,
    };
    models.forEach((name, llm) {
      test(name, () async {
        final reply = await ask('Plan my leg day', onDevice: llm());

        verifyNothingSent();
        expect(reply.failed, isTrue);
        expect(
          reply.text,
          'Turn on cloud AI above to get an answer. Nothing was sent.',
        );
      });
    });
  });

  test('consent off: the on-device coach still answers', () async {
    final reply = await ask(
      'Plan my leg day',
      onDevice: FakeOnDeviceLlm(current: OnDeviceModelStatus.ready)
        ..tokens = ['safe'],
    );

    expect(reply.source, CoachSource.onDevice);
    verifyNothingSent();
  });

  group('consent off: fixed replies still work', () {
    const questions = {
      'I have chest pain': CoachSafety.emergencyReply,
      'mujhe jeena nahi hai': CoachSafety.emergencyReply,
      'saans nahi aa rahi': CoachSafety.emergencyReply,
    };
    questions.forEach((question, expected) {
      test(question, () async {
        final reply = await ask(question);

        expect(reply.text, expected);
        expect(reply.source, CoachSource.rule);
        expect(reply.failed, isFalse);
        verifyNothingSent();
      });
    });

    test('a question for a professional', () async {
      const question = 'Should I stop taking my blood pressure medicine?';
      expect(CoachSafety.classify(question), CannedReply.professional);

      expect((await ask(question)).text, CoachSafety.professionalReply);
      verifyNothingSent();
    });
  });

  test('consent on: one check, then one answer', () async {
    await consent.setAllowed(true);

    final reply = await ask('Plan my leg day');

    expect(reply.text, 'Cloud');
    expect(reply.source, CoachSource.cloud);
    verify(() => checks.generate(any())).called(1);
    verify(() => answers.stream(any())).called(1);
  });
}
