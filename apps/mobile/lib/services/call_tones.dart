import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

/// The sounds of a call on the app's own call screen: the ringtone while a call rings here, the ringback tone while
/// the other phone rings for my call. (When the phone's own call screen rings, CallKit / Android plays its ringtone.)
enum OcTone { none, ringtone, ringback }

/// Plays one tone at a time, looping, until told otherwise. [CallService] says which one; tests give a fake.
abstract class OcCallTones {
  Future<void> play(OcTone tone);

  /// the phone's tones; silent in widget tests (no audio plugin there)
  static OcCallTones make() => Platform.environment.containsKey('FLUTTER_TEST') ? SilentCallTones() : AudioCallTones();
}

/// No sound (tests).
class SilentCallTones implements OcCallTones {
  OcTone now = OcTone.none;
  @override
  Future<void> play(OcTone tone) async => now = tone;
}

/// The real one: the app's sound files (assets/sounds, made for the app), looped; the ringtone also buzzes.
class AudioCallTones implements OcCallTones {
  AudioPlayer? _player;
  Timer? _buzz;
  OcTone _now = OcTone.none;

  @override
  Future<void> play(OcTone tone) async {
    if (tone == _now) return;
    _now = tone;
    _buzz?.cancel();
    _buzz = null;
    final old = _player;
    _player = null;
    unawaited(old?.dispose());
    if (tone == OcTone.none) return;
    // leave the phone's audio set-up alone: during a call WebRTC owns it (microphone on), and the ringtone then
    // follows the silent switch like other app sounds
    final p = _player = AudioPlayer(handleAudioSessionActivation: false);
    if (tone == OcTone.ringtone) {
      unawaited(HapticFeedback.vibrate());
      _buzz = Timer.periodic(const Duration(milliseconds: 1400), (_) => unawaited(HapticFeedback.vibrate()));
    }
    try {
      await p.setAsset(tone == OcTone.ringtone ? 'assets/sounds/ringtone.wav' : 'assets/sounds/ringback.wav');
      await p.setLoopMode(LoopMode.one);
      await p.setVolume(tone == OcTone.ringtone ? 1 : 0.7);
      if (_player == p) unawaited(p.play());
    } catch (_) {
      // no sound (a phone without audio output): the screen still says it
    }
  }
}
