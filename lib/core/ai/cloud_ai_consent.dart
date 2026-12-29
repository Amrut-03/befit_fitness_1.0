import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive/hive.dart';

/// Thrown instead of calling Gemini when the user hasn't turned cloud AI on.
class CloudAiConsentRequiredException implements Exception {
  const CloudAiConsentRequiredException();

  @override
  String toString() => 'CloudAiConsentRequiredException';
}

/// Whether the signed-in user allows their data to be sent to Gemini.
///
/// Off until they turn it on. The choice is stored per uid in a box that is
/// cleared on logout, so it never carries over to another account.
class CloudAiConsentStore {
  CloudAiConsentStore(this._box, this._currentUid);

  final Box<dynamic> _box;
  final String? Function() _currentUid;

  static String _key(String uid) => 'cloud_ai_consent_$uid';

  bool get isAllowed {
    final uid = _currentUid();
    return uid != null && _box.get(_key(uid)) == true;
  }

  Future<void> setAllowed(bool allowed) async {
    final uid = _currentUid();
    if (uid != null) await _box.put(_key(uid), allowed);
  }

  /// Call right before every request to Gemini.
  void ensureAllowed() {
    if (!isAllowed) throw const CloudAiConsentRequiredException();
  }
}

/// The consent choice for the UI. The data layer asks [CloudAiConsentStore].
class CloudAiConsentCubit extends Cubit<bool> {
  CloudAiConsentCubit(this._store) : super(_store.isAllowed);

  final CloudAiConsentStore _store;

  Future<void> setAllowed(bool allowed) async {
    await _store.setAllowed(allowed);
    if (!isClosed) emit(_store.isAllowed);
  }
}
