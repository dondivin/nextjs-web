/// Numbers the app needs that the server does not send (docs/CHAT-MOBILE-API.md §7, §11). The server's chat settings
/// (slow mode, message length, voice length) come from GET /chat-api/config instead: ConfigService.
abstract final class OcLimits {
  /// the stream: retry after it closed
  static const reconnect = Duration(seconds: 4);

  /// the stream: no `hello` after this → "chat unavailable" (and keep retrying)
  static const helloTimeout = Duration(seconds: 12);

  /// someone whose last connection went is still shown online this long: a phone that changes network, or an app put away
  /// for a moment, is back in a second or two, and a name that goes and comes again is only unrest
  static const onlineStays = Duration(seconds: 5);

  /// the stream: send `presence` at least this often in the foreground (the server drops a silent one after 150 s)
  static const presenceEvery = Duration(seconds: 60);

  /// renew the sign-in token when it has less than this left (it lasts 3 days; the phone renews it by itself with its key)
  static const refreshBefore = Duration(days: 1);

  static const historyPage = 40;
  static const forwardMax = 5;
}
