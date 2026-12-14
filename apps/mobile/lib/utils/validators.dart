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
}
