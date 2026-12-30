import 'dart:io' show Platform;

/// Build settings. Pass them with --dart-define, e.g.
///   flutter run --dart-define=OC_API_BASE=https://api.example.com
abstract final class OcEnv {
  static const _apiBase = String.fromEnvironment('OC_API_BASE');

  /// The production API (the back office is at /admin, the API docs at /docs).
  static const productionApi = 'https://api.avitburundi.com';

  /// The public website, when the server doesn't name it (`config.siteUrl`).
  static const productionSite = 'https://avitburundi.com';

  /// The API server (docs/CHAT-MOBILE-API.md §3): the production API unless OC_API_BASE says otherwise.
  /// OC_API_BASE=local means the API running on this computer (the Android emulator reaches it at 10.0.2.2,
  /// the iOS simulator at localhost); the end-to-end tests pass http://localhost:3001.
  static String get apiBase {
    if (_apiBase == 'local') return Platform.isAndroid ? 'http://10.0.2.2:3001' : 'http://localhost:3001';
    return (_apiBase.isNotEmpty ? _apiBase : productionApi).replaceAll(RegExp(r'/+$'), '');
  }

  /// Development tools (the Foundations gallery) are shown in debug builds and when OC_DEV=true.
  static const devTools = bool.fromEnvironment('OC_DEV') || !bool.fromEnvironment('dart.vm.product');

  /// How long the app waits for one call before giving up.
  static const callTimeout = Duration(seconds: 20);
}
