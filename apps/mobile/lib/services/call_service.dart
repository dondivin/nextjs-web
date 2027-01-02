import 'dart:async';
import 'dart:convert';

import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../app/app.locator.dart';
import '../app/app.router.dart';
import '../models/chat_room.dart';
import '../models/oc_error.dart';
import '../ui/common/oc_transitions.dart';
import '../utils/patient.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'call_audio.dart';
import 'call_engine.dart';
import 'call_screen.dart';
import 'call_tones.dart';
import 'chat_service.dart';
import 'config_service.dart';
import 'data_service.dart';
import 'db/oc_repositories.dart';
import 'group_call_service.dart';
import 'live_service.dart';
import 'e2ee_service.dart';
import 'logger_service.dart';
import 'oc_ring.dart';
import 'permission_service.dart';
import 'page_note_service.dart';

/// Where a call stands, as the call screen says it.
enum OcCallPhase {
  /// mine, before the other phone rings ("Calling…")
  calling,

  /// mine, the other phone rings ("Ringing…")
  ringing,

  /// theirs, waiting for me to answer
  incoming,

  /// answered, the two phones finding each other ("Connecting…")
  connecting,

  /// talking (the timer runs)
  active,

  /// over (the screen says why, then closes)
  ended,
}

/// The call on this phone (one at a time).
class OcCall with OcCallSound {
  OcCall({required this.peer, required this.video, required this.out, required this.phase, this.id});

  /// the server's id (mine: known once the server has it)
  String? id;
  final String peer;
  final bool out;

  /// a video call (a voice call becomes one when either of us turns a camera on)
  bool video;
  OcCallPhase phase;

  /// when the two phones connected (the timer)
  DateTime? startedAt;
  bool muted = false, cameraOn = true;

  @override
  bool get pictures => video;

  /// my screen goes out instead of my camera
  bool sharing = false;

  /// the other phone: its screen is shared; its camera on (null: not said, as the call began)
  bool theirShare = false;
  bool? theirCamera;

  /// they turned their camera on in our voice call: "Turn on yours too?" (until I answer)
  bool videoAsked = false;

  /// the link dropped (a network change, a tunnel): looking for a new path, the call goes on ("Reconnecting…")
  bool reconnecting = false;

  /// it rang on the phone's own call screen (CallKit / Android's call notification), from a push: that screen is
  /// told when the call connects and ends
  bool system = false;

  /// the link is weak ("Poor connection" on the screen)
  bool poor = false;

  /// why it ended: hangup, decline, busy, missed, failed (the text under the name)
  String? end;

  /// the other phone's offer (theirs, until I answer)
  String? offer;

  /// I'm adding people: the server is asked
  bool adding = false;

  /// the call of several people it goes on in, once the other one added somebody
  String? movedTo;

  /// it went on with more people ([GroupCallService.takeOver]): this one is gone without having ended
  bool moved = false;
}

/// Calls (1-to-1 voice and video): placing, ringing, answering and ending through the server, the media through
/// [OcCallEngine]; and the history (the Calls tab), kept on the phone so the tab opens at once, refreshed when the
/// stream (re)connects and when a call ends.
class CallService with ListenableServiceMixin, OcCallAudio {
  CallService({OcCallEngine Function()? engine, OcCallTones? tones})
      : _makeEngine = engine ?? WebrtcCallEngine.new,
        tones = tones ?? OcCallTones.make() {
    listenToReactiveValues([_version]);
  }

  /// the ringtone / ringback tone (follows the call: [_changed])
  final OcCallTones tones;

  final OcCallEngine Function() _makeEngine;
  OcCallEngine? engine;

  /// the call now, or null
  OcCall? current;

  ConfigService get _config => locator<ConfigService>();
  String _t(String k) => _config.t(k);

  final _version = ReactiveValue<int>(0);
  int get version => _version.value;
  void _changed() {
    _version.value++;
    if (current == null && _group.busy) return;   // (the group call has the ringtone and the screen now)
    unawaited(tones.play(_tone()));
    unawaited(screen.apply(near: _near(), awake: _awake()));
    unawaited(screen.pip(on: _pipOn(), track: _pipOn() ? engine?.remoteVideoTrack : null));
    away(_notice());
  }

  /// The call goes on when I leave the app: the phone keeps the microphone on ([OcCallScreen.notice]) and the stream stays
  /// open. [n]: what its notice says; null: no call. (Group calls use it too.)
  void away(OcCallNotice? n) {
    unawaited(screen.notice(n));
    locator<LiveService>().hold(n != null);
  }

  /// From the moment the microphone is mine to use (I call, or I answered) until it is over.
  OcCallNotice? _notice() {
    final c = current;
    if (c == null || c.phase == OcCallPhase.incoming || c.phase == OcCallPhase.ended) return null;
    final text = switch (c.phase) {
      OcCallPhase.calling => _t('calls.calling'),
      OcCallPhase.ringing => _t('calls.ringing'),
      OcCallPhase.active => _t('gcall.on'),
      _ => _t('calls.connecting'),
    };
    return (name: _chat.nameOf(c.peer), text: text, channel: _t('gcall.on'), since: c.startedAt?.millisecondsSinceEpoch ?? 0);
  }

