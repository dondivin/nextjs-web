import 'dart:convert';

/// A "forgot password" request made on this phone (docs/CHAT-MOBILE-API.md §8.1): only the phone that asked holds
/// [secret], so only it can finish. Kept in secure storage until done, cancelled, or refused.
class PendingReset {
  const PendingReset({required this.id, required this.secret, required this.email, required this.at});

  final String id;
  final String secret;
  final String email;

  /// when it was asked
  final DateTime at;

  String encode() => jsonEncode({'id': id, 'token': secret, 'email': email, 'at': at.millisecondsSinceEpoch});

  static PendingReset? decode(String? raw) {
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, Object?>;
      return PendingReset(id: j['id'] as String, secret: j['token'] as String, email: j['email'] as String, at: DateTime.fromMillisecondsSinceEpoch(j['at'] as int));
    } catch (_) {
      return null;   // an unreadable copy is the same as none
    }
  }
}
