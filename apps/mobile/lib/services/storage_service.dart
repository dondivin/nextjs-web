import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stacked/stacked_annotations.dart';

import 'oc_secrets.dart';

/// Everything the app keeps on the device: secrets (the sign-in token) in the keychain / keystore, the rest
/// (theme, style, last configuration) in preferences. Keys: lib/constants/oc_storage_keys.dart.
class StorageService implements InitializableDependency {
  StorageService({FlutterSecureStorage? secure, SharedPreferences? prefs})
      : _secure = secure ?? const FlutterSecureStorage(),
        _prefs = prefs;

  final FlutterSecureStorage _secure;
  SharedPreferences? _prefs;

  @override
  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  SharedPreferences get _p {
    final p = _prefs;
    if (p == null) throw StateError('StorageService used before init()');
    return p;
  }

  String? read(String key) => _p.getString(key);
  Future<void> write(String key, String? value) async => value == null ? await _p.remove(key) : await _p.setString(key, value);

  /// null: none, or one that can never be opened again. Throws [OcSecretsBusy] when the phone can't give it now.
  Future<String?> readSecret(String key) => OcSecrets.read(key, storage: _secure);
  Future<void> writeSecret(String key, String? value) => value == null ? _secure.delete(key: key) : _secure.write(key: key, value: value);
}
