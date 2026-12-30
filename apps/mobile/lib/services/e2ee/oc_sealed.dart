import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import '../../models/gif.dart';
import '../../models/place.dart';
import 'oc_gcm.dart';

/// What a sealed message says, once opened (the Signal plaintext, JSON). The server sees none of it: `text` is ""
/// and the attachment is an opaque file whose key travels here.
///
/// ```json
/// {"v":1,"text":"…","sticker":"/stickers/…",
///  "image":{"url":"/api/chat-files/…","key":"<base64>","sha":"<hex>","w":800,"h":600},
///  "voice":{"url":"…","key":"…","sha":"…","dur":4.2,"peaks":[…]}}
/// ```
class OcEnvelope {
  const OcEnvelope({this.text = '', this.sticker, this.image, this.voice, this.video, this.doc, this.once, this.caption = '', this.preview, this.quote, this.poll, this.place, this.contact, this.gif, this.fwd = false});

  final String text;

  /// forwarded (sent on by the phone: the server can't mark a sealed copy)
  final bool fwd;
  final String? sticker;
  final OcSealedFile? image, voice, video, doc;

  /// A view-once photo, and its [caption]. Not `image`: nothing shows, saves or downloads it before it is opened, and
  /// an older app (which doesn't know it) shows [text] instead.
  final OcSealedFile? once;
  final String caption;

  /// What the phone keeps of it: a view-once photo without its key or caption (mine as soon as it is sealed, someone
  /// else's once I opened it). Everything else stays as it is.
  OcEnvelope get kept => once == null ? this : OcEnvelope(text: text, once: const OcSealedFile(url: '', key: '', sha: ''), quote: quote);

  /// the preview of a link in the text (JSON of ApiMessagePreview): in here, the server only fetched it
  final Map<String, Object?>? preview;

  /// what the answered message said, as my phone had it `{text, kind?, thumb?, dur?}`: the other phone shows it even
  /// without that message
  final Map<String, Object?>? quote;

  /// a poll; [text] is its question (what an older app shows)
  final OcSealedPoll? poll;

  /// a place, or someone on TalkBie (their id); [text] is what an older app shows
  final OcPlace? place;
  final String? contact;

  /// a GIF of KLIPY (its address there, checked when it is read); [text] is "GIF"
  final OcGif? gif;

  Map<String, Object?> toJson() => {
        'v': 1,
        'text': text,
        if (sticker != null) 'sticker': sticker,
        if (image != null) 'image': image!.toJson(),
        if (voice != null) 'voice': voice!.toJson(),
        if (video != null) 'video': video!.toJson(),
        if (doc != null) 'doc': doc!.toJson(),
        if (once != null) 'once': {...once!.toJson(), if (caption.isNotEmpty) 'text': caption},
        if (preview != null) 'preview': preview,
        if (quote != null) 'quote': quote,
        if (poll != null) 'poll': poll!.toJson(),
        if (place != null) 'loc': place!.toJson(),
        if (contact != null) 'contact': {'uid': contact},
        if (gif != null) 'gif': gif!.toJson(),
        if (fwd) 'fwd': true,
      };

  static OcEnvelope fromJson(Map<String, Object?> j) => OcEnvelope(
        text: j['text'] as String? ?? '',
        sticker: j['sticker'] as String?,
        image: j['image'] is Map ? OcSealedFile.fromJson((j['image'] as Map).cast<String, Object?>()) : null,
        voice: j['voice'] is Map ? OcSealedFile.fromJson((j['voice'] as Map).cast<String, Object?>()) : null,
        video: j['video'] is Map ? OcSealedFile.fromJson((j['video'] as Map).cast<String, Object?>()) : null,
        doc: j['doc'] is Map ? OcSealedFile.fromJson((j['doc'] as Map).cast<String, Object?>()) : null,
        once: j['once'] is Map ? OcSealedFile.fromJson((j['once'] as Map).cast<String, Object?>()) : null,
        caption: j['once'] is Map ? (j['once'] as Map)['text'] as String? ?? '' : '',
        preview: (j['preview'] as Map?)?.cast<String, Object?>(),
        quote: j['quote'] is Map ? (j['quote'] as Map).cast<String, Object?>() : null,
        poll: OcSealedPoll.fromJson(j['poll']),
        place: OcPlace.parse(j['loc']),
        contact: _memberId(j['contact']),
        gif: OcGif.parse(j['gif']),
        fwd: j['fwd'] == true,
      );

  static String? _memberId(Object? j) => j is Map && j['uid'] is String && RegExp(r'^[a-f0-9]{24}$').hasMatch(j['uid'] as String) ? j['uid'] as String : null;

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

/// A sealed poll: its answers, and the [key] (base64, 32 bytes, new for each poll) its votes are sealed with. Whoever can read
/// the poll can read the votes; the server can't.
class OcSealedPoll {
  const OcSealedPoll({required this.options, required this.multi, required this.key});

