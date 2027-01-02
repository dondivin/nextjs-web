import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The phone could not give a secret **now** (locked, busy). It may be there: nothing is made in its place, nobody is signed out.
class OcSecretsBusy implements Exception {
  const OcSecretsBusy(this.key, this.cause);
  final String key;
  final Object cause;

  @override
  String toString() => 'OcSecretsBusy($key): ${'$cause'.split('\n').first}';
}

/// The one way secrets are read from the keychain / keystore (StorageService, the key of the database, a push while the app is closed).
/// What comes back says which of three things happened:
///
/// - a value, or null: it was never kept;
/// - null too, and it is deleted, when it **can't ever be opened again**. Android: files brought back by Google's backup to another phone,
///   or after the app was installed again, without the key that opens them (it never leaves the old install). Tried once, never again;
/// - [OcSecretsBusy]: it couldn't be read now. Tried a few times first.
abstract final class OcSecrets {
  /// how long to wait before each new try (tests make them short)
  static List<Duration> waits = const [Duration(milliseconds: 150), Duration(milliseconds: 500)];

  /// the plugin forgets to answer after some errors
  static const answerWithin = Duration(seconds: 5);

  static Future<String?> read(String key, {FlutterSecureStorage storage = const FlutterSecureStorage()}) async {
    for (var n = 0; ; n++) {
      try {
        final v = await storage.read(key: key).timeout(answerWithin);
        if (v != null && !v.contains('\uFFFD')) return v;
        if (v == null) {
          // (a locked iPhone says "none" for one it has: asked in another way)
          if (!await storage.containsKey(key: key).timeout(answerWithin)) return null;
          throw StateError('there, but not given');
        }
        // (opened with a wrong key: now and then that gives rubbish, not an error)
        return await _drop(key, storage, 'not text');
      } catch (e) {
        if (isLost(e)) return _drop(key, storage, e);
        if (e is TimeoutException || n >= waits.length) throw OcSecretsBusy(key, e);
        await Future<void>.delayed(waits[n]);
      }
    }
  }

  static Future<String?> _drop(String key, FlutterSecureStorage storage, Object why) async {
    debugPrint('[OcSecrets] $key can\'t be opened any more, forgotten: ${'$why'.split('\n').first}');
    try {
      await storage.delete(key: key).timeout(answerWithin);
    } catch (_) {}   // (the next one written takes its place)
    return null;
  }

  /// Can what gave [e] never be opened again? Only what is known to be so; anything else may pass.
  /// Android: when the keystore can't open the plugin's own key, the plugin makes a new one at once, so these stay true.
  /// iPhone: errSecDecode.
  @visibleForTesting
  static bool isLost(Object e) {
    if (e is! PlatformException) return false;
    if (e.details == -26275) return true;
    final first = '${e.details}'.split('\n').first;
    return const ['BadPaddingException', 'AEADBadTagException', 'IllegalBlockSizeException', 'KeyPermanentlyInvalidatedException', 'bad base-64'].any(first.contains);
  }
}