  /// Hang up on the call's notice.
  Future<void> _hangUpAway() => _group.busy ? _group.leave() : hangUp();

  /// The small window over other apps: while a call with a picture (either way) is under way.
  bool _pipOn() {
    final c = current;
    return c != null && c.phase == OcCallPhase.active && (c.video || c.sharing || c.theirShare);
  }

  /// the phone's screen during the call: dark at the ear, awake in a video call
  final screen = OcCallScreen();

  /// The ear sensor is on while I may hold the phone to my ear: my call ringing or connecting, or talking, with the
  /// sound in the earpiece and no camera of mine. Not while a call rings for me (I need the screen to answer).
  bool _near() {
    final c = current;
    if (c == null || c.audio != OcAudioKind.earpiece || (c.video && c.cameraOn) || c.sharing) return false;
    return switch (c.phase) {
      OcCallPhase.calling || OcCallPhase.ringing || OcCallPhase.connecting || OcCallPhase.active => true,
      OcCallPhase.incoming || OcCallPhase.ended => false,
    };
  }

  /// A video call (or a shared screen) keeps the screen from dimming until it is over.
  bool _awake() {
    final c = current;
    return c != null && (c.video || c.sharing || c.theirShare) && c.phase != OcCallPhase.ended;
  }

  /// What the call should sound like now: the ringtone while it rings on the app's own screen, the ringback tone
  /// while the other phone rings for my call, else nothing.
  OcTone _tone() {
    final c = current;
    if (c == null) return OcTone.none;
    if (c.out && c.phase == OcCallPhase.ringing) return OcTone.ringback;
    if (!c.out && c.phase == OcCallPhase.incoming && !c.system) return OcTone.ringtone;
    return OcTone.none;
  }

  /// A call rung on the phone's own screen rings on the app's screen instead (the app came to the front).
  void ringHere() {
    _group.ringHere();
    final c = current;
    if (c == null || !c.system) return;
    c.system = false;
    _changed();
    showScreen();
  }

  KeptAnswerRepository get _kept => KeptAnswerRepository();
  ChatService get _chat => locator<ChatService>();
  GroupCallService get _group => locator<GroupCallService>();
  OcApi get _api => locator<ApiService>().api;
  final _log = locator<LoggerService>();

  StreamSubscription<ApiStreamEvent>? _sub;
  bool _loaded = false;

  /// newest first
  List<ApiCallInfo> history = const [];

  /// the group calls I was in or that rang here, newest first
  List<ApiGroupCallInfo> groupHistory = const [];

  /// Start following the stream (once, after sign-in), with the history kept on the phone first.
  void attach() {
    if (_sub != null) return;
    _sub = locator<LiveService>().events.listen(_onEvent);
    screen.listen(shareStopped: () => unawaited(stopShare()), changed: () => _version.value++, hangUp: () => unawaited(_hangUpAway()));
    _group.attach();
    _netSub = locator<DataService>().networkChanged.listen((_) => _networkChanged());
    unawaited(_useKept().then((_) => refresh()));
  }

  void _onEvent(ApiStreamEvent e) {
    switch (e) {
      case ApiHelloEvent():
        unawaited(refresh());   // (re)connected: calls missed meanwhile
        unawaited(_movedMeanwhile());
      case ApiCallMovedEvent(:final id, :final to):
        if (current?.id == id) unawaited(_goTo(current!, to));
      case ApiCallEvent():
        unawaited(_incoming(e));
      case ApiCallStateEvent(:final id, :final state):
        if (state == ApiCallStateEventState.ringing) _ringsThere(id);
      case ApiCallAnswerEvent(:final id, :final sdp):
        if (current?.id == id) unawaited(_answered(sdp));
      case ApiCallIceEvent(:final id, :final candidates):
        if (current?.id == id) unawaited(engine?.addCandidates(candidates));
      case ApiCallSdpEvent(:final id, :final sdp, :final sdpType, :final kind):
        final c = current;
        if (c != null && c.id == id) {
          // they turned their camera on in our voice call: their picture comes, and I'm asked about mine
          if (kind == ApiMessageCallKind.video && !c.video) {
            c.videoAsked = true;
            c.theirCamera = true;
            _changed();
          }
          if (sdpType == ApiCallSdpEventSdpType.offer) unawaited(_renegotiate(sdp));
          // their answer to my new offer (a reconnect)
          if (sdpType == ApiCallSdpEventSdpType.answer) unawaited(engine?.accept(sdp));
        }
      case ApiCallTakenEvent(:final id):
        // answered on another device of mine (this one answered it: it's no longer ringing here)
        if (current?.id == id && current?.phase == OcCallPhase.incoming) unawaited(_finish('taken'));
      case ApiCallEndEvent(:final id, :final status):
        if (current?.id == id) unawaited(_finish(status));
        unawaited(refresh());
      default:
    }
  }

