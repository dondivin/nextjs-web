import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The phone's screen during a call (native code: `MainActivity.kt`, `AppDelegate.swift`, channel `talkbie/call_screen`).
/// - [near]: the ear sensor is on: the screen goes dark when the phone is at the ear (no cheek taps), and lights up
///   again when it moves away or the sensor is turned off (the call ends, the speaker or the camera goes on).
/// - [awake]: the screen never dims by itself (a video call).
/// Also: Android's notice while the screen is shared (`shareNotice`), iPhone's "sharing stopped" (`shareStopped`), and
/// the small window over other apps during a video call (`pip`; Android says `small` when it is in it).
class OcCallScreen {
  static const _channel = MethodChannel('talkbie/call_screen');

  bool _near = false, _awake = false;

  /// the call is in the small window over other apps (Android picture in picture): only the picture is shown
  bool small = false;

  /// Hears the phone: [shareStopped] when it stopped my shared screen by itself (iPhone: the red bar / Control
  /// Centre's Stop); [changed] when the call went into or out of the small window.
  void listen({required VoidCallback shareStopped, required VoidCallback changed}) {
    try {
      _channel.setMethodCallHandler((call) async {
        switch (call.method) {
          case 'shareStopped':
            shareStopped();
          case 'small':
            small = call.arguments == true;
            changed();
        }
      });
    } catch (_) {
      // (no binding yet: tests)
    }
  }

  bool _pip = false;
  String? _pipTrack;

  /// the small window is allowed now (for tests)
  @visibleForTesting
  bool get pipOn => _pip;

  /// A video call is under way: leaving the app keeps it in a small window over other apps (picture in picture).
  /// [track]: the other phone's picture (iPhone draws it itself in that window).
  Future<void> pip({required bool on, String? track}) async {
    if (on == _pip && track == _pipTrack) return;
    _pip = on;
    _pipTrack = track;
    try {
      await _channel.invokeMethod<void>('pip', {'on': on, 'track': track});
    } on MissingPluginException {
      // (tests)
    } on PlatformException {
      // (a phone without it)
    }
  }

  /// what was last asked of the phone (for tests)
  @visibleForTesting
  ({bool near, bool awake}) get state => (near: _near, awake: _awake);

  /// Asks the phone for [near] and [awake]; only what changed is sent.
  Future<void> apply({required bool near, required bool awake}) async {
    if (near == _near && awake == _awake) return;
    _near = near;
    _awake = awake;
    try {
      await _channel.invokeMethod<void>('set', {'near': near, 'awake': awake});
    } on MissingPluginException {
      // (tests, or a platform without it: the call goes on as before)
    } on PlatformException {
      // (a phone with no ear sensor)
    }
  }
}
