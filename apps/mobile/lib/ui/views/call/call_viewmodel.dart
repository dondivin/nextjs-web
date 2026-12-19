import 'dart:async';

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/chat_room.dart';
import '../../../services/call_engine.dart';
import '../../../services/call_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/menu_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_message_menu.dart';

/// The call screen: who, where the call stands (or how long it has run), and the buttons. It closes by itself when
/// the call is over.
class CallViewModel extends ReactiveViewModel with OcTexts {
  final calls = locator<CallService>();
  final _chat = locator<ChatService>();
  final _nav = locator<NavigationService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [calls, _chat];

  Timer? _tick;
  bool _left = false;

  OcCall? get call => calls.current;
  OcRoomPicture get who => _chat.personPicture(call?.peer ?? '');
  bool get incoming => call?.phase == OcCallPhase.incoming;
  bool get video => call?.video ?? false;

  /// "Poor connection" over the call (not while reconnecting: that says it already)
  bool get poor => (call?.poor ?? false) && !(call?.reconnecting ?? false) && call?.phase == OcCallPhase.active;

  /// the other phone's picture fills the screen once it comes: their camera (while it is on) or their screen
  bool get remoteVideo {
    final c = call;
    if (c == null || c.phase != OcCallPhase.active || !(calls.engine?.remoteHasVideo ?? false)) return false;
    return c.theirShare || (c.theirCamera ?? c.video);
  }

  /// their shared screen is shown whole (not cropped)
  Widget? remoteView() => calls.engine?.remoteView(whole: call?.theirShare ?? false);
  Widget? localView() => video && (call?.cameraOn ?? false) && !(call?.sharing ?? false) && calls.engine != null ? calls.engine!.localView() : null;

  /// the call is in the small window over other apps (Android): only the picture
  bool get small => calls.screen.small;

  /// the call is under way (sharing and turning video on only then)
  bool get active => call?.phase == OcCallPhase.active;
  bool get sharing => call?.sharing ?? false;
  bool get theyShare => call?.theirShare ?? false;
  bool get videoAsked => call?.videoAsked ?? false;

  /// in a video call their camera is off: their picture instead, and "Camera off"
  bool get theirCameraOff => video && active && call?.theirCamera == false && !theyShare;

  // ---- the audio button: the speaker switch, or a choice once a headset is there ----
  bool get audioChoice => calls.audioChoice;
  OcAudioKind get audioKind => call?.audio ?? OcAudioKind.earpiece;
  String get audioLabel => audioChoice ? t('calls.audio') : t('calls.speaker');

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
    if (!audioChoice) return calls.toggleSpeaker();
    final c = call;
    final outs = calls.outputs;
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
      if (_id(o) == picked) return calls.chooseAudio(o);
    }
  }

  void share() => calls.toggleShare();
  Future<void> turnOnVideo() => calls.turnOnVideo();
  void notNowVideo() => calls.notNowVideo();

  void start() {
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => rebuildUi());
  }

  /// "Calling…", "Ringing…", "Connecting…", "1:05", "Call ended", "Busy"…
  String get status {
    final c = call;
    if (c == null) return t('calls.ended');
    return switch (c.phase) {
      OcCallPhase.calling => t('calls.calling'),
      OcCallPhase.ringing => t('calls.ringing'),
      OcCallPhase.incoming => c.video ? t('calls.push.video') : t('calls.push.voice'),
      OcCallPhase.connecting => t('calls.connecting'),
      OcCallPhase.active when c.reconnecting => t('calls.reconnecting'),
      OcCallPhase.active => OcFormat.duration(DateTime.now().difference(c.startedAt ?? DateTime.now()).inSeconds),
      OcCallPhase.ended => switch (c.end) {
          'busy' => t('calls.busy'),
          'declined' when c.out => t('calls.declined'),
          'missed' => t('calls.noAnswer'),
          'failed' => t('calls.failed'),
          _ => t('calls.ended'),
        },
    };
  }

  @override
  void notifyListeners() {
    // the call is over and its "ended" moment passed: leave (after this frame)
    if (call == null && !_left) {
      _left = true;
      scheduleMicrotask(_nav.back);
    }
    super.notifyListeners();
  }

  Future<void> accept() => calls.accept();
  Future<void> decline() => calls.decline();
  Future<void> hangUp() => calls.hangUp();
  void mute() => calls.toggleMute();
  void camera() => calls.toggleCamera();
  Future<void> flip() => calls.flip();
  Future<void> speaker() => calls.toggleSpeaker();

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}
