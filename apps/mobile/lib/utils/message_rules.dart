import 'links.dart';

/// The message rules, checked on the phone before sending (docs/CHAT-MOBILE-API.md §10; same order as `checkMessage`
/// in the website's engine.ts). The server checks again. Each check returns the translation key of the problem (and
/// its values), or null. The team skips every rule except the length. Promo codes are left to the server: only
/// chats that aren't encrypted refuse them ("the door code: 1234" is fine between two people).
abstract final class OcMessageRules {
  static final _email = RegExp(r'[^\s@]+@[^\s@]+\.[^\s@]+');
  static final _phone = RegExp(r'(\+?\d[\d\s().-]{7,}\d)');
  static final _scam = RegExp(
      r'(fixed\s*-?\s*match|sure\s*(odds|win|tips?)|guaranteed\s*(win|odds|profit)|vip\s*tips?|send\s*(me\s*)?money|mobile\s*money|inbox\s*me|dm\s*me|whatsapp\s*me|telegram\s*me)',
      caseSensitive: false);
  static final _spam = RegExp(r'(.)\1{9,}');

  /// banned words are compared without case, spaces, punctuation or l33t (`1d10t`)
  static String normalise(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[0@]'), 'o')
      .replaceAll(RegExp(r'[1!|]'), 'i')
      .replaceAll('3', 'e')
      .replaceAll('4', 'a')
      .replaceAll(RegExp(r'[5$]'), 's')
      .replaceAll('7', 't')
      .replaceAll(RegExp('[^a-z]'), '');

  /// [shared]: a room many people read (slow mode and "repeat" apply); [slowLeft]: seconds of slow mode left;
  /// [lastText] / [lastAt]: my previous message in this room (repeat check); [links]: web links are allowed there
  /// (`ChatService.mayLink`), and the words when not ([linkRule]).
  static (String, Map<String, Object>)? check(
    String text, {
    required int maxLength,
    required bool team,
    bool muted = false,
    bool shared = false,
    bool links = false,
    String linkRule = 'rule.noLinks',
    int slowLeft = 0,
    List<String> bannedWords = const [],
    String? lastText,
    DateTime? lastAt,
    DateTime? now,
  }) {
    if (text.characters.length > maxLength) return ('chat.err.tooLong', {'n': maxLength});
    if (team) return null;
    if (muted) return ('rule.muted', const {});
    if (shared && slowLeft > 0) return ('rule.slow', {'s': slowLeft});
    if (!links && OcLinks.has(text)) return (linkRule, const {});
    if (links) text = OcLinks.without(text);   // (a link's own numbers aren't a phone number)
    if (_email.hasMatch(text)) return ('rule.emails', const {});
    if (_phone.hasMatch(text) && text.replaceAll(RegExp(r'\D'), '').length >= 8) return ('rule.phones', const {});
    if (_scam.hasMatch(text)) return ('rule.scams', const {});
    final n = normalise(text);
    for (final w in bannedWords) {
      final b = w.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
      if (b.isNotEmpty && n.contains(b)) return ('rule.language', const {});
    }
    final letters = text.replaceAll(RegExp('[^A-Za-z]'), '');
    if (letters.length >= 12 && letters.replaceAll(RegExp('[^A-Z]'), '').length / letters.length > .7) return ('rule.caps', const {});
    if (_spam.hasMatch(text)) return ('rule.spam', const {});
    final at = now ?? DateTime.now();
    if (shared && lastText != null && lastAt != null && text.toLowerCase() == lastText.toLowerCase() && at.difference(lastAt) < const Duration(minutes: 2)) {
      return ('rule.repeat', const {});
    }
    return null;
  }
}

extension on String {
  /// letters as people count them (emoji = 1)
  Iterable<int> get characters => runes;
}
