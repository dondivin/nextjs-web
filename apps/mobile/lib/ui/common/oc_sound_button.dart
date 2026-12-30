import 'package:flutter/material.dart';

import '../../app/app.locator.dart';
import '../../services/call_audio.dart';
import '../../services/call_engine.dart';
import '../../services/menu_service.dart';
import '../widgets/common/oc_message_menu.dart';
import 'oc_form_model.dart';

/// The audio button of a call screen: the speaker switch, or a choice once a headset is there.
mixin OcSoundButton on OcTexts {
  /// the service that runs the call on screen
  OcCallAudio get sound;

  bool get audioChoice => sound.audioChoice;
  OcAudioKind get audioKind => sound.soundCall?.audio ?? OcAudioKind.earpiece;
  String get audioLabel => audioChoice ? t('calls.audio') : t('calls.speaker');
  IconData get audioShown => audioChoice ? audioIcon(audioKind) : (audioKind == OcAudioKind.speaker ? Icons.volume_up_rounded : Icons.volume_down_rounded);

  static String _id(OcAudioOut o) => '${o.kind.name}:${o.id}';

  String audioName(OcAudioOut o) => switch (o.kind) {
        OcAudioKind.earpiece => t('calls.audio.phone'),
        OcAudioKind.speaker => t('calls.speaker'),
        OcAudioKind.wired => t('calls.audio.headset'),
        OcAudioKind.bluetooth => (o.name ?? '').isEmpty ? t('calls.audio.bluetooth') : o.name!,
      };

  static IconData audioIcon(OcAudioKind k) => switch (k) {
        OcAudioKind.earpiece => Icons.phone_in_talk_rounded,
        OcAudioKind.speaker => Icons.volume_up_rounded,
        OcAudioKind.wired => Icons.headphones_rounded,
        OcAudioKind.bluetooth => Icons.bluetooth_audio_rounded,
      };

  Future<void> audio() async {
    if (!audioChoice) return sound.toggleSpeaker();
    final c = sound.soundCall;
    final outs = sound.outputs;
    final picked = await locator<MenuService>().show(
      title: t('calls.audio.title'),
      closeLabel: t('md.close'),
      actions: [
        for (final o in outs)
          OcMenuAction(
            id: _id(o),
            label: audioName(o),
            icon: audioIcon(o.kind),
            hint: c != null && o.kind == c.audio && (o.kind.index < 2 || o.name == c.audioName) ? t('calls.audio.inUse') : null,
          ),
      ],
    );
    for (final o in outs) {
      if (_id(o) == picked) return sound.chooseAudio(o);
    }
  }
}
