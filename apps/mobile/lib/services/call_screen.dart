import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What Android's notice says while I'm in a call: who with, how it is going, the name of this kind of notice in the
/// phone's settings, and since when we talk (its timer; 0: not yet).
typedef OcCallNotice = ({String name, String text, String channel, int since});

/// The phone's screen during a call (native code: `MainActivity.kt`, `AppDelegate.swift`, channel `talkbie/call_screen`).
/// - [near]: the ear sensor is on: the screen goes dark when the phone is at the ear (no cheek taps), and lights up
///   again when it moves away or the sensor is turned off (the call ends, the speaker or the camera goes on).
/// - [awake]: the screen never dims by itself (a video call).
/// - [notice]: I'm in a call: on Android it goes on when I leave the app (`CallService.kt`; iPhones do it by themselves).
/// Also: Android's notice while the screen is shared (`shareNotice`), iPhone's "sharing stopped" (`shareStopped`), and
/// the small window over other apps during a video call (`pip`; Android says `small` when it is in it).
class OcCallScreen {
  static const _channel = MethodChannel('talkbie/call_screen');

  bool _near = false, _awake = false;

  /// the call is in the small window over other apps (Android picture in picture): only the picture is shown
  bool small = false;

  /// Hears the phone: [shareStopped] when it stopped my shared screen by itself (iPhone: the red bar / Control
  /// Centre's Stop); [changed] when the call went into or out of the small window.
  /// [hangUp]: Hang up was tapped on the call's notice.
  void listen({required VoidCallback shareStopped, required VoidCallback changed, required VoidCallback hangUp}) {
    try {
      _channel.setMethodCallHandler((call) async {
        switch (call.method) {
          case 'shareStopped':
            shareStopped();
          case 'hangUp':
            hangUp();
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

  OcCallNotice? _notice;

  /// the notice now (for tests)
  @visibleForTesting
  OcCallNotice? get noticeNow => _notice;

  /// I'm in a call ([n]: what its notice says), or not any more (null). Android keeps the microphone for an app that
  /// isn't on screen only while such a notice runs.
  Future<void> notice(OcCallNotice? n) async {
    if (n == _notice) return;
    _notice = n;
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('callNotice', n == null ? {'on': false} : {'on': true, 'name': n.name, 'text': n.text, 'channel': n.channel, 'since': n.since});
    } on MissingPluginException {
      // (tests)
    } on PlatformException {
      // (the call goes on in the app)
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
