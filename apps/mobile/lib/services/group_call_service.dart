import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../app/app.locator.dart';
import '../app/app.router.dart';
import '../models/oc_error.dart';
import '../utils/patient.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'call_audio.dart';
import 'call_engine.dart';
import 'call_service.dart';
import 'call_tones.dart';
import 'chat_service.dart';
import 'config_service.dart';
import 'data_service.dart';
import 'group_call_engine.dart';
import 'live_service.dart';
import 'e2ee_service.dart';
import 'logger_service.dart';
import 'oc_ring.dart';
import 'page_note_service.dart';

/// Where I am in a group call.
enum OcGroupPhase {
  /// it rings here
  ringing,

  /// going in
  joining,

  /// in it
  active,

  /// over for me (the screen says so, then closes)
  ended,
}

/// My link to one person in the call.
class OcGroupLink {
  OcGroupLink(this.sid, {required this.out});

  /// their visit this link belongs to
  final String sid;

  /// I make the offers of this link (I came in after them)
  bool out;
  bool connected = false;

  /// they are talking now
  bool talking = false;

  /// the link is weak
  bool poor = false;

  /// my offer is out, no answer yet
  bool offered = false;
  Timer? again;
}

/// The group call on this phone.
class OcGroupCall with OcCallSound {
  OcGroupCall(this.info, {required this.phase});

  /// the call as the server last told it
  ApiGroupCall info;
  OcGroupPhase phase;

  /// my visit (set once I'm in)
  String sid = '';
  bool muted = false, cam = false;

  /// it rang on the phone's own call screen (from a push)
  bool system = false;

  /// the one-to-one call it was before, when the phone's own call screen still counts that one
  String? ringId;

  /// someone else has been in it with me
  bool met = false;

  /// no connection: trying to get back in
  bool lost = false;

  /// out without having hung up (no connection, alone too long): the call goes on for the others, even if I started it
  bool dropped = false;
  final links = <String, OcGroupLink>{};

  /// the text of the last moment (why it ended)
  String? end;

  bool get video => info.kind == ApiMessageCallKind.video;
  @override
  bool get pictures => cam || info.people.any((p) => p.cam);
}

/// How long things take in a group call (tests make them short).
class OcGroupTimes {
  /// a ring gives up
  Duration ringFor = const Duration(seconds: 45);

  /// telling the server I'm still here (it takes a silent phone out after a minute)
  Duration beatEvery = const Duration(seconds: 20);

  /// my offer had no answer: another one
  Duration answerWithin = const Duration(seconds: 10);

  /// a dropped link may come back by itself for this long
  Duration dropAfter = const Duration(seconds: 4);

  /// they should have offered: I do it
  Duration takeOver = const Duration(seconds: 25);

  /// alone in the call: out
  Duration aloneFor = const Duration(minutes: 3);

  /// no connection: out
  Duration lostFor = const Duration(seconds: 90);

  /// a one-to-one call that became this one: its link sounds at most this long while the new one is made
  Duration keepOld = const Duration(seconds: 20);
}

/// Voice and video calls of several people: which are on ([on]), ringing, going in and out, and one direct link to each
/// person in the call ([OcGroupEngine]). The server keeps who is in it (src/chat/group-calls.ts).
///
/// In a group, or without one: a one-to-one call somebody was added to ([takeOver]). Then `info.invited` says who was
/// asked into it, `info.ringing` whose phone rings, and it is named by its people ([titleOf]).
///
/// Who offers: the one who comes in offers to everybody already there. A link that fails is made again from nothing by
/// the same side (never repaired), so an offer always means "a new link".
class GroupCallService with ListenableServiceMixin, OcCallAudio {
  GroupCallService({OcGroupEngine Function()? engine}) : _makeEngine = engine ?? WebrtcGroupEngine.new {
    listenToReactiveValues([_version]);
  }

  final OcGroupEngine Function() _makeEngine;
  OcGroupEngine? engine;

  /// the call here, or null
  OcGroupCall? current;

  /// the calls that are on in my groups, by room (`g:<id>`)
  final on = <String, ApiGroupCall>{};

  /// how many people fit in, and how many cameras (as the server says it: src/chat/group-calls.ts)
  static const maxPeople = 8, maxCameras = 4;

  /// phones ring in groups of up to this many people
  static const ringsUpTo = 32;

  final times = OcGroupTimes();

