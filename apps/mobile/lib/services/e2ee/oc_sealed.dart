import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// What a sealed message says, once opened (the Signal plaintext, JSON). The server sees none of it: `text` is ""
/// and the attachment is an opaque file whose key travels here.
///
/// ```json
/// {"v":1,"text":"…","sticker":"/stickers/…",
///  "image":{"url":"/api/chat-files/…","key":"<base64>","sha":"<hex>","w":800,"h":600},
///  "voice":{"url":"…","key":"…","sha":"…","dur":4.2,"peaks":[…]}}
/// ```
class OcEnvelope {
  const OcEnvelope({this.text = '', this.sticker, this.image, this.voice, this.video, this.doc, this.fwd = false});

  final String text;

  /// forwarded (sent on by the phone: the server can't mark a sealed copy)
  final bool fwd;
  final String? sticker;
  final OcSealedFile? image, voice, video, doc;

  Map<String, Object?> toJson() => {
        'v': 1,
        'text': text,
        if (sticker != null) 'sticker': sticker,
        if (image != null) 'image': image!.toJson(),
        if (voice != null) 'voice': voice!.toJson(),
        if (video != null) 'video': video!.toJson(),
        if (doc != null) 'doc': doc!.toJson(),
        if (fwd) 'fwd': true,
      };

  static OcEnvelope fromJson(Map<String, Object?> j) => OcEnvelope(
        text: j['text'] as String? ?? '',
        sticker: j['sticker'] as String?,
        image: j['image'] is Map ? OcSealedFile.fromJson((j['image'] as Map).cast<String, Object?>()) : null,
        voice: j['voice'] is Map ? OcSealedFile.fromJson((j['voice'] as Map).cast<String, Object?>()) : null,
        video: j['video'] is Map ? OcSealedFile.fromJson((j['video'] as Map).cast<String, Object?>()) : null,
        doc: j['doc'] is Map ? OcSealedFile.fromJson((j['doc'] as Map).cast<String, Object?>()) : null,
        fwd: j['fwd'] == true,
      );

  Uint8List encode() => Uint8List.fromList(utf8.encode(jsonEncode(toJson())));
  static OcEnvelope decode(List<int> bytes) => fromJson(jsonDecode(utf8.decode(bytes)) as Map<String, Object?>);
}

/// An encrypted attachment: where it is ([url], from `file`), its key, and the digest of the encrypted bytes
/// ([sha], hex: checked after downloading, as the server checked it on upload). A photo's size, a voice's length.
class OcSealedFile {
  const OcSealedFile({required this.url, required this.key, required this.sha, this.thumb, this.w, this.h, this.dur, this.peaks, this.name, this.mime, this.size});

  final String url, key, sha;
  final String? thumb;
  final int? w, h;
  final double? dur;
  final List<double>? peaks;

  /// a document's name and type; a video's or document's size in bytes
  final String? name, mime;
  final int? size;

  Map<String, Object?> toJson() => {
        'url': url,
        'key': key,
        'sha': sha,
        if (thumb != null) 'thumb': thumb,
        if (w != null) 'w': w,
        if (h != null) 'h': h,
        if (dur != null) 'dur': dur,
        if (peaks != null) 'peaks': peaks,
        if (name != null) 'name': name,
        if (mime != null) 'mime': mime,
        if (size != null) 'size': size,
      };

  static OcSealedFile fromJson(Map<String, Object?> j) => OcSealedFile(
        url: j['url'] as String? ?? '',
        key: j['key'] as String? ?? '',
        sha: j['sha'] as String? ?? '',
        thumb: j['thumb'] as String?,
        w: (j['w'] as num?)?.toInt(),
        h: (j['h'] as num?)?.toInt(),
        dur: (j['dur'] as num?)?.toDouble(),
        peaks: (j['peaks'] as List?)?.map((e) => (e as num).toDouble()).toList(),
        name: j['name'] as String?,
        mime: j['mime'] as String?,
        size: (j['size'] as num?)?.toInt(),
      );
}

/// Attachments: AES-256-GCM with a new random key per file; the file is nonce (12 bytes) · ciphertext · tag (16).
class OcFileCrypto {
  static final _random = Random.secure();

  static Uint8List randomBytes(int n) => Uint8List.fromList(List<int>.generate(n, (_) => _random.nextInt(256)));

  /// the encrypted bytes, their key (base64) and SHA-256 (hex)
  static ({Uint8List data, String key, String sha}) encrypt(List<int> plain) {
    final key = randomBytes(32), nonce = randomBytes(12);
    final gcm = GCMBlockCipher(AESEngine())..init(true, AEADParameters(KeyParameter(key), 128, nonce, Uint8List(0)));
    final out = gcm.process(Uint8List.fromList(plain));
    final data = Uint8List(12 + out.length)
      ..setAll(0, nonce)
      ..setAll(12, out);
    return (data: data, key: base64Encode(key), sha: sha256Hex(data));
  }

  /// opens what [encrypt] made; throws when the key is wrong or the bytes were changed
  static Uint8List decrypt(List<int> data, String key) {
    if (data.length < 12 + 16) throw const FormatException('too short');
    final bytes = Uint8List.fromList(data);
    final gcm = GCMBlockCipher(AESEngine())..init(false, AEADParameters(KeyParameter(base64Decode(key)), 128, bytes.sublist(0, 12), Uint8List(0)));
    return gcm.process(bytes.sublist(12));
  }

  static String sha256Hex(List<int> data) {
    final d = SHA256Digest().process(Uint8List.fromList(data));
    final b = StringBuffer();
    for (final x in d) {
      b.write(x.toRadixString(16).padLeft(2, '0'));
    }
    return b.toString();
  }
}
