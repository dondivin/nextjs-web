/// Any failed call. [message] is already translated by the server (show it as is, in the page or under the field); it is null when
/// the server could not be reached ([offline]) or answered something unexpected.
class OcError implements Exception {
  const OcError({required this.status, this.message, this.path});

  /// the HTTP status; 0 = no answer (offline, timeout)
  final int status;
  final String? message;
  final String? path;

  bool get offline => status == 0;

  /// sign in first, or the sign-in ended (wrong / expired token)
  bool get signIn => status == 401;
  bool get notAllowed => status == 403;
  bool get gone => status == 404;

  /// slow mode, too many tries
  bool get tooFast => status == 429;

  @override
  String toString() => 'OcError($status${path == null ? '' : ' $path'}${message == null ? '' : ': $message'})';
}