  final _version = ReactiveValue<int>(0);
  final _log = locator<LoggerService>();
  CallService get _calls => locator<CallService>();
  ChatService get _chat => locator<ChatService>();
  OcApi get _api => locator<ApiService>().api;
  NavigationService get _nav => locator<NavigationService>();
  String _t(String k) => locator<ConfigService>().t(k);
  /// [over]: the call is over for me, so its screen closes in a moment: the page behind it says it
  void _note(String text, {bool over = false}) {
    final notes = locator<PageNoteService>();
    notes.say(text, leaving: over && notes.at(CallService.page));
  }


  bool get busy => current != null && current!.phase != OcGroupPhase.ended;
  bool has(String id) => current != null && (current!.info.id == id || current!.ringId == id);

  @override
  OcCallSound? get soundCall => current;
  @override
  OcSoundEngine? get soundEngine => engine;
  @override
  void soundChanged() => _changed();
  @override
  LoggerService get soundLog => _log;

  /// Draw again; the ringtone and the phone's screen follow the call (shared with one-to-one calls, which are never on
  /// at the same time).
  void _changed() {
    _version.value++;
    if (_calls.current != null) return;
    final c = current, live = c != null && c.phase != OcGroupPhase.ended && c.phase != OcGroupPhase.ringing;
    unawaited(_calls.tones.play(c?.phase == OcGroupPhase.ringing && !c!.system ? OcTone.ringtone : OcTone.none));
    unawaited(_calls.screen.apply(near: live && !c.pictures && c.audio == OcAudioKind.earpiece, awake: live && c.pictures));
    final talking = live && c.phase == OcGroupPhase.active;
    _calls.away(!live
        ? null
        : (
            name: titleOf(c.info),
            text: _t(talking ? 'gcall.on' : 'calls.connecting'),
            channel: _t('gcall.on'),
            since: talking ? c.info.since ?? 0 : 0,
          ));
  }

  StreamSubscription<ApiStreamEvent>? _sub;
  StreamSubscription<void>? _netSub;
  Timer? _ring, _beat, _alone, _quality;
  DateTime? _lostSince;

  void attach() {
    if (_sub != null) return;
    _sub = locator<LiveService>().events.listen(_onEvent);
    _netSub = locator<DataService>().networkChanged.listen((_) => _networkChanged());
  }

  void reset() {
    unawaited(_sub?.cancel());
    unawaited(_netSub?.cancel());
    _sub = null;
    _netSub = null;
    _stop();
    current = null;
    on.clear();
    _changed();
  }

  void _onEvent(ApiStreamEvent e) {
    switch (e) {
      case ApiHelloEvent(:final gcalls):
        on
          ..clear()
          ..addAll({for (final c in gcalls ?? const <ApiGroupCall>[]) c.room: c});
        final c = current;
        if (c != null && c.phase == OcGroupPhase.active) unawaited(_sendBeat());   // (what I missed meanwhile)
        if (c != null && c.phase == OcGroupPhase.ringing && (on[c.info.room]?.id != c.info.id || !_ringsMe(on[c.info.room]!))) _finish();
        _changed();
      case ApiGroupCallEvent(:final call, :final ring, :final profiles):
        _chat.profiles.addAll(profiles);
        _heard(call);
        if (ring == true) _rings(call);
      case ApiCallTakenEvent(:final id):
        if (has(id) && current?.phase == OcGroupPhase.ringing) _finish();   // (I went in on another device)
      case ApiGroupCallSignalEvent():
        unawaited(_signal(e));
      default:
    }
  }

  /// The server told who is in a call now.
  void _heard(ApiGroupCall call) {
    if (call.status == ApiGroupCallStatus.live) {
      on[call.room] = call;
    } else if (on[call.room]?.id == call.id) {
      on.remove(call.room);
    }
    final c = current;
    if (c != null && c.info.id == call.id && c.phase != OcGroupPhase.ended) {
      final before = c.info;
      c.info = call;
      if (call.status == ApiGroupCallStatus.live && c.phase == OcGroupPhase.active) _whoDidNotCome(before, call);
      if (call.status == ApiGroupCallStatus.ended || c.phase == OcGroupPhase.ringing && !_ringsMe(call)) {
        _finish();
        unawaited(_calls.refresh());
      } else {
        _sync();
      }
    }
    _changed();
  }

  // ---- without a group ----
  /// my phone is to ring for it (a call in a group rings until I decline)
  bool _ringsMe(ApiGroupCall call) => call.invited == null || (call.ringing ?? const []).any((r) => r.uid == _chat.uid);

  /// the others: who is in it, then whose phone rings
  List<String> _peopleOf(ApiGroupCall call) => {
        for (final p in call.people) p.uid,
        for (final r in call.ringing ?? const <ApiGroupCallRing>[]) r.uid,
      }.where((u) => u != _chat.uid).toList();