  /// Their phone says it rings (`call-ring`): only then does mine say "Ringing" and play the ringback tone. The server
  /// having taken the call says nothing about it: their phone may be off, without a network, or not take pushes.
  void _ringsThere(String id) {
    final c = current;
    if (c == null || !c.out || c.phase != OcCallPhase.calling) return;
    if (c.id == null) {
      _rang = id;   // (it rang before the server's answer to me was read)
      return;
    }
    if (c.id != id) return;
    c.phase = OcCallPhase.ringing;
    _changed();
  }

  String? _rang;

  // ---- a call ----
  /// a call on this phone, with one person or in a group
  bool get busy => oneToOne || _group.busy;
  bool get oneToOne => current != null && current!.phase != OcCallPhase.ended;

  /// Call [peer] (mine). Says why when it can't.
  Future<void> start(String peer, {bool video = false}) async {
    if (busy) return _say(_t('calls.err.inCall'));
    if (!await allowed(video)) return;
    final c = current = OcCall(peer: peer, video: video, out: true, phase: OcCallPhase.calling)..speaker = video;
    _rang = null;
    _changed();
    unawaited(_nav.navigateToCallView());
    try {
      final ice = (await _api.ice()).iceServers;
      final e = _engine();
      await e.open(ice: ice, video: video);
      unawaited(readOutputs());
      final sdp = await e.offer();
      if (current != c) return;   // hung up meanwhile
      final r = await _api.callStart(ApiCallStartInput(to: peer, kind: video ? ApiMessageCallKind.video : ApiMessageCallKind.voice, sdp: sdp, adds: true));
      c.id = r.id;
      if (r.status == ApiCallStartResultStatus.busy) return _finish('busy');
      if (_rang == r.id) _ringsThere(r.id);
      _changed();
      _sendCandidates();
    } on OcError catch (err) {
      await _finish('failed', say: err.message);
    } catch (err, s) {
      _log.error('calls: the call could not start', err, s);
      await _finish('failed');
    }
  }

  /// Someone calls me: ring here (busy when I'm already in a call).
  Future<void> _incoming(ApiCallEvent e) async {
    if (current?.id == e.id || locator<E2eeService>().unapproved) return;   // known already (the push rang it first)
    if (busy) {
      unawaited(_api.callEnd(ApiCallEndInput(id: e.id, reason: ApiCallEndInputReason.busy)).then((_) {}, onError: (_) {}));
      return;
    }
    current = OcCall(id: e.id, peer: e.from, video: e.kind == ApiMessageCallKind.video, out: false, phase: OcCallPhase.incoming)
      ..offer = e.sdp
      ..speaker = e.kind == ApiMessageCallKind.video;
    _changed();   // (rings: the ringtone and the buzz)
    unawaited(_api.callRing(ApiCallRingInput(id: e.id)).then((_) {}, onError: (_) {}));
    unawaited(_nav.navigateToCallView());
  }

  // ---- rung from a push (the app was closed or in the background) ----
  Timer? _ringCheck;

  /// The phone's own call screen rings for call [id] (a push): know it here, as if the stream had said it. Gets the
  /// call from the server; false when it's over already or I'm in another call.
  Future<bool> rungFromPush({required String id, required String from, required bool video}) async {
    if (locator<E2eeService>().unapproved) {   // (a new device my main phone hasn't approved)
      unawaited(OcRing.end(id));
      return false;
    }
    if (OcRoomIds.isGroup(from)) return _group.rungFromPush(id);
    final now = current;
    if (now != null && now.id == id) {
      now.system = true;
      return now.phase != OcCallPhase.ended;
    }
    if (busy) {
      unawaited(_api.callEnd(ApiCallEndInput(id: id, reason: ApiCallEndInputReason.busy)).then((_) {}, onError: (_) {}));
      unawaited(OcRing.end(id));
      return false;
    }
    try {
      final got = await _api.callGet(ApiCallGetInput(id: id));
      if (current?.id == id) return current!.phase != OcCallPhase.ended;   // the stream said it meanwhile, or it was answered
      if (got.call.status != ApiCallInfoStatus.ringing) {
        unawaited(OcRing.end(id));
        unawaited(refresh());
        return false;
      }
      current = OcCall(id: id, peer: from.isEmpty ? got.call.withValue : from, video: video, out: false, phase: OcCallPhase.incoming)
        ..offer = got.sdp
        ..speaker = video
        ..system = true;
      _changed();
      unawaited(_api.callRing(ApiCallRingInput(id: id)).then((_) {}, onError: (_) {}));
      _watchRing(current!);
      return true;
    } catch (err, s) {
      _log.error('calls: the rung call could not be read', err, s);
      return false;
    }
  }

