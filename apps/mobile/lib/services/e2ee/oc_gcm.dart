import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// AES-GCM (NIST SP 800-38D) for files, with a 12-byte nonce and no extra data: the same bytes as pointycastle's
/// GCMBlockCipher, many times faster (that one takes over half a second for each MB). The block cipher is still pointycastle's;
/// what is here is the counter (GCTR) and the check sum (GHASH, one byte at a time with tables made from the key).
/// `test/unit/gcm_test.dart` compares the two, and checks the published examples.
class OcGcm {
  OcGcm(Uint8List key, Uint8List nonce) {
    if (nonce.length != 12) throw ArgumentError('12 bytes');
    _aes.init(true, KeyParameter(key));
    final h = Uint8List(16);
    _aes.processBlock(h, 0, h, 0);
    _prepare(h);
    _block.setAll(0, nonce);
    _block[15] = 1;
    _aes.processBlock(_block, 0, _first, 0);
  }

  final _aes = AESEngine();

  /// nonce and counter, and the first block (it hides the tag)
  final _block = Uint8List(16), _first = Uint8List(16);

  // ---- the counter ----
  /// turn [n] bytes of [b] from [at] into their encrypted form, or back, in place
  void count(Uint8List b, int at, int n) {
    final pad = Uint8List(16);
    final end = at + n;
    var c = 1;
    for (var i = at; i < end; i += 16) {
      c++;
      _block[12] = c >>> 24;
      _block[13] = c >>> 16;
      _block[14] = c >>> 8;
      _block[15] = c;
      _aes.processBlock(_block, 0, pad, 0);
      final m = end - i < 16 ? end - i : 16;
      for (var k = 0; k < m; k++) {
        b[i + k] ^= pad[k];
      }
    }
  }

  // ---- the check sum: numbers of 128 bits, as four of 32 (so that it is right on every phone) ----
  /// for each value of a byte: that byte (the first of the number) times the key's H
  final _t0 = Uint32List(256), _t1 = Uint32List(256), _t2 = Uint32List(256), _t3 = Uint32List(256);

  /// what the 8 bits pushed out at the end come back as, at the start
  static final Uint32List _back = () {
    final r = Uint32List(256);
    for (var i = 0; i < 256; i++) {
      var v = i;
      var out = 0;
      for (var k = 0; k < 8; k++) {
        final low = v & 1;
        v >>>= 1;
        out = (out >>> 1) ^ (low == 1 ? 0xE1000000 : 0);
      }
      r[i] = out;
    }
    return r;
  }();

  void _prepare(Uint8List h) {
    final d = ByteData.sublistView(h);
    var a = d.getUint32(0), b = d.getUint32(4), c = d.getUint32(8), e = d.getUint32(12);
    // (bit 0 is the highest one: H times 0x80, 0x40, …; the others are their sums)
    for (var bit = 0x80; bit > 0; bit >>= 1) {
      _t0[bit] = a;
      _t1[bit] = b;
      _t2[bit] = c;
      _t3[bit] = e;
      final low = e & 1;
      e = (e >>> 1) | ((c & 1) << 31);
      c = (c >>> 1) | ((b & 1) << 31);
      b = (b >>> 1) | ((a & 1) << 31);
      a = (a >>> 1) ^ (low == 1 ? 0xE1000000 : 0);
    }
    for (var i = 2; i < 256; i <<= 1) {
      for (var k = 1; k < i; k++) {
        _t0[i + k] = _t0[i] ^ _t0[k];
        _t1[i + k] = _t1[i] ^ _t1[k];
        _t2[i + k] = _t2[i] ^ _t2[k];
        _t3[i + k] = _t3[i] ^ _t3[k];
      }
    }
  }

  /// the 16 bytes that prove [n] encrypted bytes of [b] from [at] weren't changed
  Uint8List tag(Uint8List b, int at, int n) {
    var y0 = 0, y1 = 0, y2 = 0, y3 = 0;
    void times() {
      var z0 = 0, z1 = 0, z2 = 0, z3 = 0;
      for (var i = 15; i >= 0; i--) {
        final w = i < 4 ? y0 : i < 8 ? y1 : i < 12 ? y2 : y3;
        final v = (w >>> (24 - 8 * (i & 3))) & 0xFF;
        if (i != 15) {
          final out = z3 & 0xFF;
          z3 = (z3 >>> 8) | ((z2 & 0xFF) << 24);
          z2 = (z2 >>> 8) | ((z1 & 0xFF) << 24);
          z1 = (z1 >>> 8) | ((z0 & 0xFF) << 24);
          z0 = (z0 >>> 8) ^ _back[out];
        }
        z0 ^= _t0[v];
        z1 ^= _t1[v];
        z2 ^= _t2[v];
        z3 ^= _t3[v];
      }
      y0 = z0;
      y1 = z1;
      y2 = z2;
      y3 = z3;
    }

    final d = ByteData.sublistView(b, at, at + n), whole = n & ~15;
    for (var i = 0; i < whole; i += 16) {
      y0 ^= d.getUint32(i);
      y1 ^= d.getUint32(i + 4);
      y2 ^= d.getUint32(i + 8);
      y3 ^= d.getUint32(i + 12);
      times();
    }
    if (whole < n) {
      final last = Uint8List(16)..setRange(0, n - whole, b, at + whole), l = ByteData.sublistView(last);
      y0 ^= l.getUint32(0);
      y1 ^= l.getUint32(4);
      y2 ^= l.getUint32(8);
      y3 ^= l.getUint32(12);
      times();
    }
    final bits = n * 8;
    y2 ^= bits ~/ 0x100000000;
    y3 ^= bits & 0xFFFFFFFF;
    times();
    final out = Uint8List(16), o = ByteData.sublistView(out);
    o
      ..setUint32(0, y0)
      ..setUint32(4, y1)
      ..setUint32(8, y2)
      ..setUint32(12, y3);
    for (var i = 0; i < 16; i++) {
      out[i] ^= _first[i];
    }
    return out;
  }
}