  /// [uids] as a name: one in full, more by their first names
  String namesOf(List<String> uids) => uids.length == 1 ? _chat.nameOf(uids.single) : uids.map((u) => _chat.nameOf(u).split(' ').first).join(', ');

  /// What the call is called: its group, or without one the others in it.
  String titleOf(ApiGroupCall call) {
    if (call.invited == null) return _chat.rooms.where((r) => r.id == call.room).firstOrNull?.title ?? _t('gcall.short');
    final who = _peopleOf(call);
    return who.isEmpty ? _t('gcall.short') : namesOf(who);
  }

  /// who asked me in, while it rings here
  String? askedBy(ApiGroupCall call) => (call.ringing ?? const <ApiGroupCallRing>[]).where((r) => r.uid == _chat.uid).firstOrNull?.by;

  /// the calls without a group I was asked into and am not in: I can still go in (the Calls tab)
  List<ApiGroupCall> get open => [for (final c in on.values) if (c.invited != null && !has(c.id) && c.people.isNotEmpty) c];

  /// whose phones stopped ringing without them coming in: said to who asked them
  void _whoDidNotCome(ApiGroupCall before, ApiGroupCall now) {
    final here = _peopleOf(now);
    final gone = [for (final r in before.ringing ?? const <ApiGroupCallRing>[]) if (r.by == _chat.uid && !here.contains(r.uid)) r.uid];
    if (gone.isNotEmpty) _note(locator<ConfigService>().t('gcall.notIn', {'name': namesOf(gone)}));
  }

  Set<String> get inCall => current == null ? const {} : _peopleOf(current!.info).toSet();
  bool get canAdd => current?.phase == OcGroupPhase.active && current!.info.invited != null;

  /// Rings my contacts [uids] into the call without a group I'm in.
  Future<void> add(List<String> uids) async {
    final c = current;
    if (c == null || !canAdd) return;
    try {
      final r = await _api.gcallAdd(ApiGcallAddInput(id: c.info.id, sid: c.sid, uids: uids));
      if (current != c) return;
      _heard(r.call);
      if (r.busy.isNotEmpty) _note(locator<ConfigService>().t('gcall.err.busy', {'name': r.busy.map(_chat.nameOf).join(', ')}));
    } on OcError catch (err) {
      if (current == c) _note(err.message ?? _t('calls.failed'));
    } catch (err, s) {
      _log.error('group calls: nobody could be added', err, s);
    }
  }

  /// I don't come: who asked me sees it at once (a call in a group: the server changes nothing).
  void _tellNo(String id) => unawaited(ocPatient(() => _api.gcallDecline(ApiGcallDeclineInput(id: id)), whileTrue: () => true).then((_) {}, onError: (Object err) {
        _log.warn('group calls: declining was not told ($err)');   // (it stops ringing by itself)
      }));

  /// the link of the one-to-one call this one was: heard until the new link to that person stands
  ({String uid, OcCallEngine engine})? _old;
  Timer? _oldTimer;

  /// [uid] is still heard through the one-to-one call's link
  bool stillOn(String uid) => _old?.uid == uid;

  /// and seen
  Widget? oldView(String uid) => stillOn(uid) && _old!.engine.remoteHasVideo ? _old!.engine.remoteView() : null;

  void _dropOld() {
    _oldTimer?.cancel();
    final was = _old;
    _old = null;
    if (was != null) unawaited(was.engine.close().catchError((_) {}));
  }

  /// while the microphone and camera are handed over: what arrives waits for it
  Future<void>? _opening;

  /// The one-to-one call [from] goes on as [call], without a break: its microphone and camera move here, and its link
  /// ([old]) is heard until the new one stands. Who was added to it offers the links, like everybody who comes in later.
  Future<void> takeOver(OcCall from, OcCallEngine? old, {required ApiGroupCall call, required String sid, required List<ApiIceServer> ice, required Map<String, ApiProfile> profiles, required List<OcAudioOut> sound}) async {
    _chat.profiles.addAll(profiles);
    _stop();
    final c = current = OcGroupCall(call, phase: OcGroupPhase.active)
      ..sid = sid
      ..muted = from.muted
      ..audio = from.audio
      ..audioName = from.audioName
      ..met = true
      ..ringId = from.system ? from.id : null;
    c.cam = _me(c)?.cam ?? false;
    on[call.room] = call;
    outputs = sound;
    if (old != null) {
      _old = (uid: from.peer, engine: old);
      _oldTimer = Timer(times.keepOld, () {
        _dropOld();
        _changed();
      });
    }
    final e = _listenTo(_makeEngine()), opened = Completer<void>();
    _opening = opened.future;
    try {
      final mine = old?.handOver();
      if (mine != null) e.take(mine);
      await e.open(ice: ice, video: c.cam);
      if (current != c || c.phase == OcGroupPhase.ended) return await e.close();
      e.setMuted(c.muted);
      final to = outputs.where((o) => o.kind == c.audio && (o.name == null || o.name == c.audioName)).firstOrNull;
      unawaited(to == null ? e.setSpeaker(c.speaker) : e.route(to));
      _stay();
      // (who added the others waits for the offer; the one who comes along makes it, as anybody who comes in)
      if (call.invited?.firstOrNull != _chat.uid) _offerAll(c);
      if (c.muted) unawaited(_say(c, mic: false));
      _sync();
      _changed();
    } catch (err, s) {
      _log.error('group calls: a call could not go on with more people', err, s);
      if (current == c) await leave(say: _t('calls.failed'));
    } finally {
      _opening = null;
      opened.complete();
    }
  }

