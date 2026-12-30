import 'dart:convert';
import 'dart:typed_data';

import 'package:libsignal_protocol_dart/libsignal_protocol_dart.dart';
import 'package:pointycastle/export.dart';

/// TalkBie on a second phone or tablet: what the main phone and the new one work out themselves, so the server can't put
/// a device of its own on an account (docs/ENCRYPTION.md, "Linked devices").
class OcLinked {
  OcLinked._();

  static const _rounds = 5200;

  /// The code both devices show: 30 digits in six groups of five, from both identity keys. A key swapped on the way gives
  /// another code. About half a second: call it away from the screen's thread.
  static String code({required String uid, required int n, required List<int> main, required List<int> linked}) {
    final sha = SHA512Digest(), keys = [...main, ...linked];
    var h = Uint8List.fromList([...utf8.encode('oc-code:v1:$uid:$n:'), ...keys]);
    for (var i = 0; i < _rounds; i++) {
      h = sha.process(Uint8List.fromList([...h, ...keys]));
    }
    final groups = <String>[];
    for (var g = 0; g < 6; g++) {
      var v = 0;
      for (var i = 0; i < 5; i++) {
        v = v * 256 + h[g * 5 + i];   // (40 bits)
      }
      groups.add('${v % 100000}'.padLeft(5, '0'));
    }
    return groups.join(' ');
  }

  /// what the main phone signs: this identity is device [n] of [uid]
  static Uint8List _said(String uid, int n, List<int> linked) => Uint8List.fromList([...utf8.encode('oc-link:v1:$uid:$n:'), ...linked]);

  static String sign(IdentityKeyPair main, {required String uid, required int n, required List<int> linked}) =>
      base64Encode(Curve.calculateSignature(main.getPrivateKey(), _said(uid, n, linked)));

  static bool signedBy(IdentityKey main, String? sig, {required String uid, required int n, required List<int> linked}) {
    if (sig == null) return false;
    try {
      return Curve.verifySignature(main.publicKey, _said(uid, n, linked), base64Decode(sig));
    } catch (_) {
      return false;
    }
  }
}
