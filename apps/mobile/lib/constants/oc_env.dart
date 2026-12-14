import 'dart:io' show Platform;

/// Build settings. Pass them with --dart-define, e.g.
///   flutter run --dart-define=OC_API_BASE=https://api.example.com
abstract final class OcEnv {
  static const _apiBase = String.fromEnvironment('OC_API_BASE');

  /// The API server (docs/CHAT-MOBILE-API.md §3). Without OC_API_BASE: the API running on this computer
  /// (the Android emulator reaches the computer at 10.0.2.2, the iOS simulator at localhost).
  static String get apiBase => _apiBase.isNotEmpty ? _apiBase.replaceAll(RegExp(r'/+$'), '') : (Platform.isAndroid ? 'http://10.0.2.2:3001' : 'http://localhost:3001');

  /// Development tools (the Foundations gallery) are shown in debug builds and when OC_DEV=true.
  static const devTools = bool.fromEnvironment('OC_DEV') || !bool.fromEnvironment('dart.vm.product');

  /// How long the app waits for one call before giving up.
  static const callTimeout = Duration(seconds: 20);
}
