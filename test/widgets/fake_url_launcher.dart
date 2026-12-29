import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records the addresses url_launcher is asked to open. With [opens] false
/// it reports that nothing could open them.
List<String> mockUrlLauncher(WidgetTester t, {bool opens = true}) {
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  final opened = <String>[];
  final messenger = t.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'launch') {
      opened.add((call.arguments as Map)['url'] as String);
    }
    return opens;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return opened;
}