  /// I had hung up before the call of several people was there: out of that one too.
  void hungUpMeanwhile(String id, String sid) => _tellLeft(id, sid, stay: false);

  // ---- ringing ----
  /// A call started in one of my groups, or somebody adds me to theirs: ring here, unless I'm in a call (it still shows in
  /// the chat or on the Calls tab).
  void _rings(ApiGroupCall call) {
    if (_calls.busy && call.invited != null && !has(call.id)) return _tellNo(call.id);
    if (_calls.busy || call.status != ApiGroupCallStatus.live || locator<E2eeService>().unapproved) return;
    _startRinging(call);
    unawaited(_nav.navigateToGroupCallView());
  }

  void _startRinging(ApiGroupCall call, {bool system = false}) {
    current = OcGroupCall(call, phase: OcGroupPhase.ringing)..system = system;
    _ring?.cancel();
    _ring = Timer(times.ringFor, () {
      if (current?.phase == OcGroupPhase.ringing) _finish();
    });
    _changed();
  }

  /// The phone's own call screen rings for it (a push). False: it is over, I'm in another call, or the server can't be
  /// reached. [answered]: Accept was pressed, so the server is asked until the phone has its network.
  Future<bool> rungFromPush(String id, {bool answered = false}) async {
    if (has(id)) {
      if (current!.phase != OcGroupPhase.ringing) return false;
      current!.system = true;
      _changed();
      return true;
    }
    if (!_calls.busy) {
      try {
        Future<ApiGcallGetResult> ask() => _api.gcallGet(ApiGcallGetInput(id: id));
        final got = answered ? await ocPatient(ask, whileTrue: () => !_calls.busy || has(id)) : await ask();
        _chat.profiles.addAll(got.profiles);
        if (has(id)) return current!.phase == OcGroupPhase.ringing;   // (the stream said it meanwhile)
        // (Accept pressed as the ring ended: the call is on, so in)
        if (got.call.status == ApiGroupCallStatus.live && !_calls.busy && (answered || _ringsMe(got.call))) {
          on[got.call.room] = got.call;
          _startRinging(got.call, system: true);
          return true;
        }
      } catch (err, s) {
        _log.error('group calls: the rung call could not be read', err, s);
        if (!answered && err is OcError && err.offline) return false;   // (no network yet: it goes on ringing)
      }
    } else {
      _tellNo(id);
    }
    unawaited(OcRing.end(id));
    return false;
  }

  /// The app came to the front while the phone's own screen rang: ring on the app's screen.
  void ringHere() {
    final c = current;
    if (c == null || !c.system || c.phase != OcGroupPhase.ringing) return;
    c.system = false;
    _changed();
    showScreen();
  }

  bool ringsHere(String id) => has(id) && current!.phase == OcGroupPhase.ringing;

  Future<void> acceptRung(String id) async {
    if (!await rungFromPush(id, answered: true)) return;
    showScreen();
    await accept();
  }

  void declineRung(String id) => has(id) ? decline() : _tellNo(id);

  Future<void> endedOnPhone(String id) async {
    if (!has(id)) return;
    if (current!.phase == OcGroupPhase.ringing) return decline();
    await leave();
  }

  void showScreen() {
    if (_nav.currentRoute != Routes.groupCallView) unawaited(_nav.navigateToGroupCallView());
  }

  /// Go into the call ringing here.
  Future<void> accept() async {
    final c = current;
    if (c == null || c.phase != OcGroupPhase.ringing) return;
    final cam = c.video;
    if (!await _calls.allowed(cam)) return decline();
    if (current != c || c.phase != OcGroupPhase.ringing) return;
    if (!c.system) unawaited(OcRing.end(c.info.id));
    await _enter(c, cam: cam, ask: () => ocPatient(() => _join(c.info.id, cam), whileTrue: () => current == c && c.phase == OcGroupPhase.joining));
  }