  final List<String> options;
  final bool multi;
  final String key;

  Map<String, Object?> toJson() => {'options': options, if (multi) 'multi': true, 'key': key};

  static OcSealedPoll? fromJson(Object? j) {
    if (j is! Map || j['options'] is! List || j['key'] is! String) return null;
    // (written by another phone: no more, and no longer, than a poll can be)
    final options = [for (final x in (j['options'] as List).take(12)) if (x is String) String.fromCharCodes(x.runes.take(100))];
    return options.isEmpty ? null : OcSealedPoll(options: options, multi: j['multi'] == true, key: j['key'] as String);
  }

  /// [choice] ("0,2") of [uid] in the poll [id]. Both are inside: the server can't give a vote to someone else, or move it
  /// to another poll.
  String seal(String id, String uid, String choice) => base64Encode(OcFileCrypto.seal(utf8.encode(jsonEncode({'m': id, 'u': uid, 'c': choice})), base64Decode(key)));

  /// the choice, or null: not made with this poll's key, or not theirs
  String? open(String id, String uid, String sealed) {
    try {
      final j = jsonDecode(utf8.decode(OcFileCrypto.decrypt(base64Decode(sealed), key)));
      return j is Map && j['m'] == id && j['u'] == uid && j['c'] is String ? j['c'] as String : null;
    } catch (_) {
      return null;
    }
  }
}

/// Attachments: AES-256-GCM with a new random key per file; the file is nonce (12 bytes) · ciphertext · tag (16).
class OcFileCrypto {
  static final _random = Random.secure();

  static Uint8List randomBytes(int n) => Uint8List.fromList(List<int>.generate(n, (_) => _random.nextInt(256)));

  /// the encrypted bytes, their key (base64) and SHA-256 (hex)
  static ({Uint8List data, String key, String sha}) encrypt(List<int> plain) {
    final key = randomBytes(32), data = seal(plain, key);
    return (data: data, key: base64Encode(key), sha: sha256Hex(data));
  }

  /// the encrypted bytes with a [key] of my own (32 bytes); [decrypt] opens them
  static Uint8List seal(List<int> plain, Uint8List key) {
    final nonce = randomBytes(12), out = Uint8List(12 + plain.length + 16);
    out.setAll(0, nonce);
    out.setAll(12, plain);
    final gcm = OcGcm(key, nonce);
    gcm.count(out, 12, plain.length);
    out.setAll(12 + plain.length, gcm.tag(out, 12, plain.length));
    return out;
  }

  /// opens what [encrypt] made; throws when the key is wrong or the bytes were changed
  static Uint8List decrypt(List<int> data, String key) {
    if (data.length < 12 + 16) throw const FormatException('too short');
    final bytes = data is Uint8List ? data : Uint8List.fromList(data), n = bytes.length - 28;
    final gcm = OcGcm(base64Decode(key), Uint8List.sublistView(bytes, 0, 12));
    final tag = gcm.tag(bytes, 12, n);
    var wrong = 0;
    for (var i = 0; i < 16; i++) {
      wrong |= tag[i] ^ bytes[12 + n + i];
    }
    if (wrong != 0) throw const FormatException('wrong key, or changed');   // (checked before a byte of it is given out)
    final out = Uint8List.fromList(Uint8List.sublistView(bytes, 12, 12 + n));
    gcm.count(out, 0, n);
    return out;
  }

  // ---- away from the screen: a big file takes a while, and the app must go on moving ----
  /// under this it is done at once (starting the other thread would take longer)
  static const _small = 64 * 1024;

  /// [encrypt], in the background
  static Future<({Uint8List data, String key, String sha})> encryptAway(List<int> plain) async {
    if (plain.length < _small) return encrypt(plain);
    final p = plain is Uint8List ? plain : Uint8List.fromList(plain);
    return Isolate.run(() => encrypt(p));
  }

  /// The file [data] as it was before [encrypt] (its [key]), or as it came (no [key]), in the background; throws when it isn't
  /// the one with this [sha] (empty or null: not checked).
  static Future<Uint8List> openAway(Uint8List data, {String? key, String? sha}) async {
    if (data.length < _small) return _open(data, key, sha);
    return Isolate.run(() => _open(data, key, sha));
  }

  static Uint8List _open(Uint8List data, String? key, String? sha) {
    if (sha != null && sha.isNotEmpty && sha256Hex(data) != sha) throw const FormatException('checksum');
    return key == null ? data : decrypt(data, key);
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

/// [json] without the small pictures in it (`thumb`), to send it where there is little room
Object? ocWithoutThumbs(Object? json) => switch (json) {
      Map() => <String, Object?>{for (final e in json.entries) if (e.key != 'thumb') '${e.key}': ocWithoutThumbs(e.value)},
      List() => [for (final x in json) ocWithoutThumbs(x)],
      _ => json,
    };
