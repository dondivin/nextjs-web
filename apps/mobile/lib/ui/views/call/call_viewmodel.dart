import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/chat_room.dart';
import '../../../services/call_service.dart';
import '../../../services/chat_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';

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

  /// the other phone's video fills the screen once it comes
  bool get remoteVideo => video && call?.phase == OcCallPhase.active && (calls.engine?.remoteHasVideo ?? false);
  Widget? remoteView() => calls.engine?.remoteView();
  Widget? localView() => video && (call?.cameraOn ?? false) && calls.engine != null ? calls.engine!.localView() : null;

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