  /// Not now: this phone stops ringing, the call goes on. Without a group my other phones stop too, and the others see it.
  void decline() {
    final c = current;
    _finish();
    if (c != null && c.info.invited != null) _tellNo(c.info.id);
  }

  // ---- going in ----
  /// Start a call in the group [room], or go into the one that is on.
  Future<void> start(String room, {required bool video}) async {
    if (_calls.busy) return _note(_t('calls.err.inCall'));
    if (!await _calls.allowed(video) || _calls.busy) return;
    final kind = video ? ApiMessageCallKind.video : ApiMessageCallKind.voice;
    final c = current = OcGroupCall(
      on[room] ?? ApiGroupCall(id: '', room: room, kind: kind, by: _chat.uid, at: DateTime.now().millisecondsSinceEpoch, status: ApiGroupCallStatus.live, people: const []),
      phase: OcGroupPhase.joining,
    );
    unawaited(_nav.navigateToGroupCallView());
    await _enter(c, cam: video, ask: () async {
      final r = await _api.gcallStart(ApiGcallStartInput(room: room, kind: kind));
      return (call: r.call, sid: r.sid, ice: r.iceServers, profiles: r.profiles);
    });
  }

  /// Go into the call that is on in [room]; with my camera in a video call.
  Future<void> join(String room) async {
    final call = on[room];
    if (call == null) return;
    final video = call.kind == ApiMessageCallKind.video;
    if (call.invited == null) return start(room, video: video);
    if (_calls.busy) return _note(_t('calls.err.inCall'));
    if (!await _calls.allowed(video) || _calls.busy) return;
    final c = current = OcGroupCall(call, phase: OcGroupPhase.joining);
    unawaited(_nav.navigateToGroupCallView());
    await _enter(c, cam: video, ask: () => _join(call.id, video));
  }

  Future<({ApiGroupCall call, String sid, List<ApiIceServer> ice, Map<String, ApiProfile> profiles})> _join(String id, bool video) async {
    final r = await _api.gcallJoin(ApiGcallJoinInput(id: id, video: video));
    return (call: r.call, sid: r.sid, ice: r.iceServers, profiles: r.profiles);
  }

  Future<void> _enter(OcGroupCall c, {required bool cam, required Future<({ApiGroupCall call, String sid, List<ApiIceServer> ice, Map<String, ApiProfile> profiles})> Function() ask}) async {
    _ring?.cancel();
    c
      ..phase = OcGroupPhase.joining
      ..cam = cam
      ..speaker = cam;
    _changed();
    try {
      final r = await ask();
      _chat.profiles.addAll(r.profiles);
      if (current != c || c.phase == OcGroupPhase.ended) {
        // (left while going in: the server is told, or I would stay in it)
        return _tellLeft(r.call.id, r.sid, stay: c.dropped);
      }
      c
        ..info = r.call
        ..sid = r.sid;
      on[r.call.room] = r.call;
      final e = _listenTo(_makeEngine());
      // (no room for one more camera: in with the sound only)
      c.cam = _me(c)?.cam ?? false;
      await e.open(ice: r.ice, video: c.cam);
      if (current != c || c.phase == OcGroupPhase.ended) return e.close();
      e.setMuted(c.muted);
      c.phase = OcGroupPhase.active;
      if (c.system) unawaited(OcRing.connected(c.info.id));
      _stay();
      _offerAll(c);
      _sync();
      _changed();
    } on OcError catch (err) {
      if (current == c) {
        _finish();
        _note(err.message ?? _t('calls.failed'), over: true);
      }
    } catch (err, s) {
      _log.error('group calls: could not go in', err, s);
      if (current == c) {
        if (c.sid.isNotEmpty) _tellLeft(c.info.id, c.sid, stay: true);
        _finish(_t('calls.failed'));
      }
    }
  }

  /// I'm in: what runs as long as I am
  void _stay() {
    unawaited(readOutputs());
    _beat?.cancel();
    _beat = Timer.periodic(times.beatEvery, (_) => unawaited(_sendBeat()));
    _watch();
  }

  ApiGroupCallPerson? _me(OcGroupCall c) {
    for (final p in c.info.people) {
      if (p.uid == _chat.uid && (c.sid.isEmpty || p.sid == c.sid)) return p;
    }
    return null;
  }

  /// everybody in the call but me, first come first
  List<ApiGroupCallPerson> others(OcGroupCall c) => [for (final p in c.info.people) if (p.uid != _chat.uid) p];