  /// While the phone's own screen rings: every 4 s, is the call still ringing? (The caller may have hung up while this
  /// phone had no stream; then the ring stops.)
  void _watchRing(OcCall c) {
    _ringCheck?.cancel();
    _ringCheck = Timer.periodic(const Duration(seconds: 4), (_) async {
      if (current != c || c.phase != OcCallPhase.incoming || c.id == null) {
        _ringCheck?.cancel();
        _ringCheck = null;
        return;
      }
      try {
        final got = await _api.callGet(ApiCallGetInput(id: c.id!));
        if (got.call.status != ApiCallInfoStatus.ringing && current == c && c.phase == OcCallPhase.incoming) {
          await _finish('missed');
          unawaited(refresh());
        }
      } catch (_) {}
    });
  }

  /// Show the call screen (once: not again when it's already open).
  void showScreen() {
    if (_nav.currentRoute != Routes.callView) unawaited(_nav.navigateToCallView());
  }

  /// Call [id] still rings here, on the phone's own screen: nobody answered or declined it.
  bool ringsHere(String id) => _group.ringsHere(id) || current?.id == id && current!.phase == OcCallPhase.incoming;

  /// Answered on the phone's own call screen: answer here and show the call screen at once ("Connecting…"), before the
  /// server is asked: a phone that was asleep needs some seconds to find its network. [justNow] false: the app found it
  /// answered when it started; that may be an old call, so it only shows once the server says it still rings.
  Future<void> acceptRung({required String id, required String from, required bool video, bool justNow = true}) async {
    if (OcRoomIds.isGroup(from)) return _group.acceptRung(id);
    if (current?.id != id) {
      if (from.isEmpty || busy || locator<E2eeService>().unapproved) {
        if (!await rungFromPush(id: id, from: from, video: video)) return;
      } else {
        current = OcCall(id: id, peer: from, video: video, out: false, phase: OcCallPhase.incoming)
          ..speaker = video
          ..system = true;
      }
    }
    final c = current;
    if (c == null || c.id != id || c.phase == OcCallPhase.ended) return;
    if (justNow) showScreen();
    await accept(shown: justNow);
  }

  /// Declined on the phone's own call screen.
  Future<void> declineRung(String id, {String from = ''}) async {
    if (OcRoomIds.isGroup(from)) return _group.declineRung(id);
    if (current?.id == id) return decline();
    try {
      await _api.callEnd(ApiCallEndInput(id: id, reason: ApiCallEndInputReason.decline));
    } catch (_) {}
    unawaited(refresh());
  }

  /// Hung up on the phone's own call screen (or it timed out there).
  Future<void> endedOnPhone(String id) async {
    if (_group.has(id)) return _group.endedOnPhone(id);
    final c = current;
    if (c == null || c.id != id || c.phase == OcCallPhase.ended) return;
    if (c.phase == OcCallPhase.incoming) return decline();
    await hangUp();
  }

  /// Answer the call ringing here. [shown]: its screen is open (false: it opens once the server says the call still rings).
  Future<void> accept({bool shown = true}) async {
    final c = current;
    final id = c?.id;
    if (c == null || c.phase != OcCallPhase.incoming || id == null) return;
    bool on() => current == c && c.phase == OcCallPhase.connecting;
    c.phase = OcCallPhase.connecting;   // (first of all: a second Accept for it does nothing)
    _changed();
    if (!await allowed(c.video)) return on() ? decline() : null;
    if (!on()) return;
    if (!c.system) unawaited(OcRing.end(id));   // answered here: the phone's own ring (if any) stops
    try {
      final got = await ocPatient(() => _api.callGet(ApiCallGetInput(id: id)), whileTrue: on);
      if (!on()) return;
      if (got.call.status != ApiCallInfoStatus.ringing) {   // (they gave up, or it was answered elsewhere)
        unawaited(refresh());
        return shown ? _finish('missed') : _forget(c);
      }
      if (!shown) showScreen();
      final e = _engine();
      await e.open(ice: got.iceServers, video: c.video);
      if (!on()) return e.close();   // (hung up meanwhile)
      unawaited(readOutputs());
      final answer = await e.answer(got.sdp ?? c.offer!);
      await e.addCandidates(got.candidates ?? const []);
      await _sendAnswer(id, answer, on);
      if (on() || current == c && c.phase == OcCallPhase.active) _sendCandidates();
    } on OcError catch (err) {
      if (current != c) return;
      await (shown || !err.offline ? _finish('failed', say: err.message) : _forget(c));
    } catch (err, s) {
      _log.error('calls: the call could not be answered', err, s);
      if (current == c) await _finish('failed');
    }
  }

  /// My answer to the server, again when the network drops it. (It may have arrived and only the reply got lost: then the
  /// call is answered already.)
  Future<void> _sendAnswer(String id, String sdp, bool Function() on) async {
    var tried = false;
    await ocPatient(() async {
      if (tried && (await _api.callGet(ApiCallGetInput(id: id))).call.status == ApiCallInfoStatus.accepted) return;
      tried = true;
      await _api.callAnswer(ApiCallAnswerInput(id: id, sdp: sdp, adds: true));
    }, whileTrue: on);
  }

