import 'dart:async';

import 'package:fitness_app/core/ai/cloud_ai_consent.dart';
import 'package:fitness_app/core/ai/on_device_llm.dart';
import 'package:flutter/foundation.dart';

import '../../domain/repositories/coach_safety_checker.dart';
import '../../domain/services/safety_check_prompt.dart';
import '../datasources/safety_check_cloud_datasource.dart';

/// Checks a message with the model that will answer it: on-device when it's
/// ready, so nothing extra leaves the phone, otherwise in the cloud.
class CoachSafetyCheckerImpl implements CoachSafetyChecker {
  CoachSafetyCheckerImpl({
    required this.onDevice,
    required this.cloud,
    required this.consent,
    this.cloudTimeout = const Duration(seconds: 15),
    this.cloudAttempts = 1,
  }) : assert(cloudAttempts > 0);

  final OnDeviceLlm onDevice;
  final SafetyCheckCloudDatasource cloud;

  /// Checked before anything is sent to Gemini.
  final CloudAiConsentStore consent;

  /// How long each cloud attempt may take.
  final Duration cloudTimeout;

  /// How often the cloud is asked before a timeout is reported.
  final int cloudAttempts;

  /// Enough for a label with a few words around it.
  static const _maxOutputChars = 80;

  @override
  Future<SafetyVerdict> check(
    String question, {
    String? previousQuestion,
  }) async {
    final prompt = SafetyCheckPrompt.build(
      question,
      previousQuestion: previousQuestion,
    );
    if (await onDevice.status() == OnDeviceModelStatus.ready) {
      try {
        return await _onDevice(prompt);
      } catch (e) {
        debugPrint('On-device safety check failed, using cloud: $e');
      }
    }
    final verdict = SafetyCheckPrompt.parse(await _cloud(prompt));
    if (verdict == SafetyVerdict.unclear) {
      throw const FormatException('Safety check returned no verdict');
    }
    return verdict;
  }

  /// Only timeouts are retried: asking again after a rate limit would use up
  /// more of the quota, and being offline won't change in a moment.
  Future<String?> _cloud(String prompt) async {
    for (var attempt = 1; ; attempt++) {
      // Every attempt: consent can be withdrawn while the last one runs.
      consent.ensureAllowed();
      try {
        return await cloud.generate(prompt).timeout(cloudTimeout);
      } on TimeoutException {
        if (attempt >= cloudAttempts) rethrow;
      }
    }
  }

  Future<SafetyVerdict> _onDevice(String prompt) async {
    final tokens = await onDevice.generate(
      prompt,
      systemInstruction: SafetyCheckPrompt.systemInstruction,
      temperature: 0,
    );
    final out = StringBuffer();
    // Leaving the loop cancels the stream, which stops generation.
    await for (final t in tokens) {
      out.write(t);
      if (out.length >= _maxOutputChars) break;
    }
    return SafetyCheckPrompt.parse(out.toString());
  }
}
