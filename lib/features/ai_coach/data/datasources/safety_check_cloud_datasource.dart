import 'package:firebase_ai/firebase_ai.dart';
import 'package:fitness_app/core/config/app_config.dart';

import '../../domain/services/safety_check_prompt.dart';

/// Asks Gemini for a safety verdict through Firebase AI Logic.
class SafetyCheckCloudDatasource {
  SafetyCheckCloudDatasource(this._generate);

  factory SafetyCheckCloudDatasource.gemini() {
    final model = FirebaseAI.googleAI().generativeModel(
      model: AppConfig.aiInsightsModel,
      systemInstruction: Content.system(SafetyCheckPrompt.systemInstruction),
      // The filter has to read messages about self-harm to flag them, so
      // Gemini must not refuse them. Its output is only one of the labels.
      safetySettings: [
        for (final category in [
          HarmCategory.harassment,
          HarmCategory.hateSpeech,
          HarmCategory.sexuallyExplicit,
          HarmCategory.dangerousContent,
        ])
          SafetySetting(category, HarmBlockThreshold.none, null),
      ],
      generationConfig: GenerationConfig(
        temperature: 0,
        responseMimeType: 'application/json',
        responseSchema: Schema.enumString(enumValues: SafetyCheckPrompt.labels),
      ),
    );
    return SafetyCheckCloudDatasource(
      (prompt) async =>
          (await model.generateContent([Content.text(prompt)])).text,
    );
  }

  final Future<String?> Function(String prompt) _generate;

  Future<String?> generate(String prompt) => _generate(prompt);
}