  /// I just came in: a link to everybody who is there.
  void _offerAll(OcGroupCall c) {
    for (final p in others(c)) {
      c.links[p.uid]?.again?.cancel();
      c.links[p.uid] = OcGroupLink(p.sid, out: true);
      unawaited(_offer(c, p.uid));
    }
  }

  // ---- the links ----
  OcGroupEngine _listenTo(OcGroupEngine e) {
    engine = e;
    e
      ..onOutputs = (() => unawaited(readOutputs()))
      ..onPictures = _changed
      ..onCandidate = ((uid, cand) {
        (_outgoing[uid] ??= []).add(cand);
        _sendTimer ??= Timer(const Duration(milliseconds: 120), _sendCandidates);
      })
      ..onLink = _onLink;
    return e;
  }

  final _outgoing = <String, List<ApiIceCandidate>>{};
  Timer? _sendTimer;
  void _sendCandidates() {
    _sendTimer = null;
    final c = current;
    if (c == null) return _outgoing.clear();
    for (final e in _outgoing.entries) {
      final link = c.links[e.key];
      if (link == null) continue;
      for (var i = 0; i < e.value.length; i += 20) {
        unawaited(_send(c, e.key, link, candidates: e.value.skip(i).take(20).toList()));
      }
    }
    _outgoing.clear();
  }

  Future<void> _send(OcGroupCall c, String uid, OcGroupLink link, {String? sdp, ApiCallSdpEventSdpType? type, List<ApiIceCandidate>? candidates}) async {
    try {
      await _api.gcallSignal(ApiGcallSignalInput(id: c.info.id, sid: c.sid, to: uid, toSid: link.sid, sdp: sdp, sdpType: type, candidates: candidates));
    } catch (err) {
      _log.warn('group calls: a signal was not sent ($err)');   // (a link that doesn't come up is made again)
    }
  }

  bool _holds(OcGroupCall c, String uid, OcGroupLink link) => current == c && c.phase == OcGroupPhase.active && c.links[uid] == link;

  /// A new link to [uid]: my offer, again every [times.answerWithin] until it stands or they are gone.
  Future<void> _offer(OcGroupCall c, String uid) async {
    final link = c.links[uid], e = engine;
    if (link == null || e == null || !_holds(c, uid, link)) return;
    link
      ..connected = false
      ..out = true
      ..offered = true;
    link.again?.cancel();
    link.again = Timer(times.answerWithin, () => unawaited(_offer(c, uid)));
    try {
      _outgoing.remove(uid);
      final sdp = await e.offer(uid);
      if (_holds(c, uid, link)) await _send(c, uid, link, sdp: sdp, type: ApiCallSdpEventSdpType.offer);
    } catch (err, s) {
      if (_holds(c, uid, link)) _log.error('group calls: no link could be made', err, s);
    }
  }

  Future<void> _signal(ApiGroupCallSignalEvent s) async {
    if (_opening case final wait?) await wait;
    final c = current, e = engine;
    if (c == null || e == null || c.info.id != s.id || s.toSid != c.sid || c.phase != OcGroupPhase.active) return;
    var link = c.links[s.from];
    try {
      if (s.sdp != null && s.sdpType == ApiCallSdpEventSdpType.offer) {
        // both offered at once: the one whose id comes first keeps its offer
        if (link != null && link.sid == s.sid && link.offered && (_chat.uid ?? '').compareTo(s.from) < 0) return;
        link?.again?.cancel();
        link = c.links[s.from] = OcGroupLink(s.sid, out: false);
        _waitFor(c, s.from, link);
        _changed();
        _outgoing.remove(s.from);
        final answer = await e.answer(s.from, s.sdp!);
        if (_holds(c, s.from, link)) await _send(c, s.from, link, sdp: answer, type: ApiCallSdpEventSdpType.answer);
      } else if (link != null && link.sid == s.sid) {
        if (s.sdp != null && link.offered) {
          link.offered = false;
          await e.accept(s.from, s.sdp!);
        }
      }
      if (s.candidates != null && c.links[s.from]?.sid == s.sid) await e.addCandidates(s.from, s.candidates!);
    } catch (err, st) {
      _log.error('group calls: a signal could not be used', err, st);
    }
  }

  /// Their side makes the offers: wait for one, and make it myself if none comes for long.
  void _waitFor(OcGroupCall c, String uid, OcGroupLink link) {
    link.again?.cancel();
    link.again = Timer(times.takeOver, () {
      if (_holds(c, uid, link) && !link.connected) unawaited(_offer(c, uid));
    });
  }