  /// An old call the phone still had: gone without a word.
  Future<void> _forget(OcCall c) async {
    unawaited(OcRing.end(c.id!));
    c.phase = OcCallPhase.ended;
    current = null;
    _changed();
  }

  /// Don't answer the call ringing here.
  Future<void> decline() => _hangUp(ApiCallEndInputReason.decline, 'declined');

  /// End the call (or stop calling).
  Future<void> hangUp() => _hangUp(ApiCallEndInputReason.hangup, 'ended');

  Future<void> _hangUp(ApiCallEndInputReason reason, String status) async {
    final c = current;
    if (c == null || c.phase == OcCallPhase.ended) return;
    final id = c.id;
    await _finish(status);
    if (id != null) {
      try {
        await _api.callEnd(ApiCallEndInput(id: id, reason: reason));
      } catch (_) {
        // (the server ends an unanswered call by itself; the other phone sees the link drop)
      }
    }
    unawaited(refresh());
  }

  Future<void> _answered(String sdp) async {
    final c = current;
    if (c == null) return;
    c.phase = OcCallPhase.connecting;
    _changed();
    try {
      await engine?.accept(sdp);
    } catch (err, s) {
      _log.error('calls: the answer could not be used', err, s);
      await hangUp();
    }
  }

  Future<void> _renegotiate(String offer) async {
    final c = current, e = engine;
    if (c?.id == null || e == null) return;
    try {
      final answer = await e.answer(offer);
      await _api.callUpdate(ApiCallUpdateInput(id: c!.id!, sdp: answer, sdpType: ApiCallSdpEventSdpType.answer));
    } catch (err, s) {
      _log.error('calls: a change of the call could not be answered', err, s);
    }
  }

  OcCallEngine _engine() {
    final e = engine = _makeEngine();
    e.onCandidate = (cand) {
      _outgoing.add(cand);
      _sendCandidates();
    };
    e.onLink = (link) {
      final c = current;
      if (c == null) return;
      switch (link) {
        case OcCallLink.connected:
          _giveUp?.cancel();
          _giveUp = null;
          if (c.phase != OcCallPhase.active || c.reconnecting) {
            if (c.system && c.startedAt == null && c.id != null) unawaited(OcRing.connected(c.id!));
            c.phase = OcCallPhase.active;
            c.startedAt ??= DateTime.now();
            c.reconnecting = false;
            _changed();
          }
          _watchQuality();
        case OcCallLink.lost:
          _lostLink(soon: true);
        case OcCallLink.failed:
          _lostLink(soon: false);
        case OcCallLink.connecting:
      }
    };
    e.onRemoteVideo = _changed;
    e.onOutputs = () => unawaited(readOutputs());
    e.onNote = (n) {
      final c = current;
      if (c == null) return;
      if (n['cam'] case final bool on) c.theirCamera = on;
      if (n['share'] case final bool on) c.theirShare = on;
      _changed();
    };
    e.onShareEnded = () => unawaited(stopShare());
    return e;
  }

  // ---- keeping the call up: reconnect on a new path, watch the link's health ----
  Timer? _restartTimer, _giveUp, _qualityTimer;
  StreamSubscription<void>? _netSub;
  int _bad = 0, _good = 0;

  /// how long a call may look for a new path before it ends
  static const reconnectLimit = Duration(seconds: 20);

  /// a short drop often comes back by itself: wait this long before looking for a new path
  static const restartAfter = Duration(seconds: 2);

  /// The link dropped: say "Reconnecting…", look for a new path (the caller makes the new offer, so the two phones
  /// never offer at once), and end the call if nothing comes back in time.
  void _lostLink({required bool soon}) {
    final c = current;
    if (c == null || c.phase == OcCallPhase.ended || c.phase != OcCallPhase.active && !c.reconnecting) {
      if (!soon && c != null && c.phase != OcCallPhase.ended) unawaited(_hangUpFailed());
      return;
    }
    if (!c.reconnecting) {
      c.reconnecting = true;
      _changed();
    }
    _restartTimer?.cancel();
    _restartTimer = Timer(soon ? restartAfter : Duration.zero, _restart);
    _giveUp ??= Timer(reconnectLimit, () {
      _giveUp = null;
      if (current == c && c.reconnecting) unawaited(_hangUpFailed());
    });
  }

  Future<void> _hangUpFailed() async {
    final id = current?.id;
    await _finish('failed');
    if (id != null) {
      try {
        await _api.callEnd(ApiCallEndInput(id: id, reason: ApiCallEndInputReason.failed));
      } catch (_) {}
    }
    unawaited(refresh());
  }

  /// A new offer looking for a new path (mine only when I called).
  Future<void> _restart() async {
    final c = current, e = engine;
    if (c == null || e == null || c.id == null || !c.out || c.phase == OcCallPhase.ended) return;
    try {
      final sdp = await e.restart();
      await _api.callUpdate(ApiCallUpdateInput(id: c.id!, sdp: sdp, sdpType: ApiCallSdpEventSdpType.offer));
    } catch (err, s) {
      _log.error('calls: reconnecting failed', err, s);
    }
  }

