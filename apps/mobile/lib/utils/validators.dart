import 'dart:math' as math;

/// Checks done before calling the server, with the same rules as the server (apps/api/src/chat/service.ts),
/// so the app can show the error under the field at once. The server still checks everything itself.
/// Each returns the translation key of the problem, or null when the value is fine.
abstract final class OcValidators {
  /// EMAIL_RE of the server
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  /// NAME_RE of the server: 2–24 letters / digits, inside also space _ . ' -
  static final _name = RegExp(r"^[\p{L}\p{N}][\p{L}\p{N} _.'-]{0,22}[\p{L}\p{N}]$", unicode: true);

  static const passwordMin = 8;

  /// the name as the server stores it (trimmed, single spaces)
  static String cleanName(String raw) => raw.trim().replaceAll(RegExp(r'\s+'), ' ');

  static String? email(String raw) => _email.hasMatch(raw.trim().toLowerCase()) ? null : 'auth.err.email';

  static String? name(String raw) => _name.hasMatch(cleanName(raw)) ? null : 'auth.err.username';

  static String? password(String raw) => raw.length >= passwordMin ? null : 'auth.err.password';

  /// USERNAME of the server (apps/api/src/chat/username.ts): a letter, then 2–19 letters, digits or _
  static final _username = RegExp(r'^[a-z][a-z0-9_]{2,19}$');

  /// the @username as the server stores it: no @, lower case, no spaces
  static String cleanUsername(String raw) => raw.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();

  static String? username(String raw) => _username.hasMatch(cleanUsername(raw)) ? null : 'auth.err.handle';

  /// A ready @username for people who don't want to choose: the name's letters plus a few random digits
  /// ("Ana Bello" → ana_bello482). The server still says when it is taken.
  /// [digits]: the number at the end (100–999); random when left out.
  static String suggestUsername(String name, {int? digits}) {
    const plain = {'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', 'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', 'ÿ': 'y'};
    var base = cleanName(name).toLowerCase().split('').map((c) => plain[c] ?? c).join();
    base = base.replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^[_0-9]+|_+$'), '');
    if (base.length > 14) base = base.substring(0, 14).replaceAll(RegExp(r'_+$'), '');
    if (base.length < 3) base = 'talkbie';
    return '${base}_${digits ?? 100 + math.Random().nextInt(900)}';
  }
}
