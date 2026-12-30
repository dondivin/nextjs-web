// The fast file encryption gives exactly what pointycastle's gives, and the published examples.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/services/e2ee/oc_gcm.dart';
import 'package:oddsclub/services/e2ee/oc_sealed.dart';
import 'package:pointycastle/export.dart';

Uint8List hex(String s) => Uint8List.fromList([for (var i = 0; i < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16)]);

Uint8List mine(Uint8List plain, Uint8List key, Uint8List nonce) {
  final g = OcGcm(key, nonce), out = Uint8List(plain.length + 16)..setAll(0, plain);
  g.count(out, 0, plain.length);
  return out..setAll(plain.length, g.tag(out, 0, plain.length));
}

Uint8List theirs(Uint8List plain, Uint8List key, Uint8List nonce) =>
    (GCMBlockCipher(AESEngine())..init(true, AEADParameters(KeyParameter(key), 128, nonce, Uint8List(0)))).process(plain);

void main() {
  test('the examples of the GCM paper (AES-256, test cases 13 to 15)', () {
    final zero = Uint8List(32), n0 = Uint8List(12);
    expect(mine(Uint8List(0), zero, n0), hex('530f8afbc74536b9a963b4f1c4cb738b'));
    expect(mine(Uint8List(16), zero, n0), hex('cea7403d4d606b6e074ec5d3baf39d18d0d1c8a799996bf0265b98b5d48ab919'));
    expect(
      mine(
        hex('d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b391aafd255'),
        hex('feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308'),
        hex('cafebabefacedbaddecaf888'),
      ),
      hex('522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662898015adb094dac5d93471bdec1a502270e3cc6c'),
    );
  });

  test('the same bytes as pointycastle, for every length up to 100 and some longer', () {
    final r = Random(7);
    Uint8List some(int n) => Uint8List.fromList([for (var i = 0; i < n; i++) r.nextInt(256)]);
    for (final n in [for (var i = 0; i <= 100; i++) i, 1000, 4096, 65537]) {
      final plain = some(n), key = some(32), nonce = some(12);
      expect(mine(plain, key, nonce), theirs(plain, key, nonce), reason: '$n bytes');
    }
  });

  test('a file: opens with its key only, and not when a byte was changed; also what older versions sent', () async {
    final plain = Uint8List.fromList([for (var i = 0; i < 300000; i++) i * 7 & 255]);
    final e = await OcFileCrypto.encryptAway(plain);
    expect(await OcFileCrypto.openAway(e.data, key: e.key, sha: e.sha), plain);
    expect(OcFileCrypto.sha256Hex(e.data), e.sha);
    await expectLater(OcFileCrypto.openAway(e.data, key: e.key, sha: 'no'), throwsFormatException);
    await expectLater(OcFileCrypto.openAway(e.data, key: base64Encode(Uint8List(32))), throwsFormatException);
    for (final at in [0, 12, 150000, e.data.length - 1]) {
      final bad = Uint8List.fromList(e.data)..[at] ^= 1;
      expect(() => OcFileCrypto.decrypt(bad, e.key), throwsFormatException, reason: 'byte $at');
    }
    expect(() => OcFileCrypto.decrypt(Uint8List(20), e.key), throwsFormatException);
    final key = OcFileCrypto.randomBytes(32), nonce = OcFileCrypto.randomBytes(12), small = Uint8List.sublistView(plain, 0, 5000);
    expect(OcFileCrypto.decrypt([...nonce, ...theirs(small, key, nonce)], base64Encode(key)), small);
  });

  test('fast enough: 4 MB in well under a second', () {
    final b = Uint8List(4 * 1024 * 1024);
    OcFileCrypto.encrypt(Uint8List(200000));
    final w = Stopwatch()..start();
    final e = OcFileCrypto.encrypt(b);
    final sealed = w.elapsedMilliseconds;
    OcFileCrypto.decrypt(e.data, e.key);
    printOnFailure('sealed in $sealed ms, opened in ${w.elapsedMilliseconds - sealed} ms');
    expect(w.elapsedMilliseconds, lessThan(1500));
  });
}
