import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// A page of our website, opened over the app (Custom Tab, Safari view): closing it comes back to the same screen.
abstract final class OcWeb {
  /// stands in for the phone's browser
  @visibleForTesting
  static Future<bool> Function(Uri u)? fake;

  /// false: the phone couldn't open it
  static Future<bool> open(Uri u) async {
    try {
      return await (fake?.call(u) ?? launchUrl(u, mode: LaunchMode.inAppBrowserView));
    } catch (_) {
      return false;
    }
  }
}
