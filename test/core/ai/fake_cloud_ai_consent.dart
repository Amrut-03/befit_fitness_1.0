import 'package:fitness_app/core/ai/cloud_ai_consent.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

/// An in-memory Hive box with just what the consent store and the insights
/// cache use.
class MemoryBox extends Fake implements Box<dynamic> {
  final _entries = <dynamic, dynamic>{};

  @override
  dynamic get(dynamic key, {dynamic defaultValue}) =>
      _entries[key] ?? defaultValue;

  @override
  Future<void> put(dynamic key, dynamic value) async => _entries[key] = value;
}

/// A real [CloudAiConsentStore] over a [MemoryBox], signed in as "alice".
Future<CloudAiConsentStore> consentStore({required bool allowed}) async {
  final store = CloudAiConsentStore(MemoryBox(), () => 'alice');
  if (allowed) await store.setAllowed(true);
  return store;
}
