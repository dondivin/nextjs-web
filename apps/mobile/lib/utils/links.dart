/// Web links in a message: found, opened, compared. The same list of endings as the server's (`src/chat/links.ts`).
abstract final class OcLinks {
  static const _tlds = 'com|net|org|io|bet|xyz|me|co|ly|app|link|site|online|info|biz|tv|gg';

  /// what the rule against links looks for
  static final _any = RegExp(r'(https?://|www\.|t\.me/|wa\.me/|\b[a-z0-9-]{2,}\.(' '$_tlds' r')\b)', caseSensitive: false);

  /// a whole link; not the end of an e-mail address
  static final _whole = RegExp(r'(?<![@.\w-])(?:https?://[^\s<>"]+|www\.[^\s<>"]+|(?:[a-z0-9-]+\.)+(?:' '$_tlds' r')\b(?:[/?#][^\s<>"]*)?)', caseSensitive: false);

  /// a phone number written as a link stays under the rule for phone numbers
  static final _phoneLink = RegExp(r'^(https?://)?(www\.)?(wa\.me|api\.whatsapp\.com)\b', caseSensitive: false);
  static final _end = RegExp(r'''[.,;:!?'")\]]+$''');

  static bool has(String text) => _any.hasMatch(text);

  /// where the links are in [text], without the full stop or bracket after them
  static List<({int start, int end, String url})> all(String text) => [
        for (final m in _whole.allMatches(text))
          if (m[0]!.replaceFirst(_end, '') case final u when u.isNotEmpty) (start: m.start, end: m.start + u.length, url: u),
      ];

  static String? first(String text) => all(text).firstOrNull?.url;

  /// [text] with its links taken out: their numbers and letters aren't what the other rules are about
  static String without(String text) => text.replaceAllMapped(_whole, (m) => _phoneLink.hasMatch(m[0]!) ? m[0]! : ' ');

  /// the address to open or to ask the preview of: with https:// when it was left out; null: not a web page
  static Uri? uri(String url) {
    final u = Uri.tryParse(url.contains('://') ? url : 'https://$url');
    return u != null && const {'http', 'https'}.contains(u.scheme.toLowerCase()) && u.host.isNotEmpty ? u : null;
  }

  static String _same(String url) {
    final u = uri(url);
    return u == null ? url : '${u.host.toLowerCase()}${u.path.replaceFirst(RegExp(r'/$'), '')}?${u.query}';
  }

  /// whether [url] is one of the links of [text] (a preview belongs to its link: one for another page isn't shown)
  static bool holds(String text, String url) {
    final want = _same(url);
    return all(text).any((l) => _same(l.url) == want);
  }
}