  /// The phone moved to another network during a call: find a path on the new one now (WhatsApp's way).
  void _networkChanged() {
    final c = current;
    if (c == null || c.phase != OcCallPhase.active) return;
    if (!c.reconnecting) {
      c.reconnecting = true;
      _changed();
    }
    _restartTimer?.cancel();
    _restartTimer = Timer(const Duration(milliseconds: 600), _restart);
    _giveUp ??= Timer(reconnectLimit, () {
      _giveUp = null;
      if (current == c && c.reconnecting) unawaited(_hangUpFailed());
    });
  }

  /// Every 2 s during the call: is the link weak? Two bad looks in a row show "Poor connection", two good ones hide it.
  void _watchQuality() {
    _qualityTimer ??= Timer.periodic(const Duration(seconds: 2), (_) async {
      final c = current, e = engine;
      if (c == null || e == null || c.phase != OcCallPhase.active) return;
      try {
        final q = await e.quality();
        if (q.poor) {
          _good = 0;
          if (++_bad >= 2 && !c.poor) {
            c.poor = true;
            _changed();
          }
        } else {
          _bad = 0;
          if (++_good >= 2 && c.poor) {
            c.poor = false;
            _changed();
          }
        }
      } catch (_) {}
    });
  }

  void _stopKeeping() {
    for (final t in [_restartTimer, _giveUp, _qualityTimer]) {
      t?.cancel();
    }
    _restartTimer = _giveUp = _qualityTimer = null;
    _bad = _good = 0;
  }

  // network candidates go out in small batches, once the server knows the call
  final _outgoing = <ApiIceCandidate>[];
  Timer? _candidateTimer;
  void _sendCandidates() {
    _candidateTimer ??= Timer(const Duration(milliseconds: 120), () {
      _candidateTimer = null;
      final id = current?.id;
      if (id == null || _outgoing.isEmpty) return;
      final list = [..._outgoing];
      _outgoing.clear();
      unawaited(_api.callIce(ApiCallIceInput(id: id, candidates: list)).then((_) {}, onError: (Object err) => _log.warn('calls: candidates not sent ($err)')));
    });
  }

  /// The call is over: stop the media, say why, then the screen closes.
  Future<void> _finish(String status, {String? say}) async {
    final c = current;
    if (c == null || c.phase == OcCallPhase.ended) return;
    c.phase = OcCallPhase.ended;
    c.end = status;
    _changed();
    _ringCheck?.cancel();
    _ringCheck = null;
    if (c.id != null) unawaited(OcRing.end(c.id!));   // the phone's own call screen (if it rang there) closes
    _candidateTimer?.cancel();
    _stopKeeping();
    _candidateTimer = null;
    _outgoing.clear();
    final e = engine;
    engine = null;
    try {
      await e?.close();
    } catch (_) {}
    if (say != null) _say(say, over: true);
    // (the screen shows "Call ended" a moment, then goes)
    Timer(const Duration(milliseconds: 1200), () {
      if (current == c) {
        current = null;
        _changed();
      }
    });
  }

  // ---- more people in the call ----
  /// somebody can be added now: we talk, and nobody shares a screen (a call of several people has no shared screen)
  bool get canAdd {
    final c = current;
    return c == null || c.moved ? _group.canAdd : c.phase == OcCallPhase.active && !c.adding && !c.sharing && !c.theirShare;
  }

  /// who can't be added: they are in the call, or their phone rings for it
  Set<String> get inCall => _group.current != null ? _group.inCall : {?current?.peer};

  /// Adds my contacts [uids] to the call on this phone. A one-to-one call becomes a call of several people without a
  /// group: it goes on without a break, and the other phone comes along.
  Future<void> addPeople(List<String> uids) async {
    final c = current;
    if (uids.isEmpty) return;
    if (c == null || c.moved) return _group.add(uids);
    if (c.id == null || c.phase != OcCallPhase.active || c.adding) return;
    c.adding = true;
    _changed();
    try {
      Future<ApiCallAddResult> ask() => _api.callAdd(ApiCallAddInput(id: c.id!, uids: uids, cam: c.video && c.cameraOn, mic: !c.muted));
      ApiCallAddResult r;
      try {
        r = await ask();
      } on OcError catch (err) {
        if (err.status != 410) rethrow;
        r = await ask();   // (they added somebody at the same moment: now into that call)
      }
      await _moveOver(c, call: r.call, sid: r.sid, ice: r.iceServers, profiles: r.profiles);
      if (r.busy.isNotEmpty) _say(_config.t('gcall.err.busy', {'name': r.busy.map(_chat.nameOf).join(', ')}));
    } on OcError catch (err) {
      if (current == c) _say(err.message ?? _t('calls.failed'));
    } catch (err, s) {
      _log.error('calls: nobody could be added', err, s);
    } finally {
      c.adding = false;
      if (current == c) {
        _changed();
        if (c.movedTo case final to?) unawaited(_goTo(c, to));
      }
    }
  }

