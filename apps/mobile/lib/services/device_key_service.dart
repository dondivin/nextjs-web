import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import '../app/app.locator.dart';
import '../constants/oc_storage_keys.dart';
import 'storage_service.dart';

/// The key of this phone (docs/CHAT-MOBILE-API.md §8.13). A P-256 key pair made once, the first time the app asks for a
/// code. The private half stays in the keychain / keystore (secure storage) and is never sent anywhere; the public half
/// goes to the server with the first sign-in. With it the phone proves who it is (`proof`) and gets a new token when the
/// old one has run out, like WhatsApp's registration but with short tokens, so nobody types a code again until the
/// server ends this phone (signed out, replaced by another phone, account deleted).
class DeviceKeyService {
  final _storage = locator<StorageService>();
  static final _curve = ECCurve_secp256r1();

  BigInt? _d;

  /// the private number d (made and kept on the first call)
  Future<BigInt> _private() async {
    if (_d != null) return _d!;
    final had = await _storage.readSecret(OcStorageKeys.deviceKey);
    if (had != null && RegExp(r'^[0-9a-f]{64}$').hasMatch(had)) return _d = BigInt.parse(had, radix: 16);
    final rnd = Random.secure();
    BigInt d;
    do {
      d = _fromBytes(Uint8List.fromList([for (var i = 0; i < 32; i++) rnd.nextInt(256)]));
    } while (d < BigInt.one || d >= _curve.n);
    await _storage.writeSecret(OcStorageKeys.deviceKey, d.toRadixString(16).padLeft(64, '0'));
    return _d = d;
  }

  /// there is a key on this phone (made by an earlier sign-in)
  Future<bool> exists() async => (await _storage.readSecret(OcStorageKeys.deviceKey)) != null;

  /// the public half: the point 04 · x · y (65 bytes), base64url without padding (`device.key` of `auth-start`)
  Future<String> publicKey() async {
    final q = (_curve.G * await _private())!;
    return _b64(q.getEncoded(false));
  }

  /// [message] signed (ECDSA P-256 / SHA-256, deterministic): base64url of the 64 bytes r · s
  Future<String> sign(String message) async {
    final signer = ECDSASigner(SHA256Digest(), HMac(SHA256Digest(), 64))..init(true, PrivateKeyParameter<ECPrivateKey>(ECPrivateKey(await _private(), _curve)));
    final s = signer.generateSignature(Uint8List.fromList(utf8.encode(message))) as ECSignature;
    return _b64(Uint8List.fromList([..._to32(s.r), ..._to32(s.s)]));
  }

  /// the proof for `session-renew`: the time now and the signature of `oc-renew:v1:<device>:<time>`
  Future<({int at, String sig})> proof(String deviceId) async {
    final at = DateTime.now().millisecondsSinceEpoch;
    return (at: at, sig: await sign('oc-renew:v1:$deviceId:$at'));
  }

  /// whether [sig] is [message] signed by [publicKey] (the server does this; the phone only in tests)
  static bool verify(String publicKey, String message, String sig) {
    final q = _curve.curve.decodePoint(_unb64(publicKey));
    final raw = _unb64(sig);
    if (q == null || raw.length != 64) return false;
    final v = ECDSASigner(SHA256Digest())..init(false, PublicKeyParameter<ECPublicKey>(ECPublicKey(q, _curve)));
    return v.verifySignature(Uint8List.fromList(utf8.encode(message)), ECSignature(_fromBytes(raw.sublist(0, 32)), _fromBytes(raw.sublist(32))));
  }

  static BigInt _fromBytes(Uint8List b) => b.fold(BigInt.zero, (a, x) => (a << 8) | BigInt.from(x));
  static Uint8List _to32(BigInt v) => Uint8List.fromList([for (var i = 31; i >= 0; i--) ((v >> (8 * i)) & BigInt.from(255)).toInt()]);
  static String _b64(Uint8List b) => base64Url.encode(b).replaceAll('=', '');
  static Uint8List _unb64(String s) => base64Url.decode(base64Url.normalize(s));
}
