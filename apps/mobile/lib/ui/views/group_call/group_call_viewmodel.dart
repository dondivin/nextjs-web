import 'dart:async';

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/call_audio.dart';
import '../../../services/chat_service.dart';
import '../../../services/group_call_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';
import '../../common/oc_sound_button.dart';

/// One person on the call screen.
class OcCallTile {
  const OcCallTile({required this.uid, required this.who, required this.me, required this.muted, required this.talking, required this.note, required this.picture, this.rings = false});

  final String uid;
  final OcRoomPicture who;
  final bool me, muted, talking;

  /// what to say under the name ("Connecting…", "Poor connection"), or null
  final String? note;

  /// their camera, while it is on and here
  final Widget? picture;

  /// not in it yet: their phone rings
  final bool rings;
}

/// The group call screen: it rings here (Decline / Join), or I'm in it (everybody as a tile, and the buttons). It
/// closes by itself when the call is over for me.
class GroupCallViewModel extends ReactiveViewModel with OcTexts, OcSoundButton {
  final calls = locator<GroupCallService>();
  final _chat = locator<ChatService>();
  final _nav = locator<NavigationService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [calls, _chat];

  Timer? _tick;
  bool _left = false;

  @override
  OcCallAudio get sound => calls;

  OcGroupCall? get call => calls.current;

  // (kept, so the last moment still has a name when the call is gone)
  late String _room = call?.info.room ?? '';
  OcRoomPicture? _asker;

  /// the group; without one: who adds me, while it rings
  OcRoomPicture get group {
    final c = call;
    if (c != null && c.info.invited != null) {
      final by = calls.askedBy(c.info) ?? c.info.by;
      return _asker = by == null ? (_asker ?? (name: '', gradient: null, photo: null, online: false)) : _chat.personPicture(by);
    }
    if (c == null && _asker != null) return _asker!;
    _room = c?.info.room ?? _room;
    final r = _chat.rooms.where((r) => r.id == _room).firstOrNull;
    return r == null ? (name: '', gradient: null, photo: null, online: false) : _chat.roomPicture(r);
  }

  /// the group's name; without a group its people
  String get title {
    final c = call;
    if (c == null) return _title;
    final live = c.phase != OcGroupPhase.ended || c.info.people.isNotEmpty;
    return _title = c.info.invited == null ? group.name : (live || _title.isEmpty ? calls.titleOf(c.info) : _title);
  }

  String _title = '';

  /// a call without a group: more people can be added to it (null: not this kind of call)
  VoidCallback? get addPeople => calls.canAdd ? () => unawaited(_nav.navigateToCallAddView()) : null;
  bool get mayGrow => call?.info.invited != null;

  bool get ringing => call?.phase == OcGroupPhase.ringing;
  bool get active => call?.phase == OcGroupPhase.active;
  bool get over => call == null || call!.phase == OcGroupPhase.ended;
  bool get video => call?.video ?? false;
  bool get muted => call?.muted ?? false;
  bool get cam => call?.cam ?? false;

  /// who started it, while it rings: "Ana is calling the group"
  String get ringLine {
    final c = call?.info;
    return c?.invited == null ? t('gcall.rings', {'name': _chat.nameOf(c?.by)}) : t('gcall.invites', {'name': group.name});
  }

  String get kindLine => t(video ? 'gcall.video' : 'gcall.voice');

  String get status {
    final c = call;
    if (c == null || c.phase == OcGroupPhase.ended) return c?.end ?? t('calls.ended');
    if (c.phase == OcGroupPhase.joining) return t('calls.connecting');
    if (c.lost) return t('calls.reconnecting');
    if (calls.others(c).isEmpty) return t(c.met && (c.info.ringing ?? const []).isEmpty ? 'gcall.alone.left' : 'gcall.alone');
    final since = c.info.since;
    return since == null ? t('calls.connecting') : OcFormat.duration(((DateTime.now().millisecondsSinceEpoch - since) ~/ 1000).clamp(0, 86400 * 7));
  }

  /// everybody in the call, me last
  List<OcCallTile> get tiles {
    final c = call;
    if (c == null) return const [];
    return [
      for (final p in calls.others(c))
        () {
          // (a one-to-one call that became this one: still heard and seen on its own link until the new one stands)
          final link = c.links[p.uid], old = calls.stillOn(p.uid), here = old || (link?.connected ?? false);
          return OcCallTile(
            uid: p.uid,
            who: _chat.personPicture(p.uid),
            me: false,
            muted: !p.mic,
            talking: here && p.mic && (link?.talking ?? false),
            note: !active || here ? (link?.poor ?? false ? t('calls.poor') : null) : t('calls.connecting'),
            picture: old ? calls.oldView(p.uid) : (p.cam && here ? calls.engine?.view(p.uid) : null),
          );
        }(),
      for (final r in c.info.ringing ?? const <ApiGroupCallRing>[])
        if (r.uid != _chat.uid && !c.info.people.any((p) => p.uid == r.uid))
          OcCallTile(uid: r.uid, who: _chat.personPicture(r.uid), me: false, muted: false, talking: false, note: t('gcall.calling'), picture: null, rings: true),
      OcCallTile(
        uid: _chat.uid ?? '',
        who: _chat.personPicture(_chat.uid ?? ''),
        me: true,
        muted: c.muted,
        talking: false,
        note: null,
        picture: c.cam ? calls.engine?.localView() : null,
      ),
    ];
  }

  String avatarName(String uid) => _chat.avatarName(uid);

  String tileLabel(OcCallTile x) => [
        x.me ? t('gcall.you') : x.who.name,
        if (x.muted) t('gcall.muted'),
        if (x.note != null) x.note!,
      ].join(', ');

  void start() => _tick = Timer.periodic(const Duration(seconds: 1), (_) => rebuildUi());

  Future<void> accept() => calls.accept();
  void decline() => calls.decline();
  Future<void> leave() => calls.leave();

  /// what the red button does: who started the call ends it for everybody
  String get leaveLabel => t(_endsForAll ? 'gcall.endAll' : 'gcall.leave');
  late bool _endsForAll = calls.endsForAll;
  void mute() => calls.toggleMute();
  Future<void> camera() => calls.toggleCamera();
  Future<void> flip() => calls.flip();

  @override
  void notifyListeners() {
    if (call != null) _endsForAll = calls.endsForAll;   // (the last moment keeps its button)
    if (call == null && !_left) {
      _left = true;
      scheduleMicrotask(_nav.back);
    }
    super.notifyListeners();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}