  /// The other one added somebody: our call goes on in [to].
  Future<void> _goTo(OcCall c, String to) async {
    c.movedTo = to;
    if (c.adding || _going) return;   // (my own adding ends up there too)
    _going = true;
    bool on() => current == c && c.phase != OcCallPhase.ended;
    try {
      final r = await ocPatient(() => _api.gcallJoin(ApiGcallJoinInput(id: to, video: c.video && c.cameraOn)), whileTrue: on);
      await _moveOver(c, call: r.call, sid: r.sid, ice: r.iceServers, profiles: r.profiles);
    } on OcError catch (err) {
      _log.warn('calls: could not go on with more people (${err.message})');
      if (on()) await _finish(err.status == 410 || err.status == 404 ? 'ended' : 'failed');
    } catch (err, s) {
      _log.error('calls: could not go on with more people', err, s);
      if (on()) await _finish('failed');
    } finally {
      _going = false;
    }
  }

  bool _going = false;

  /// The stream is back: people were added while it was away?
  Future<void> _movedMeanwhile() async {
    final c = current;
    if (c?.id == null || c!.phase != OcCallPhase.active) return;
    try {
      final to = (await _api.callGet(ApiCallGetInput(id: c.id!))).moved;
      if (to != null && current == c && c.movedTo == null) await _goTo(c, to);
    } catch (_) {
      // (no network yet: the next hello asks again)
    }
  }

  /// This call ends here without a word and [GroupCallService] goes on with it: same microphone, same clock, same page.
  Future<void> _moveOver(OcCall c, {required ApiGroupCall call, required String sid, required List<ApiIceServer> ice, required Map<String, ApiProfile> profiles}) async {
    if (current != c || c.phase == OcCallPhase.ended) return _group.hungUpMeanwhile(call.id, sid);
    if (c.sharing) await stopShare();
    if (current != c || c.phase == OcCallPhase.ended) return _group.hungUpMeanwhile(call.id, sid);
    final e = engine;
    engine = null;
    _stopKeeping();
    _candidateTimer?.cancel();
    _candidateTimer = null;
    _outgoing.clear();
    e
      ?..onCandidate = null
      ..onLink = null
      ..onRemoteVideo = null
      ..onNote = null
      ..onShareEnded = null
      ..onOutputs = null;
    final sound = outputs;
    outputs = const [];
    c.moved = true;
    final going = _group.takeOver(c, e, call: call, sid: sid, ice: ice, profiles: profiles, sound: sound);
    current = null;
    unawaited(screen.pip(on: false));
    _changed();
    _group.soundChanged();
    _showMoved();
    await going;
    unawaited(refresh());
  }

  /// The page of a call of several people takes the place of the call's page (what was open over it closes).
  void _showMoved() {
    var found = false;
    _nav.popUntil((r) => (found = r.settings.name == Routes.callView) || r.isFirst);
    unawaited(found ? _nav.replaceWithGroupCallView(transition: ocFade) : _nav.navigateToGroupCallView());
  }

  // ---- in a call ----
  void toggleMute() {
    final c = current;
    if (c == null) return;
    c.muted = !c.muted;
    engine?.setMuted(c.muted);
    _changed();
  }

  void toggleCamera() {
    final c = current;
    if (c == null || !c.video) return;
    c.cameraOn = !c.cameraOn;
    engine?.setCamera(c.cameraOn);
    engine?.note({'cam': c.cameraOn});
    _changed();
  }

  Future<void> flip() async => engine?.flip();

  // ---- where the sound goes ([OcCallAudio]) ----
  @override
  OcCallSound? get soundCall => current;
  @override
  OcSoundEngine? get soundEngine => engine;
  @override
  void soundChanged() => _changed();
  @override
  LoggerService get soundLog => _log;

  // ---- my screen ----
  /// Shares my screen in the call (the phone asks first), or stops sharing it.
  Future<void> toggleShare() async {
    final c = current, e = engine;
    if (c == null || e == null || c.phase != OcCallPhase.active) return;
    if (c.sharing) return stopShare();
    try {
      final offer = await e.startShare(title: _t('calls.share.noticeTitle'), text: _t('calls.share.noticeText'));
      if (current != c) return;
      c.sharing = true;
      e.note({'share': true});
      _changed();
      if (offer != null && c.id != null) await _api.callUpdate(ApiCallUpdateInput(id: c.id!, sdp: offer, sdpType: ApiCallSdpEventSdpType.offer));
    } on OcShareRefused {
      // (said no on the phone's own question: nothing to say)
    } catch (err, s) {
      _log.error('calls: sharing the screen failed', err, s);
      _say(_t('calls.share.err'));
    }
  }

  /// Back to my camera (or no picture in a voice call). Also when the phone's own Stop ends it.
  Future<void> stopShare() async {
    final c = current;
    if (c == null || !c.sharing) return;
    c.sharing = false;
    _changed();
    engine?.note({'share': false});
    try {
      await engine?.stopShare();
    } catch (err, s) {
      _log.error('calls: stopping the shared screen failed', err, s);
    }
  }

