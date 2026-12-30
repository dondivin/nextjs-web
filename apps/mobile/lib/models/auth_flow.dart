/// A code sign-in in progress (docs/CHAT-MOBILE-API.md §8.11), kept in memory only: [token] is its secret, sent with
/// every next step (a code alone is useless without it).
class OcAuthFlow {
  const OcAuthFlow({required this.id, required this.token, required this.email, required this.byEmail, this.device, required this.resendAt, required this.expiresAt, this.hint, this.resetAt, this.main, this.bothOk = false, this.max = 0});

  final String id, token;

  /// the address as the server shows it (partly hidden)
  final String email;

  /// the code went by email; else it is shown on the device signed in now ([device])
  final bool byEmail;
  final String? device;

  /// a new code can be asked from then
  final DateTime resendAt;
  final DateTime expiresAt;

  /// two-step password asked: its hint; and when a forgotten one will be removed
  final String? hint;
  final DateTime? resetAt;

  /// the code came from my main phone ([main]: its name): keep both, or only this device? [bothOk] false: there are [max]
  /// linked devices already
  final String? main;
  final bool bothOk;
  final int max;

  OcAuthFlow copyWith({String? email, bool? byEmail, DateTime? resendAt, DateTime? expiresAt, String? hint, DateTime? resetAt, String? main, bool? bothOk, int? max}) => OcAuthFlow(
        id: id,
        token: token,
        email: email ?? this.email,
        byEmail: byEmail ?? this.byEmail,
        device: device,
        resendAt: resendAt ?? this.resendAt,
        expiresAt: expiresAt ?? this.expiresAt,
        hint: hint ?? this.hint,
        resetAt: resetAt ?? this.resetAt,
        main: main ?? this.main,
        bothOk: bothOk ?? this.bothOk,
        max: max ?? this.max,
      );
}
