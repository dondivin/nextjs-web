/// What is odd about a link (the key of its words, `app.link.<name>`).
enum OcOddLink {
  /// "https://mybank.com@other.site": the part before the @ is only decoration
  hidden,

  /// letters of another alphabet that look like ours, or their coded form (xn--…)
  letters,

  /// a number instead of a name
  number,

  /// a program to install
  file,
}

/// Web links in a message: found, opened, compared. The same list of endings as the server's (`src/chat/links.ts`).
abstract final class OcLinks {
  static const _tlds = 'com|net|org|io|bet|xyz|me|co|ly|app|link|site|online|info|biz|tv|gg|fr|bi|rw|cd|ke|tz|ug|za|ng|gh|cm|sn|uk|ch|eu|nl|dev|gov|edu|blog|shop|store';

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

  static final _program = RegExp(r'\.(apk|apks|xapk|aab|ipa|mobileconfig|exe|msi|bat|cmd|scr|ps1|vbs|jar|dmg|pkg|deb|rpm)$', caseSensitive: false);
  static final _number = RegExp(r'^(0x[0-9a-f]+|[0-9]+)(\.(0x[0-9a-f]+|[0-9]+))*$', caseSensitive: false);
  static final _latin = RegExp('[a-z]', caseSensitive: false);

  /// Greek and Cyrillic: the alphabets with letters that look like ours
  static final _alike = RegExp('[\u0370-\u03ff\u0400-\u052f\u1f00-\u1fff]');

  /// the letters of those that can't be told from ours
  static final _twins = RegExp('^[аеорсухіјѕԁԛԝһӏοανυρικτχ0-9-]+\$');

  /// what to warn about before opening [url]; null: nothing. Looked at on the phone only, so also in an encrypted chat.
  static OcOddLink? odd(String url) {
    final u = uri(url);
    if (u == null) return null;
    if (u.userInfo.isNotEmpty) return OcOddLink.hidden;
    final host = _readable(u);
    if (host.contains(':') || _number.hasMatch(host)) return OcOddLink.number;
    for (final part in host.split('.')) {
      if (part.startsWith('xn--') || _alike.hasMatch(part) && (_latin.hasMatch(part) || _twins.hasMatch(part))) return OcOddLink.letters;
    }
    return _program.hasMatch(u.path) ? OcOddLink.file : null;
  }

  /// the host with its own letters (Uri writes those of other alphabets as %D0%B0)
  static String _readable(Uri u) {
    try {
      return Uri.decodeComponent(u.host).toLowerCase();
    } catch (_) {
      return u.host.toLowerCase();
    }
  }

  /// where [u] really goes, in letters that can't fool anyone ("xn--pple-43d.com", as a browser sees it)
  static String realHost(Uri u) => _readable(u).split('.').map((p) => p.runes.every((c) => c < 128) ? p : 'xn--${_puny(p)}').join('.');

  /// RFC 3492
  static String _puny(String label) {
    const base = 36, tMin = 1, tMax = 26;
    String digit(int d) => String.fromCharCode(d < 26 ? 97 + d : 22 + d);
    final points = label.runes.toList(), plain = points.where((c) => c < 128).toList();
    final out = StringBuffer(String.fromCharCodes(plain));
    if (plain.isNotEmpty) out.write('-');
    var n = 128, delta = 0, bias = 72, done = plain.length;
    while (done < points.length) {
      final next = points.where((c) => c >= n).reduce((a, b) => a < b ? a : b);
      delta += (next - n) * (done + 1);
      n = next;
      for (final c in points) {
        if (c < n) delta++;
        if (c != n) continue;
        var q = delta;
        for (var k = base;; k += base) {
          final t = k <= bias ? tMin : k >= bias + tMax ? tMax : k - bias;
          if (q < t) break;
          out.write(digit(t + (q - t) % (base - t)));
          q = (q - t) ~/ (base - t);
        }
        out.write(digit(q));
        // (the next one's bias)
        var d = done == plain.length ? delta ~/ 700 : delta ~/ 2, k = 0;
        d += d ~/ (done + 1);
        for (; d > (base - tMin) * tMax ~/ 2; k += base) {
          d ~/= base - tMin;
        }
        bias = k + (base - tMin + 1) * d ~/ (d + 38);
        delta = 0;
        done++;
      }
      delta++;
      n++;
    }
    return '$out';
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
