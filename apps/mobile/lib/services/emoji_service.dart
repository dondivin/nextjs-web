import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../app/app.locator.dart';
import '../constants/oc_storage_keys.dart';
import 'config_service.dart';
import 'storage_service.dart';

/// One emoji: the character, and its names (the first one, then other words for it) in English and French.
class OcEmojiItem {
  OcEmojiItem(this.char, this._en, this._fr, {this.toned = false});

  final String char;
  final String _en, _fr;

  /// it comes in the five skin tones
  final bool toned;

  /// what a screen reader says
  String name(String? locale) => (locale == 'fr' ? _fr : _en).split('|').first;

  /// every word it can be found by, without accents
  late final List<String> words = [for (final w in EmojiService.plain('$_en|$_fr').split(RegExp('[^a-z0-9]+'))) if (w.isNotEmpty) w];
}

typedef OcEmojiGroup = ({String id, List<OcEmojiItem> list});

/// The emoji to pick: all of them (Unicode's list and names, `assets/emojis.json`, made by `tool/gen_emojis.py`), the ones I
/// used last and the skin tones I chose, kept on this phone.
class EmojiService {
  /// how wide an emoji is drawn (tests: no emoji font)
  static double Function(String char) width = (char) {
    final p = TextPainter(text: TextSpan(text: char, style: const TextStyle(fontSize: 20)), textDirection: TextDirection.ltr)..layout();
    final w = p.width;
    p.dispose();
    return w;
  };

  List<OcEmojiGroup> groups = const [];
  Future<void>? _loading;
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final data = await rootBundle.load('assets/emojis.json');
      final all = jsonDecode(utf8.decode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes))) as List;
      // (an older phone doesn't know the newest ones: it draws a box, or the parts of it next to each other)
      final usual = width('😀');
      bool draws(String c) => (width(c) - usual).abs() < usual * .15;
      groups = [
        for (final g in all.cast<Map>())
          (
            id: g['k'] as String,
            list: [
              for (final e in (g['e'] as List).cast<List>())
                if ((e[3] as int) & 2 == 0 || draws(e[0] as String)) OcEmojiItem(e[0] as String, e[1] as String, e[2] as String, toned: (e[3] as int) & 1 != 0),
            ],
          ),
      ];
      _byChar = {for (final g in groups) for (final e in g.list) e.char: e};
    } catch (_) {
      _loading = null;   // (asked again the next time)
      rethrow;
    }
  }

  Map<String, OcEmojiItem> _byChar = const {};
  StorageService get _storage => locator<StorageService>();

  // ---- the last ones used ----
  static const _keep = 32;
  List<String>? _recent;

  /// the last ones I used, the newest first (as I chose them, tone included)
  List<String> get recent => _recent ??= [for (final x in _read(OcStorageKeys.recentEmoji, const []) as List) if (x is String) x];

  Future<void> used(String char) async {
    _recent = [char, ...recent.where((x) => x != char)].take(_keep).toList();
    await _storage.write(OcStorageKeys.recentEmoji, jsonEncode(_recent));
  }

  // ---- skin tones ----
  static const tones = ['🏻', '🏼', '🏽', '🏾', '🏿'];
  Map<String, String>? _tones;
  Map<String, String> get _mine => _tones ??= {for (final e in (_read(OcStorageKeys.emojiTones, const {}) as Map).entries) if (e.value is String) '${e.key}': e.value as String};

  /// [e] in the tone I chose for it
  String shown(OcEmojiItem e) => (e.toned ? _mine[e.char] : null) ?? e.char;

  /// without a tone, then the five
  static List<String> variants(OcEmojiItem e) {
    // (the tone goes behind the first character, in place of "draw it as an emoji" when that is there)
    final r = e.char.runes.toList(), rest = String.fromCharCodes(r.skip(r.length > 1 && r[1] == 0xFE0F ? 2 : 1));
    return [e.char, for (final t in tones) '${String.fromCharCode(r.first)}$t$rest'];
  }

  Future<void> tone(OcEmojiItem e, String variant) async {
    variant == e.char ? _mine.remove(e.char) : _mine[e.char] = variant;
    await _storage.write(OcStorageKeys.emojiTones, jsonEncode(_mine));
  }

  // ---- searching ----
  /// The emoji for some words ("heart red", "coeur"): each one begins a word of its names. The ones named like that come first.
  List<OcEmojiItem> search(String q) {
    if (_byChar[q.trim()] case final e?) return [e];
    final asked = [for (final w in plain(q).split(RegExp('[^a-z0-9]+'))) if (w.isNotEmpty) w];
    if (asked.isEmpty) return const [];
    final first = <OcEmojiItem>[], then = <OcEmojiItem>[], locale = locator<ConfigService>().config?.locale;
    for (final g in groups) {
      for (final e in g.list) {
        if (!asked.every((a) => e.words.any((w) => w.startsWith(a)))) continue;
        (plain(e.name(locale)).split(RegExp('[^a-z0-9]+')).any((w) => w == asked.first) ? first : then).add(e);
      }
    }
    return [...first, ...then].take(80).toList();
  }

  /// small letters without accents
  static String plain(String s) => String.fromCharCodes([
        for (final c in s.toLowerCase().replaceAll('œ', 'oe').replaceAll('æ', 'ae').runes) _bare[c] ?? c,
      ]);
  static final _bare = {
    for (final (to, from) in const [('a', 'àáâãäå'), ('c', 'ç'), ('e', 'èéêë'), ('i', 'ìíîï'), ('n', 'ñ'), ('o', 'òóôõöø'), ('u', 'ùúûü'), ('y', 'ýÿ')])
      for (final c in from.runes) c: to.codeUnitAt(0),
  };

  Object? _read(String key, Object other) {
    try {
      final v = jsonDecode(_storage.read(key) ?? 'null');
      return v is List && other is List || v is Map && other is Map ? v : other;
    } catch (_) {
      return other;
    }
  }
}
