import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import '../e2ee/oc_sealed.dart';

/// The keys made from a backup password (scrypt): [key] encrypts the backup, [check] goes to the server so a wrong
/// password is told before downloading. The password itself is never kept or sent.
///
/// The settings and the salt travel with the backup ([meta]). They are fixed for version 1: a backup that asks for
/// weaker ones is refused, so nobody who changes it on the way can make the password easier to guess.
class OcBackupKey {
  const OcBackupKey({required this.key, required this.check, required this.salt});

  final Uint8List key, salt;
  final String check;

  static const n = 1 << 15, r = 8, p = 3;

  /// slow on purpose (about a second on a phone): call it in an isolate
  static OcBackupKey derive(String password, [Uint8List? salt]) {
    final s = salt ?? OcFileCrypto.randomBytes(16);
    final out = (Scrypt()..init(ScryptParameters(n, r, p, 64, s))).process(Uint8List.fromList(utf8.encode(password)));
    return OcBackupKey(key: out.sublist(0, 32), check: base64Encode(out.sublist(32)), salt: s);
  }

  /// how the key was made, as the backup says it (read by the next phone)
  Map<String, Object?> get meta => {'kdf': 'scrypt', 'n': n, 'r': r, 'p': p, 'salt': base64Encode(salt)};

  /// the salt of a backup's [meta]; null: not one this app can open
  static Uint8List? saltOf(Map<String, Object?> meta) {
    if (meta['kdf'] != 'scrypt' || meta['n'] != n || meta['r'] != r || meta['p'] != p) return null;
    try {
      final s = base64Decode(meta['salt'] as String);
      return s.length < 16 ? null : s;
    } catch (_) {
      return null;
    }
  }
}

/// The backup file, version 1: `TBK1` · nonce (12) · AES-256-GCM( gzip( JSON ) ) · tag (16). Changed or cut bytes, or
/// another key, don't open.
abstract final class OcBackupFile {
  static const version = 1;
  static final _magic = Uint8List.fromList(ascii.encode('TBK1'));

  /// the encrypted file and its SHA-256 (hex); in an isolate
  static ({Uint8List data, String sha}) seal(Map<String, Object?> content, Uint8List key) {
    final body = OcFileCrypto.seal(gzip.encode(utf8.encode(jsonEncode(content))), key);
    final data = Uint8List(_magic.length + body.length)
      ..setAll(0, _magic)
      ..setAll(_magic.length, body);
    return (data: data, sha: OcFileCrypto.sha256Hex(data));
  }

  /// opens what [seal] made; throws when it can't; in an isolate
  static Map<String, Object?> open(Uint8List data, Uint8List key) {
    for (var i = 0; i < _magic.length; i++) {
      if (data.length <= i || data[i] != _magic[i]) throw const FormatException('not a backup');
    }
    final plain = OcFileCrypto.decrypt(Uint8List.sublistView(data, _magic.length), base64Encode(key));
    return jsonDecode(utf8.decode(gzip.decode(plain))) as Map<String, Object?>;
  }
}
