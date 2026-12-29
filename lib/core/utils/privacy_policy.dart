import 'package:fitness_app/core/config/app_config.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the privacy policy in the browser. If nothing can open it, the
/// address is shown so it can still be read.
Future<void> openPrivacyPolicy(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(AppConfig.privacyPolicyUrl),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    // Handled below.
  }
  if (!opened) {
    messenger.showSnackBar(
      const SnackBar(content: Text(AppConfig.privacyPolicyUrl)),
    );
  }
}
