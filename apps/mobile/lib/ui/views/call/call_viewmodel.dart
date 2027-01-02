import 'dart:async';

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../services/call_audio.dart';
import '../../../services/call_service.dart';
import '../../../services/chat_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';
import '../../common/oc_sound_button.dart';

/// The call screen: who, where the call stands (or how long it has run), and the buttons. It closes by itself when
/// the call is over.
class CallViewModel extends ReactiveViewModel with OcTexts, OcSoundButton {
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

  @override
  OcCallAudio get sound => calls;

  void share() => calls.toggleShare();
  Future<void> turnOnVideo() => calls.turnOnVideo();
  void notNowVideo() => calls.notNowVideo();

  /// more people: the call becomes one of several people, whose page takes the place of this one
  bool get canAdd => calls.canAdd;
  void addPeople() => unawaited(_nav.navigateToCallAddView());
  OcCall? _last;

  void start() {
    _last = call;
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
          'taken' => t('calls.taken'),
          'missed' => t('calls.noAnswer'),
          'failed' => t('calls.failed'),
          _ => t('calls.ended'),
        },
    };
  }

  @override
  void notifyListeners() {
    // the call is over and its "ended" moment passed: leave (after this frame)
    _last = call ?? _last;
    if (call == null && !_left) {
      _left = true;
      if (!(_last?.moved ?? false)) scheduleMicrotask(_nav.back);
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
