import 'call_engine.dart';
import 'logger_service.dart';

/// Where the sound of a call goes, as the call remembers it (one-to-one and group calls).
mixin OcCallSound {
  /// where the sound goes, and the headset's own name ("AirPods Pro")
  OcAudioKind audio = OcAudioKind.earpiece;
  String? audioName;
  bool get speaker => audio == OcAudioKind.speaker;
  set speaker(bool on) => audio = on ? OcAudioKind.speaker : OcAudioKind.earpiece;

  /// a call with pictures: without a headset the sound belongs on the speaker
  bool get pictures;
}

/// Moving the sound of the call on this phone: the earpiece, the speaker, a headset. Used by the services that run a
/// call; they say which call and which engine.
mixin OcCallAudio {
  OcCallSound? get soundCall;
  OcSoundEngine? get soundEngine;

  /// the sound moved: draw again
  void soundChanged();
  LoggerService get soundLog;

  /// the places the sound can go in this call (read again when a headset comes or goes)
  List<OcAudioOut> outputs = const [];

  /// a headset is there: the audio button offers a choice instead of switching the speaker
  bool get audioChoice => outputs.any(_headset);

  static bool _headset(OcAudioOut o) => o.kind == OcAudioKind.wired || o.kind == OcAudioKind.bluetooth;

  Future<void> toggleSpeaker() async {
    final c = soundCall;
    if (c == null) return;
    c.speaker = !c.speaker;
    c.audioName = null;
    soundChanged();
    await soundEngine?.setSpeaker(c.speaker);
  }

  /// Reads where the sound can go. A headset that comes takes the sound (as phones do); the one in use that goes
  /// gives it back to the earpiece (the speaker in a video call).
  Future<void> readOutputs() async {
    final c = soundCall, e = soundEngine;
    if (c == null || e == null) return;
    List<OcAudioOut> now;
    try {
      now = await e.outputs();
    } catch (_) {
      return;
    }
    if (soundCall != c) return;
    final before = outputs;
    outputs = now;
    final came = now.where((o) => _headset(o) && !before.contains(o)).toList();
    final inUse = now.any((o) => o.kind == c.audio && (!_headset(o) || o.name == c.audioName));
    if (came.isNotEmpty) {
      // (a Bluetooth one before a wired one, like the phone itself)
      came.sort((a, b) => b.kind.index - a.kind.index);
      return chooseAudio(came.first);
    }
    if (!inUse && _headset(OcAudioOut(c.audio, id: ''))) {
      final back = now.where((o) => o.kind == (c.pictures ? OcAudioKind.speaker : OcAudioKind.earpiece));
      if (back.isNotEmpty) return chooseAudio(back.first);
      c.speaker = c.pictures;
      c.audioName = null;
    }
    soundChanged();
  }

  /// Sends the sound to [out] (from the audio menu, or a headset that came).
  Future<void> chooseAudio(OcAudioOut out) async {
    final c = soundCall;
    if (c == null) return;
    c.audio = out.kind;
    c.audioName = out.name;
    soundChanged();
    try {
      await soundEngine?.route(out);
    } catch (err, s) {
      soundLog.error('calls: the sound could not be moved', err, s);
    }
  }

  /// A camera went on: the sound moves from the ear to the speaker (a headset keeps it).
  Future<void> soundForPictures() async {
    final c = soundCall;
    if (c == null || c.audio != OcAudioKind.earpiece) return;
    final sp = outputs.where((o) => o.kind == OcAudioKind.speaker);
    if (sp.isNotEmpty) return chooseAudio(sp.first);
    c.speaker = true;
    soundChanged();
    await soundEngine?.setSpeaker(true);
  }
}