  // ---- a voice call turning into video ----
  /// Turns my camera on in a voice call (or answers "Turn on yours too?"): the call becomes a video call.
  Future<void> turnOnVideo() async {
    final c = current, e = engine;
    if (c == null || e == null || c.phase != OcCallPhase.active || (c.video && !c.videoAsked)) return;
    if (!await allowed(true)) return;
    try {
      final offer = await e.addCamera();
      if (current != c) return;
      c.video = true;
      c.cameraOn = true;
      c.videoAsked = false;
      e.note({'cam': true});
      // (the sound moves to the speaker, as in a video call, unless a headset has it)
      unawaited(soundForPictures());
      _changed();
      if (offer != null && c.id != null) {
        await _api.callUpdate(ApiCallUpdateInput(id: c.id!, sdp: offer, sdpType: ApiCallSdpEventSdpType.offer, kind: ApiMessageCallKind.video));
      }
    } catch (err, s) {
      _log.error('calls: turning the camera on failed', err, s);
      _say(_t('calls.needCamera'));
    }
  }

  /// "Not now" to their video: the call goes on, they see no picture of me.
  void notNowVideo() {
    final c = current;
    if (c == null || !c.videoAsked) return;
    c.videoAsked = false;
    _changed();
  }

  /// The microphone (and the camera) may be used: asks the phone, says why when not.
  Future<bool> allowed(bool video) async {
    final perms = locator<PermissionService>();
    if (await perms.request(OcPermission.microphone) != OcPermissionState.granted) {
      _say(_t('calls.needMic'));
      return false;
    }
    if (video && await perms.request(OcPermission.camera) != OcPermissionState.granted) {
      _say(_t('calls.needCamera'));
      return false;
    }
    return true;
  }

  /// [over]: the call ended, so its screen closes in a moment: the page behind it says it
  void _say(String text, {bool over = false}) {
    final notes = locator<PageNoteService>();
    notes.say(text, leaving: over && notes.at(page));
  }

  /// the call screens' name for [PageNoteService.at]
  static const page = 'call';
  NavigationService get _nav => locator<NavigationService>();

  Future<void> _useKept() async {
    try {
      final raw = await _kept.read('calls');
      if (raw != null && !_loaded) {
        final r = ApiCallsResult.fromJson(jsonDecode(raw) as Map<String, Object?>);
        for (final e in r.profiles.entries) {
          _chat.profiles.putIfAbsent(e.key, () => e.value);
        }
        history = r.calls;
        groupHistory = r.groups ?? const [];
        _changed();
      }
    } catch (e, s) {
      _log.error('calls: the kept history could not be read', e, s);
    }
  }

  /// Ask the server for the latest calls (quietly: offline keeps what the phone has).
  Future<void> refresh() async {
    if (_chat.uid == null) return;
    try {
      final r = await _api.calls(const ApiCallsInput());
      _chat.profiles.addAll(r.profiles);
      _loaded = true;
      history = r.calls;
      groupHistory = r.groups ?? const [];
      _changed();
      _keep(r.profiles);
    } on OcError catch (e) {
      if (!e.offline) _log.warn('calls: history not loaded (${e.message})');
    } catch (e, s) {
      _log.error('calls: history not loaded', e, s);
    }
  }

  void _keep([Map<String, ApiProfile>? profiles]) {
    final p = profiles ?? {for (final c in history) if (_chat.profiles[c.withValue] != null) c.withValue: _chat.profiles[c.withValue]!};
    unawaited(_kept.write('calls', jsonEncode(ApiCallsResult(calls: history, groups: groupHistory, more: false, profiles: p).toJson())));
  }

  /// a call I didn't pick up (incoming, missed or declined by nobody)
  static bool missed(ApiCallInfo c) => !c.out && (c.status == ApiCallInfoStatus.missed || c.status == ApiCallInfoStatus.cancelled);

  /// Remove calls from my history (on the phone at once, then on the server).
  Future<void> remove(List<String> ids) async {
    history = [for (final c in history) if (!ids.contains(c.id)) c];
    groupHistory = [for (final c in groupHistory) if (!ids.contains(c.id)) c];
    _changed();
    _keep();
    try {
      await _api.callsDelete(ApiCallsDeleteInput(ids: ids));
    } on OcError catch (e) {
      _log.warn('calls: not removed on the server (${e.message})');
    } catch (e, s) {
      _log.error('calls: not removed on the server', e, s);
    }
  }

  /// Signed out: forget everything.
  void reset() {
    _group.reset();
    _stopKeeping();
    _ringCheck?.cancel();
    _ringCheck = null;
    unawaited(_netSub?.cancel());
    _netSub = null;
    unawaited(engine?.close());
    engine = null;
    current = null;
    unawaited(screen.apply(near: false, awake: false));
    unawaited(screen.pip(on: false));
    unawaited(_sub?.cancel());
    _sub = null;
    _loaded = false;
    history = const [];
    groupHistory = const [];
    _changed();
  }
}