  void _onLink(String uid, OcCallLink state) {
    final c = current, link = c?.links[uid];
    if (c == null || link == null) return;
    switch (state) {
      case OcCallLink.connected:
        link
          ..connected = true
          ..offered = false;
        link.again?.cancel();
        c.met = true;
        if (stillOn(uid)) _dropOld();
      case OcCallLink.lost || OcCallLink.failed:
        link
          ..connected = false
          ..talking = false;
        link.again?.cancel();
        // (a short drop often comes back by itself)
        if (link.out) {
          link.again = Timer(state == OcCallLink.failed ? Duration.zero : times.dropAfter, () {
            if (_holds(c, uid, link) && !link.connected) unawaited(_offer(c, uid));
          });
        } else {
          _waitFor(c, uid, link);
        }
      case OcCallLink.connecting:
    }
    _changed();
  }

  /// This phone moved to another network: every link is made again from here.
  void _networkChanged() {
    final c = current;
    if (c == null || c.phase != OcGroupPhase.active) return;
    for (final uid in [...c.links.keys]) {
      final link = c.links[uid]!;
      link.again?.cancel();
      link.connected = false;
      link.again = Timer(const Duration(milliseconds: 600), () => unawaited(_offer(c, uid)));
    }
    _changed();
  }

  /// Follow who is in the call: links to people who left (or came back) go; a newcomer offers to me.
  void _sync() {
    final c = current;
    if (c == null || c.phase != OcGroupPhase.active) return;
    final there = {for (final p in others(c)) p.uid: p.sid};
    if (_old != null && !there.containsKey(_old!.uid)) _dropOld();
    if (there.isNotEmpty) c.met = true;
    for (final uid in [...c.links.keys]) {
      final link = c.links[uid]!;
      if (there[uid] == link.sid) continue;
      link.again?.cancel();
      c.links.remove(uid);
      _outgoing.remove(uid);
      unawaited(engine?.drop(uid));
    }
    for (final e in there.entries) {
      if (c.links.containsKey(e.key)) continue;
      _waitFor(c, e.key, c.links[e.key] = OcGroupLink(e.value, out: false));
    }
    // nobody else: don't keep a microphone open for long
    if (there.isEmpty) {
      _alone ??= Timer(times.aloneFor, () => unawaited(leave(say: _t('gcall.closedAlone'))));
    } else {
      _alone?.cancel();
      _alone = null;
    }
  }

  // ---- staying in ----
  bool _beating = false;
  Future<void> _sendBeat() async {
    final c = current;
    if (c == null || c.phase != OcGroupPhase.active || _beating) return;
    _beating = true;
    try {
      final r = await _api.gcallBeat(ApiGcallBeatInput(id: c.info.id, sid: c.sid));
      if (current != c || c.phase != OcGroupPhase.active) return;
      if (r.gone) {
        await _comeBack(c);
      } else if (r.call != null) {
        _heard(r.call!);
      }
      _lostSince = null;
      if (c.lost) {
        c.lost = false;
        _changed();
      }
    } on OcError catch (err) {
      if (current != c) return;
      if (err.offline) {
        _lostSince ??= DateTime.now();
        c.lost = true;
        _changed();
        if (DateTime.now().difference(_lostSince!) >= times.lostFor) await leave(say: _t('gcall.lost'));
      } else {
        await leave(say: err.message ?? _t('calls.ended'));   // (over, or I'm no longer in the group)
      }
    } catch (err, s) {
      _log.error('group calls: checking in failed', err, s);
    } finally {
      _beating = false;
    }
  }

  /// The server took me out (no connection for a minute): in again, with new links.
  Future<void> _comeBack(OcGroupCall c) async {
    final r = await _join(c.info.id, c.cam);
    if (current != c || c.phase != OcGroupPhase.active) return _tellLeft(r.call.id, r.sid, stay: c.dropped);
    c
      ..sid = r.sid
      ..info = r.call;
    final cam = _me(c)?.cam ?? false;
    if (cam != c.cam) {
      c.cam = cam;
      await engine?.setCamera(cam);
    }
    if (c.muted) unawaited(_say(c, mic: false));
    _offerAll(c);
    _sync();
    _changed();
  }

  /// Every second: who talks, and which links are weak.
  void _watch() {
    _quality?.cancel();
    var looking = false;
    _quality = Timer.periodic(const Duration(seconds: 1), (_) async {
      final c = current, e = engine;
      if (c == null || e == null || c.phase != OcGroupPhase.active || looking) return;
      looking = true;
      try {
        final all = await e.quality();
        var moved = false;
        for (final q in all.entries) {
          final link = c.links[q.key];
          if (link == null) continue;
          final talking = link.connected && (q.value.level ?? 0) > .02, poor = link.connected && ((q.value.rtt ?? 0) > .45 || (q.value.loss ?? 0) > .08);
          if (talking != link.talking || poor != link.poor) moved = true;
          link
            ..talking = talking
            ..poor = poor;
        }
        if (moved) _changed();
      } catch (_) {
      } finally {
        looking = false;
      }
    });
  }

  // ---- in the call ----
  void toggleMute() {
    final c = current;
    if (c == null) return;
    c.muted = !c.muted;
    engine?.setMuted(c.muted);
    _changed();
    if (c.phase == OcGroupPhase.active) unawaited(_say(c, mic: !c.muted));
  }

  Future<void> _say(OcGroupCall c, {bool? mic, bool? cam}) async {
    try {
      final r = await _api.gcallSet(ApiGcallSetInput(id: c.info.id, sid: c.sid, mic: mic, cam: cam));
      if (current == c) _heard(r.call);
    } catch (err) {
      _log.warn('group calls: my microphone or camera was not told ($err)');
    }
  }

  bool _switching = false;

  /// My camera on or off. On: only when the server has room for one more picture.
  Future<void> toggleCamera() async {
    final c = current;
    if (c == null || c.phase != OcGroupPhase.active || _switching) return;
    _switching = true;
    try {
      if (c.cam) {
        c.cam = false;
        _changed();
        await engine?.setCamera(false);
        await _say(c, cam: false);
      } else {
        if (!await _calls.allowed(true) || current != c) return;
        final r = await _api.gcallSet(ApiGcallSetInput(id: c.info.id, sid: c.sid, cam: true));
        if (current != c) return;
        try {
          await engine?.setCamera(true);
        } catch (err, s) {
          _log.error('group calls: the camera did not start', err, s);
          _note(_t('calls.needCamera'));
          return _say(c, cam: false);
        }
        c.cam = true;
        _heard(r.call);
        await soundForPictures();
      }
    } on OcError catch (err) {
      _note(err.message ?? _t('calls.failed'));
    } catch (err, s) {
      _log.error('group calls: the camera could not be switched', err, s);
    } finally {
      _switching = false;
      _changed();
    }
  }

  Future<void> flip() async => engine?.flip();

  /// I started the call here: when I hang up it is over for everybody
  bool get endsForAll => current != null && current!.info.by != null && current!.info.by == _chat.uid;

  /// Hang up. Who started the call ends it for everybody; anyone else only leaves it. [say]: nobody hung up, this is why
  /// I'm out; the others go on.
  Future<void> leave({String? say}) async {
    final c = current;
    if (c == null || c.phase == OcGroupPhase.ended) return;
    c.dropped = say != null;
    if (c.sid.isNotEmpty) _tellLeft(c.info.id, c.sid, stay: c.dropped);
    _finish();
    if (say != null) _note(say, over: true);
  }

  void _tellLeft(String id, String sid, {required bool stay}) {
    final told = _api.gcallLeave;
    // (hung up just as the network went: said again for a while, or the others would stay in a call that is over)
    unawaited(ocPatient(() => told(ApiGcallLeaveInput(id: id, sid: sid, stay: stay ? true : null)), whileTrue: () => !stay).then((_) => _calls.refresh(), onError: (Object err) {
      _log.warn('group calls: leaving was not told ($err)');   // (the server takes a silent phone out)
    }));
  }

  void _stop() {
    for (final t in [_ring, _beat, _alone, _quality, _sendTimer]) {
      t?.cancel();
    }
    _ring = _beat = _alone = _quality = _sendTimer = null;
    _lostSince = null;
    _dropOld();
    _outgoing.clear();
    outputs = const [];
    for (final l in current?.links.values ?? const <OcGroupLink>[]) {
      l.again?.cancel();
    }
    final e = engine;
    engine = null;
    unawaited(e?.close());
  }

  /// Over for me: stop the media, say so a moment, then the screen closes.
  void _finish([String? why]) {
    final c = current;
    if (c == null || c.phase == OcGroupPhase.ended) return;
    final rang = c.phase == OcGroupPhase.ringing;
    _stop();
    c
      ..phase = OcGroupPhase.ended
      ..end = why;
    for (final id in {c.info.id, ?c.ringId}) {
      if (id.isNotEmpty) unawaited(OcRing.end(id));
    }
    _changed();
    void gone() {
      if (current != c) return;
      current = null;
      _changed();
    }

    // (a ring that stops leaves at once: there was no call to say goodbye to)
    rang ? gone() : Timer(const Duration(milliseconds: 1000), gone);
  }
}
