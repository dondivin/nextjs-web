import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/ui/views/search/search_viewmodel.dart';
import 'package:talkbie/ui/views/new_chat/new_chat_viewmodel.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/call_engine.dart';
import 'package:talkbie/services/call_service.dart';
import 'package:talkbie/services/call_tones.dart';
import 'package:talkbie/services/oc_ring.dart';
import 'package:talkbie/services/permission_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/data_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/call/call_view.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_viewmodel.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/views/new_call/new_call_view.dart';
import 'package:talkbie/ui/views/new_call/new_call_viewmodel.dart';
import 'package:talkbie/app/app.router.dart';

import 'package:talkbie/utils/patient.dart';
import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2', cleo = '6b1e9be452f3730f6bbe9c00';

Map<String, Object?> history() {
  final now = DateTime.now().millisecondsSinceEpoch;
  return {
    'calls': [
      {'id': 'c2', 'with': cleo, 'out': false, 'kind': 'video', 'status': 'missed', 'at': now - 60000, 'duration': 0},
      {'id': 'c1', 'with': ben, 'out': true, 'kind': 'voice', 'status': 'ended', 'at': now - 3600000, 'duration': 151},
    ],
    'more': false,
    'profiles': {
      cleo: {'name': 'Cleo Test', 'gradient': 'linear-gradient(135deg, #7db342, #2e7d32)', 'avatarUrl': null},
    },
  };
}

void main() {
  callFlow();
  callScreen();
  callLines();
  sharingScreens();
  keepingUp();
  rungOnThePhone();
  tones();
  ringing();
  newCall();
  test('the calls history: kept on the phone (a new start offline shows it), missed calls marked, removed at once', () async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
    await locator<ConfigService>().load();
    await locator<SessionService>().restore();
    locator<ChatService>().attach();
    s.live.emit(fixture('hello_member.json'));
    await pumpEventQueue();
    String t(String k) => locator<ConfigService>().t(k);

    s.server.on('/chat-api/calls', (_) => history());
    final calls = locator<CallService>();
    await calls.refresh();
    final m = ChatListViewModel();
    expect(m.callHistory.map((c) => c.id), ['c2', 'c1']);
    expect(m.missedCall(m.callHistory[0]), isTrue);
    expect(m.callLine(m.callHistory[0]), t('calls.missed'));
    expect(m.callLine(m.callHistory[1]), '${t('calls.outgoing')} · 2:31');
    expect(m.person(cleo).name, 'Cleo Test');

    // a new start, the server out of reach: the kept history shows
    s.server.on('/chat-api/calls', (_) => throw const OcError(status: 0, message: 'offline', path: '/chat-api/calls'));
    final again = CallService()..attach();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await pumpEventQueue();
    expect(again.history.map((c) => c.id), ['c2', 'c1']);

    // removing: gone at once, then the server is told
    final asked = <Object?>[];
    s.server.on('/chat-api/calls-delete', (b) {
      asked.add(b);
      return {'removed': 1};
    });
    await calls.remove(['c1']);
    expect(calls.history.map((c) => c.id), ['c2']);
    expect(asked, hasLength(1));
  });
}

/// The media without a phone: records what the call asked of it.
class FakeEngine extends OcCallEngine {
  bool opened = false, closed = false, video = false, muted = false;
  String? acceptedAnswer, answeredOffer;
  final added = <ApiIceCandidate>[];

  @override
  Future<void> open({required List<ApiIceServer> ice, required bool video}) async {
    opened = true;
    this.video = video;
  }

  @override
  Future<String> offer() async => 'v=0 offer';

  @override
  Future<String> answer(String offer) async {
    answeredOffer = offer;
    return 'v=0 answer';
  }

  @override
  Future<void> accept(String answer) async => acceptedAnswer = answer;

  @override
  Future<void> addCandidates(List<ApiIceCandidate> candidates) async => added.addAll(candidates);

  int restarts = 0;
  @override
  Future<String> restart() async {
    restarts++;
    return 'v=0 restart';
  }

  OcCallQuality now = const OcCallQuality(rtt: .05, loss: 0);
  @override
  Future<OcCallQuality> quality() async => now;

  @override
  void setMuted(bool muted) => this.muted = muted;
  @override
  void setCamera(bool on) {}
  @override
  Future<void> flip() async {}
  final speakerLog = <bool>[];
  @override
  Future<void> setSpeaker(bool on) async => speakerLog.add(on);
  @override
  Widget remoteView({bool whole = false}) => const SizedBox();

  // where the sound can go, and where it was sent
  List<OcAudioOut> outs = const [];
  final routed = <OcAudioOut>[];
  @override
  Future<List<OcAudioOut>> outputs() async => outs;
  @override
  Future<void> route(OcAudioOut out) async => routed.add(out);

  // notes to the other phone, the camera added later, the shared screen
  final notes = <Map<String, Object?>>[];
  @override
  void note(Map<String, Object?> note) => notes.add(note);
  bool cameraAdded = false, shared = false, refuse = false;
  String? shareOffer = 'v=0 share';
  @override
  Future<String?> addCamera() async {
    cameraAdded = true;
    return 'v=0 camera';
  }

  @override
  Future<String?> startShare({required String title, required String text}) async {
    if (refuse) throw const OcShareRefused();
    shared = true;
    return shareOffer;
  }

  @override
  Future<void> stopShare() async => shared = false;
  @override
  Widget localView() => const SizedBox();
  @override
  bool get remoteHasVideo => false;

  @override
  Future<void> close() async => closed = true;
}

Future<({FakeServer server, FakeNavigation nav, FakeLive live})> signedIn() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await pumpEventQueue();
  s.server
    ..on('/chat-api/calls', (_) => {'calls': [], 'more': false, 'profiles': <String, Object?>{}})
    ..on('/chat-api/ice', (_) => {'iceServers': [{'urls': ['stun:stun.example.org']}]})
    ..on('/chat-api/call-ice', (_) => {})
    ..on('/chat-api/call-ring', (_) => {})
    ..on('/chat-api/call-end', (_) => {'status': 'ended', 'duration': 0});
  return s;
}

void callFlow() {
  test('I call: offer sent, ringing, their answer used, connected (the timer starts), my candidates sent; hanging up ends it', () async {
    final s = await signedIn();
    s.server.on('/chat-api/call-start', (_) => {'id': 'k1', 'status': 'ringing', 'iceServers': []});
    late FakeEngine e;
    final calls = CallService(engine: () => e = FakeEngine())..attach();
    await calls.start(ben, video: true);
    expect(e.opened && e.video, isTrue);
    final start = s.server.calls.firstWhere((c) => c.$1 == '/chat-api/call-start').$2;
    expect(start['to'], ben);
    expect(start['kind'], 'video');
    expect(start['sdp'], 'v=0 offer');
    expect(calls.current!.phase, OcCallPhase.calling, reason: 'the server took the call: their phone may still be off');
    s.live.emit({'type': 'callState', 'id': 'other', 'state': 'ringing'});
    await pumpEventQueue();
    expect(calls.current!.phase, OcCallPhase.calling);
    s.live.emit({'type': 'callState', 'id': 'k1', 'state': 'ringing'});
    await pumpEventQueue();
    expect(calls.current!.phase, OcCallPhase.ringing, reason: 'their phone says it rings');
    expect(s.nav.log.last, contains('/call-view'));

    // my candidates go out in a batch
    e.onCandidate!(const ApiIceCandidate(candidate: 'candidate:1', sdpMid: '0', sdpMLineIndex: 0));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(s.server.paths, contains('/chat-api/call-ice'));

    // they answer, then the phones connect
    s.live.emit({'type': 'callAnswer', 'id': 'k1', 'sdp': 'v=0 their answer'});
    await pumpEventQueue();
    expect(e.acceptedAnswer, 'v=0 their answer');
    expect(calls.current!.phase, OcCallPhase.connecting);
    e.onLink!(OcCallLink.connected);
    expect(calls.current!.phase, OcCallPhase.active);
    expect(calls.current!.startedAt, isNotNull);

    calls.toggleMute();
    expect(e.muted, isTrue);

    await calls.hangUp();
    expect(calls.current!.phase, OcCallPhase.ended);
    expect(e.closed, isTrue);
    expect(s.server.calls.firstWhere((c) => c.$1 == '/chat-api/call-end').$2['reason'], 'hangup');
    await Future<void>.delayed(const Duration(milliseconds: 1300));
    expect(calls.current, isNull, reason: 'the screen shows "Call ended" a moment, then the call is gone');
  });

  test('the screen in a call: dark at the ear in a voice call (not with the speaker or a ringing call here), awake in a video call, back to normal at the end', () async {
    final s = await signedIn();
    s.server.on('/chat-api/call-start', (_) => {'id': 'k1', 'status': 'ringing', 'iceServers': []});
    late FakeEngine e;
    final calls = CallService(engine: () => e = FakeEngine())..attach();
    await calls.start(ben);
    expect(calls.screen.state, (near: true, awake: false), reason: 'my voice call rings: the phone may be at my ear');
    s.live.emit({'type': 'callAnswer', 'id': 'k1', 'sdp': 'v=0 their answer'});
    await pumpEventQueue();
    e.onLink!(OcCallLink.connected);
    expect(calls.screen.state.near, isTrue);
    await calls.toggleSpeaker();
    expect(calls.screen.state.near, isFalse, reason: 'on the speaker the phone is not at the ear');
    await calls.toggleSpeaker();
    expect(calls.screen.state.near, isTrue);
    await calls.hangUp();
    expect(calls.screen.state, (near: false, awake: false), reason: 'the call is over: the screen lights up again');
    await Future<void>.delayed(const Duration(milliseconds: 1300));

    await calls.start(ben, video: true);
    expect(calls.screen.state, (near: false, awake: true), reason: 'a video call: my camera, the screen stays on');
    calls.toggleCamera();
    expect(calls.screen.state.near, isFalse, reason: 'still on the speaker');
    await calls.hangUp();
    expect(calls.screen.state, (near: false, awake: false));
  });

  // a call of mine that is under way (voice unless [video])
  Future<({CallService calls, FakeEngine e, FakeServer server, FakeLive live})> talking({bool video = false, List<OcAudioOut> outs = const []}) async {
    final s = await signedIn();
    s.server
      ..on('/chat-api/call-start', (_) => {'id': 'k1', 'status': 'ringing', 'iceServers': []})
      ..on('/chat-api/call-update', (_) => {});
    late FakeEngine e;
    final calls = CallService(engine: () => e = FakeEngine()..outs = outs)..attach();
    await calls.start(ben, video: video);
    s.live.emit({'type': 'callAnswer', 'id': 'k1', 'sdp': 'v=0 their answer'});
    await pumpEventQueue();
    e.onLink!(OcCallLink.connected);
    await pumpEventQueue();
    return (calls: calls, e: e, server: s.server, live: s.live);
  }

  const phone = OcAudioOut(OcAudioKind.earpiece, id: 'earpiece'), loud = OcAudioOut(OcAudioKind.speaker, id: 'speaker');
  const pods = OcAudioOut(OcAudioKind.bluetooth, id: 'bluetooth', name: 'AirPods Pro');

  test('audio: only the phone and the speaker: a switch; a Bluetooth headset that comes takes the sound, and gives it back when it goes', () async {
    final x = await talking(outs: [phone, loud]);
    expect(x.calls.audioChoice, isFalse, reason: 'no headset: the button switches the speaker');
    expect(x.calls.screen.state.near, isTrue);

    x.e.outs = [phone, loud, pods];
    x.e.onOutputs!();
    await pumpEventQueue();
    expect(x.calls.audioChoice, isTrue);
    expect((x.calls.current!.audio, x.calls.current!.audioName), (OcAudioKind.bluetooth, 'AirPods Pro'));
    expect(x.e.routed.last, pods);
    expect(x.calls.screen.state.near, isFalse, reason: 'with a headset the phone is not at the ear');

    await x.calls.chooseAudio(loud);
    expect(x.calls.current!.speaker, isTrue);
    await x.calls.chooseAudio(pods);

    x.e.outs = [phone, loud];
    x.e.onOutputs!();
    await pumpEventQueue();
    expect(x.calls.current!.audio, OcAudioKind.earpiece, reason: 'the headset went: back to the earpiece in a voice call');
    expect(x.e.routed.last, phone);
    expect(x.calls.screen.state.near, isTrue);
    await x.calls.hangUp();
  });

  test('a headset already there when the call starts takes the sound', () async {
    final x = await talking(outs: [phone, loud, pods]);
    expect(x.calls.current!.audio, OcAudioKind.bluetooth);
    await x.calls.hangUp();
  });

  test('sharing my screen: the phone asks, the picture goes out (a new offer in a voice call), the other phone is told; the phone\'s own Stop ends it', () async {
    final x = await talking();
    await x.calls.toggleShare();
    expect(x.e.shared, isTrue);
    expect(x.calls.current!.sharing, isTrue);
    expect(x.e.notes.last, {'share': true});
    final up = x.server.calls.lastWhere((c) => c.$1 == '/chat-api/call-update').$2;
    expect((up['sdp'], up['sdpType']), ('v=0 share', 'offer'));
    expect(x.calls.screen.state, (near: false, awake: true), reason: 'sharing: the screen stays on');

    await x.calls.toggleShare();
    expect((x.e.shared, x.calls.current!.sharing), (false, false));
    expect(x.e.notes.last, {'share': false});

    await x.calls.toggleShare();
    x.e.onShareEnded!();
    await pumpEventQueue();
    expect(x.calls.current!.sharing, isFalse, reason: 'stopped from the phone itself');

    x.e.refuse = true;
    await x.calls.toggleShare();
    expect(x.calls.current!.sharing, isFalse, reason: 'said no on the phone: nothing shared, nothing said');
    await x.calls.hangUp();
  });

  test('the small window over other apps: allowed while a call with a picture is under way, not in a voice call, gone at the end', () async {
    final x = await talking();
    expect(x.calls.screen.pipOn, isFalse, reason: 'a voice call: no picture to keep small');
    await x.calls.toggleShare();
    expect(x.calls.screen.pipOn, isTrue);
    await x.calls.toggleShare();
    await x.calls.turnOnVideo();
    expect(x.calls.screen.pipOn, isTrue);
    await x.calls.hangUp();
    expect(x.calls.screen.pipOn, isFalse);
  });

  test('their notes: their camera off, their screen shared', () async {
    final x = await talking(video: true);
    x.e.onNote!({'cam': false});
    expect(x.calls.current!.theirCamera, isFalse);
    x.e.onNote!({'share': true});
    expect(x.calls.current!.theirShare, isTrue);
    x.calls.toggleCamera();
    expect(x.e.notes.last, {'cam': false});
    await x.calls.hangUp();
  });

  test('a voice call turns into video: my camera is added with a new offer (kind video), the sound goes to the speaker; theirs asks me', () async {
    final x = await talking(outs: [phone, loud]);
    await x.calls.turnOnVideo();
    expect(x.e.cameraAdded, isTrue);
    expect(x.calls.current!.video, isTrue);
    expect(x.calls.current!.speaker, isTrue);
    final up = x.server.calls.lastWhere((c) => c.$1 == '/chat-api/call-update').$2;
    expect((up['sdp'], up['kind']), ('v=0 camera', 'video'));
    await x.calls.hangUp();
    await Future<void>.delayed(const Duration(milliseconds: 1300));

    // they turn theirs on: I'm asked; "Not now", then yes
    final y = await talking();
    y.live.emit({'type': 'callSdp', 'id': 'k1', 'sdp': 'v=0 their camera', 'sdpType': 'offer', 'kind': 'video'});
    await pumpEventQueue();
    expect(y.calls.current!.videoAsked, isTrue);
    expect(y.e.answeredOffer, 'v=0 their camera');
    y.calls.notNowVideo();
    expect(y.calls.current!.videoAsked, isFalse);
    expect(y.calls.current!.video, isFalse, reason: 'they see no picture of me');
    y.live.emit({'type': 'callSdp', 'id': 'k1', 'sdp': 'v=0 again', 'sdpType': 'offer', 'kind': 'video'});
    await pumpEventQueue();
    await y.calls.turnOnVideo();
    expect((y.calls.current!.video, y.calls.current!.videoAsked, y.e.cameraAdded), (true, false, true));
    await y.calls.hangUp();
  });

  test('a call comes: it rings here; answering uses their offer; a second call meanwhile gets "busy"', () async {
    final s = await signedIn();
    s.server
      ..on('/chat-api/call-get', (_) => {
            'call': {'id': 'k2', 'with': cleo, 'out': false, 'kind': 'voice', 'status': 'ringing', 'at': 1, 'duration': 0},
            'sdp': 'v=0 their offer',
            'candidates': [{'candidate': 'candidate:9', 'sdpMid': '0', 'sdpMLineIndex': 0}],
            'iceServers': [],
            'profiles': <String, Object?>{},
          })
      ..on('/chat-api/call-answer', (_) => {'iceServers': []});
    late FakeEngine e;
    final calls = CallService(engine: () => e = FakeEngine())..attach();
    s.live.emit({'type': 'call', 'id': 'k2', 'from': cleo, 'kind': 'voice', 'sdp': 'v=0 their offer', 'at': 1});
    await pumpEventQueue();
    expect(calls.current!.phase, OcCallPhase.incoming);
    expect(calls.current!.peer, cleo);
    expect(s.server.paths, contains('/chat-api/call-ring'));

    // a second call while this one rings: busy
    s.live.emit({'type': 'call', 'id': 'k3', 'from': ben, 'kind': 'voice', 'sdp': 'x', 'at': 2});
    await pumpEventQueue();
    final busy = s.server.calls.where((c) => c.$1 == '/chat-api/call-end').single.$2;
    expect(busy['id'], 'k3');
    expect(busy['reason'], 'busy');
    expect(calls.current!.id, 'k2');

    await calls.accept();
    expect(e.answeredOffer, 'v=0 their offer');
    expect(e.added.map((c) => c.candidate), ['candidate:9']);
    expect(s.server.calls.firstWhere((c) => c.$1 == '/chat-api/call-answer').$2['sdp'], 'v=0 answer');
    expect(calls.current!.phase, OcCallPhase.connecting);

    // they hang up
    s.live.emit({'type': 'callEnd', 'id': 'k2', 'status': 'ended', 'duration': 12, 'by': cleo});
    await pumpEventQueue();
    expect(calls.current!.phase, OcCallPhase.ended);
    expect(e.closed, isTrue);
  });

  test('declining: the server is told "decline"; no microphone: no call and a message', () async {
    final s = await signedIn();
    final calls = CallService(engine: FakeEngine.new)..attach();
    s.live.emit({'type': 'call', 'id': 'k4', 'from': cleo, 'kind': 'video', 'sdp': 'o', 'at': 1});
    await pumpEventQueue();
    await calls.decline();
    expect(s.server.calls.firstWhere((c) => c.$1 == '/chat-api/call-end').$2['reason'], 'decline');
    await Future<void>.delayed(const Duration(milliseconds: 1300));

    (locator<PermissionService>() as FakePermissions).states[OcPermission.microphone] = OcPermissionState.blocked;
    await calls.start(ben);
    expect(calls.current, isNull);
    expect(s.server.paths, isNot(contains('/chat-api/call-start')));
  });
}

void callScreen() {
  testWidgets('the call screen: a call ringing here shows Decline / Accept; answered, mute and end', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late FakeServer server;
    late FakeLive live;
    await tester.runAsync(() async {
      final s = await signedIn();
      server = s.server;
      live = s.live;
      server
        ..on('/chat-api/call-get', (_) => {
              'call': {'id': 'k5', 'with': cleo, 'out': false, 'kind': 'voice', 'status': 'ringing', 'at': 1, 'duration': 0},
              'sdp': 'o',
              'iceServers': [],
              'profiles': <String, Object?>{},
            })
        ..on('/chat-api/call-answer', (_) => {'iceServers': []});
      locator.unregister<CallService>();
      locator.registerSingleton<CallService>(CallService(engine: FakeEngine.new)..attach());
      live.emit({'type': 'call', 'id': 'k5', 'from': cleo, 'kind': 'voice', 'sdp': 'o', 'at': 1});
      await pumpEventQueue();
    });
    String t(String k) => locator<ConfigService>().t(k);
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
      child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const CallView()),
    ));
    await tester.pump();
    expect(find.byKey(const Key('call-accept')), findsOneWidget);
    expect(find.byKey(const Key('call-decline')), findsOneWidget);
    expect(find.text(t('calls.push.voice')), findsOneWidget);
    expect(find.byKey(const Key('call-end')), findsNothing);

    await tester.runAsync(() => locator<CallService>().accept());
    await tester.pump();
    expect(find.byKey(const Key('call-mute')), findsOneWidget);
    expect(find.byKey(const Key('call-end')), findsOneWidget);
    expect(find.text(t('calls.connecting')), findsOneWidget);
    expect(server.paths, contains('/chat-api/call-answer'));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

/// A call in progress (mine): answered and connected.
Future<(CallService, FakeEngine, FakeServer, FakeLive)> talking() async {
  final s = await signedIn();
  s.server
    ..on('/chat-api/call-start', (_) => {'id': 'k9', 'status': 'ringing', 'iceServers': []})
    ..on('/chat-api/call-update', (_) => {});
  late FakeEngine e;
  final calls = CallService(engine: () => e = FakeEngine())..attach();
  await calls.start(ben);
  s.live.emit({'type': 'callAnswer', 'id': 'k9', 'sdp': 'a'});
  await pumpEventQueue();
  e.onLink!(OcCallLink.connected);
  return (calls, e, s.server, s.live);
}

void keepingUp() {
  test('the link drops: "Reconnecting…", a new offer after 2 s (call-update), their answer used, back to the call', () async {
    final (calls, e, server, live) = await talking();
    e.onLink!(OcCallLink.lost);
    expect(calls.current!.reconnecting, isTrue);
    expect(e.restarts, 0, reason: 'a short drop often comes back by itself');
    await Future<void>.delayed(const Duration(milliseconds: 2300));
    expect(e.restarts, 1);
    final update = server.calls.lastWhere((c) => c.$1 == '/chat-api/call-update').$2;
    expect(update['sdpType'], 'offer');
    expect(update['sdp'], 'v=0 restart');
    // their answer, then the link is back: the call goes on, the timer kept
    final started = calls.current!.startedAt;
    live.emit({'type': 'callSdp', 'id': 'k9', 'sdp': 'v=0 new answer', 'sdpType': 'answer'});
    await pumpEventQueue();
    expect(e.acceptedAnswer, 'v=0 new answer');
    e.onLink!(OcCallLink.connected);
    expect(calls.current!.reconnecting, isFalse);
    expect(calls.current!.startedAt, started);
    await calls.hangUp();
  });

  test('the phone moves to another network during the call: it reconnects on the new one at once', () async {
    final (calls, e, _, _) = await talking();
    final net = locator<DataService>();
    net.seen([ConnectivityResult.wifi]);
    net.seen([ConnectivityResult.mobile]);
    await pumpEventQueue();
    expect(calls.current!.reconnecting, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    expect(e.restarts, 1);
    await calls.hangUp();
  });

  test('a weak link: "Poor connection" after two bad looks, gone after two good ones', () async {
    final (calls, e, _, _) = await talking();
    e.now = const OcCallQuality(rtt: .9, loss: .2);
    await Future<void>.delayed(const Duration(milliseconds: 4300));
    expect(calls.current!.poor, isTrue);
    e.now = const OcCallQuality(rtt: .05, loss: 0);
    await Future<void>.delayed(const Duration(milliseconds: 4300));
    expect(calls.current!.poor, isFalse);
    await calls.hangUp();
  });
}

/// A call rung on the phone's own call screen from a push (the app was closed): answer, decline, or the caller gave up.
void rungOnThePhone() {
  Map<String, Object?> got(String status) => {
        'call': {'id': 'p1', 'with': cleo, 'out': false, 'kind': 'video', 'status': status, 'at': 1, 'duration': 0},
        'sdp': 'v=0 their offer',
        'candidates': <Object?>[],
        'iceServers': <Object?>[],
        'profiles': <String, Object?>{},
      };

  test('answered on the phone\'s call screen: the call is read from the server, answered, and the call screen opens', () async {
    final s = await signedIn();
    s.server
      ..on('/chat-api/call-get', (_) => got('ringing'))
      ..on('/chat-api/call-answer', (_) => {'iceServers': []});
    late FakeEngine e;
    final calls = CallService(engine: () => e = FakeEngine())..attach();
    await calls.acceptRung(id: 'p1', from: cleo, video: true);
    expect(calls.current!.id, 'p1');
    expect(calls.current!.system, isTrue);
    expect(calls.current!.video, isTrue);
    expect(e.answeredOffer, 'v=0 their offer');
    expect(s.server.paths, contains('/chat-api/call-answer'));
    expect(s.nav.log.last, contains('/call-view'));

    // the stream later says the same call: still one call, not a second ring
    s.live.emit({'type': 'call', 'id': 'p1', 'from': cleo, 'kind': 'video', 'sdp': 'v=0 their offer', 'at': 1});
    await pumpEventQueue();
    expect(calls.current!.id, 'p1');
    expect(s.server.calls.where((c) => c.$1 == '/chat-api/call-end'), isEmpty, reason: 'not "busy" for its own call');

    // answered twice (the event and the start-up check both say it): answered once
    await calls.acceptRung(id: 'p1', from: cleo, video: true);
    expect(s.server.calls.where((c) => c.$1 == '/chat-api/call-answer'), hasLength(1));
    await calls.hangUp();
  });

  test('declined on the phone\'s call screen, before the app knew the call: the server is told "decline"', () async {
    final s = await signedIn();
    final calls = CallService(engine: FakeEngine.new)..attach();
    await calls.declineRung('p2');
    final end = s.server.calls.firstWhere((c) => c.$1 == '/chat-api/call-end').$2;
    expect(end['id'], 'p2');
    expect(end['reason'], 'decline');
    expect(calls.current, isNull);
  });

  test('a ring for a call that is over already: nothing rings here', () async {
    final s = await signedIn();
    s.server.on('/chat-api/call-get', (_) => got('cancelled'));
    final calls = CallService(engine: FakeEngine.new)..attach();
    expect(await calls.rungFromPush(id: 'p1', from: cleo, video: false), isFalse);
    expect(calls.current, isNull);
  });

  test('the caller hangs up while the phone screen rings and no stream is there: the ring stops within 4 s', () async {
    final s = await signedIn();
    var status = 'ringing';
    s.server.on('/chat-api/call-get', (_) => got(status));
    final calls = CallService(engine: FakeEngine.new)..attach();
    expect(await calls.rungFromPush(id: 'p1', from: cleo, video: false), isTrue);
    expect(calls.current!.phase, OcCallPhase.incoming);
    status = 'cancelled';
    await Future<void>.delayed(const Duration(milliseconds: 4300));
    expect(calls.current!.phase, OcCallPhase.ended);
    expect(calls.current!.end, 'missed');
  });

  group('Accept on a phone that was asleep', () {
    setUp(() => OcPatience.every = const Duration(milliseconds: 20));
    tearDown(() {
      OcPatience.every = const Duration(milliseconds: 800);
      OcPatience.until = const Duration(seconds: 25);
    });
    Never offline(String path) => throw OcError(status: 0, message: 'offline', path: path);

    test('no network for the first seconds: "Connecting…" shows at once, and the call is answered when it is there', () async {
      final s = await signedIn();
      var tries = 0, answers = 0;
      s.server
        ..on('/chat-api/call-get', (_) => ++tries < 4 ? offline('/chat-api/call-get') : got('ringing'))
        ..on('/chat-api/call-answer', (_) => ++answers < 2 ? offline('/chat-api/call-answer') : {'iceServers': []});
      late FakeEngine e;
      final calls = CallService(engine: () => e = FakeEngine())..attach();
      final done = calls.acceptRung(id: 'p1', from: cleo, video: false);
      await pumpEventQueue();
      expect(calls.current!.phase, OcCallPhase.connecting);
      expect(s.nav.log.last, contains('/call-view'));
      await done;
      expect(answers, 2);
      e.onLink!(OcCallLink.connected);
      expect(calls.current!.phase, OcCallPhase.active);
      await calls.hangUp();
    });

    test('my answer arrived and only the reply got lost: the call goes on, not answered twice', () async {
      final s = await signedIn();
      var status = 'ringing';
      s.server
        ..on('/chat-api/call-get', (_) => got(status))
        ..on('/chat-api/call-answer', (_) {
          status = 'accepted';
          offline('/chat-api/call-answer');
        });
      final calls = CallService(engine: FakeEngine.new)..attach();
      await calls.acceptRung(id: 'p1', from: cleo, video: false);
      expect(s.server.paths.where((p) => p == '/chat-api/call-answer'), hasLength(1));
      expect(calls.current!.phase, OcCallPhase.connecting);
      await calls.hangUp();
    });

    test('no network at all, or hung up while waiting: it ends, the microphone stays off', () async {
      final s = await signedIn();
      OcPatience.until = const Duration(milliseconds: 60);
      s.server.on('/chat-api/call-get', (_) => offline('/chat-api/call-get'));
      final made = <FakeEngine>[];
      final calls = CallService(engine: () => (made..add(FakeEngine())).last)..attach();
      await calls.acceptRung(id: 'p1', from: cleo, video: false);
      expect((calls.current!.phase, calls.current!.end), (OcCallPhase.ended, 'failed'));
      await Future<void>.delayed(const Duration(milliseconds: 1300));

      OcPatience.until = const Duration(seconds: 5);
      final done = calls.acceptRung(id: 'p3', from: cleo, video: false);
      await pumpEventQueue();
      await calls.hangUp();
      await done;
      expect(calls.current!.phase, OcCallPhase.ended);
      expect(made, isEmpty);
    });

    test('an old answered call the phone still had when the app starts: nothing shows', () async {
      final s = await signedIn();
      s.server.on('/chat-api/call-get', (_) => got('ended'));
      final calls = CallService(engine: FakeEngine.new)..attach();
      final pages = s.nav.log.length;
      await calls.acceptRung(id: 'p1', from: cleo, video: false, justNow: false);
      expect(calls.current, isNull);
      expect(s.nav.log, hasLength(pages));
      // ...and one that still rings is answered
      s.server
        ..on('/chat-api/call-get', (_) => got('ringing'))
        ..on('/chat-api/call-answer', (_) => {'iceServers': []});
      await calls.acceptRung(id: 'p2', from: cleo, video: false, justNow: false);
      expect(s.nav.log.last, contains('/call-view'));
      expect(s.server.paths, contains('/chat-api/call-answer'));
      await calls.hangUp();
    });
  });

  test('hung up on the phone\'s call screen during the call: the call ends here and on the server', () async {
    final s = await signedIn();
    s.server
      ..on('/chat-api/call-get', (_) => got('ringing'))
      ..on('/chat-api/call-answer', (_) => {'iceServers': []});
    late FakeEngine e;
    final calls = CallService(engine: () => e = FakeEngine())..attach();
    await calls.acceptRung(id: 'p1', from: cleo, video: false);
    e.onLink!(OcCallLink.connected);
    expect(calls.current!.phase, OcCallPhase.active);
    await calls.endedOnPhone('p1');
    expect(calls.current!.phase, OcCallPhase.ended);
    expect(s.server.calls.firstWhere((c) => c.$1 == '/chat-api/call-end').$2['reason'], 'hangup');
  });

  test('the ring id: a call id makes the same UUID every time, and the ring carries the call back', () {
    expect(OcRing.uuidOf('64b7f0c2a1d3e4f5a6b7c8d9'), '64b7f0c2-a1d3-e4f5-a6b7-c8d900000000');
    expect(OcRing.uuidOf('64b7f0c2a1d3e4f5a6b7c8d9'), OcRing.uuidOf('64b7f0c2a1d3e4f5a6b7c8d9'));
    final call = OcRing.callOf({'callId': 'p1', 'from': cleo, 'name': 'Cleo', 'video': true});
    expect(call?.id, 'p1');
    expect(call?.video, isTrue);
    expect(OcRing.callOf({'from': cleo}), isNull);
  });
}

/// "Ringing" is what their phone says, never a guess.
void ringing() {
  test('it rang there before the server had answered me: "Ringing" all the same', () async {
    final s = await signedIn();
    s.server.on('/chat-api/call-start', (_) {
      s.live.emit({'type': 'callState', 'id': 'r1', 'state': 'ringing'});
      return {'id': 'r1', 'status': 'ringing', 'iceServers': []};
    });
    final calls = CallService(engine: FakeEngine.new)..attach();
    final starting = calls.start(ben);
    await starting;
    await pumpEventQueue();
    expect(calls.current!.phase, OcCallPhase.ringing);
    await calls.hangUp();
    await Future<void>.delayed(const Duration(milliseconds: 1300));
  });
}

/// The ringtone while a call rings here, the ringback tone while mine rings there, silence once answered or over.
void tones() {
  test('tones: ringback while their phone rings, silence when they answer; ringtone for a call here, silence when I answer', () async {
    final s = await signedIn();
    s.server
      ..on('/chat-api/call-start', (_) => {'id': 't1', 'status': 'ringing', 'iceServers': []})
      ..on('/chat-api/call-get', (_) => {
            'call': {'id': 't2', 'with': cleo, 'out': false, 'kind': 'voice', 'status': 'ringing', 'at': 1, 'duration': 0},
            'sdp': 'v=0 their offer',
            'candidates': <Object?>[],
            'iceServers': <Object?>[],
            'profiles': <String, Object?>{},
          })
      ..on('/chat-api/call-answer', (_) => {'iceServers': []});
    final sound = SilentCallTones();
    final calls = CallService(engine: FakeEngine.new, tones: sound)..attach();

    await calls.start(ben);
    expect(sound.now, OcTone.none, reason: 'nothing rings there yet');
    s.live.emit({'type': 'callState', 'id': 't1', 'state': 'ringing'});
    await pumpEventQueue();
    expect(sound.now, OcTone.ringback);
    s.live.emit({'type': 'callAnswer', 'id': 't1', 'sdp': 'v=0 their answer'});
    await pumpEventQueue();
    expect(sound.now, OcTone.none, reason: 'answered: the tone stops');
    await calls.hangUp();
    await Future<void>.delayed(const Duration(milliseconds: 1300));

    s.live.emit({'type': 'call', 'id': 't2', 'from': cleo, 'kind': 'voice', 'sdp': 'v=0 their offer', 'at': 1});
    await pumpEventQueue();
    expect(sound.now, OcTone.ringtone);
    await calls.accept();
    expect(sound.now, OcTone.none);
    await calls.hangUp();

    // rung on the phone's own screen (it plays its own ringtone): none from the app, until the app takes the ring
    await Future<void>.delayed(const Duration(milliseconds: 1300));
    await calls.rungFromPush(id: 't2', from: cleo, video: false);
    expect(sound.now, OcTone.none);
    calls.ringHere();
    expect(sound.now, OcTone.ringtone);
    await calls.decline();
    expect(sound.now, OcTone.none);
  });
}

void newCall() {
  test('New call: my contacts by name, found by typing; a button starts a voice or video call', () async {
    final s = await signedIn();
    s.server.on('/chat-api/call-start', (_) => {'id': 'k9', 'status': 'ringing', 'iceServers': []});
    locator.unregister<CallService>();
    late FakeEngine e;
    locator.registerSingleton<CallService>(CallService(engine: () => e = FakeEngine())..attach());

    ChatListViewModel().newCall();
    expect(s.nav.last, 'push ${Routes.newCallView}');

    final m = NewCallViewModel();
    expect(m.hasContacts, isTrue);
    expect(m.people, [ben]);
    m.query.text = 'cleo';
    expect(m.people, isEmpty);
    m.query.text = 'BEN t';
    expect(m.people, [ben]);

    m.video(ben);
    await pumpEventQueue();
    final start = s.server.calls.firstWhere((c) => c.$1 == '/chat-api/call-start').$2;
    expect(start['to'], ben);
    expect(start['kind'], 'video');
    expect(e.video, isTrue);
    await locator<CallService>().hangUp();
  });

  testWidgets('New call builds: a row per contact with its two buttons, or the empty text', (tester) async {
    await tester.runAsync(signedIn);
    await tester.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.fromId(ocDefaultStyle)), home: const NewCallView()));
    await tester.pump();
    expect(find.byKey(const Key('new-call-voice-$ben')), findsOneWidget);
    expect(find.byKey(const Key('new-call-video-$ben')), findsOneWidget);
    expect(find.text('Ben Test'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'zz');
    await tester.pump();
    expect(find.byKey(const Key('new-call-voice-$ben')), findsNothing);
    expect(find.text(locator<ConfigService>().t('people.noResults')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('New chat: the floating button of each tab, my contacts by name or @username, a tap opens our chat', () async {
    final s = await signedIn();
    final home = ChatListViewModel();
    String? label(OcHomeTab tab) {
      home.dock(home.homeTabs.indexOf(tab));
      return home.fab?.label;
    }

    expect(label(OcHomeTab.chats), locator<ConfigService>().t('chat.newChat'));
    expect(label(OcHomeTab.calls), locator<ConfigService>().t('calls.new'));
    expect(label(OcHomeTab.updates), locator<ConfigService>().t('stories.add'));
    home.dock(home.homeTabs.indexOf(OcHomeTab.chats));
    home.fab!.onTap();
    expect(s.nav.last, 'push ${Routes.newChatView}');

    locator<ChatService>().profiles[ben] = ApiProfile.fromJson({...locator<ChatService>().profiles[ben]!.toJson(), 'username': 'benny'});
    final m = NewChatViewModel();
    expect(m.people, [ben]);
    expect(m.handle(ben), '@benny');
    m.query.text = '@benn';
    expect(m.people, [ben], reason: 'found by @username');
    m.query.text = 'cleo';
    expect(m.people, isEmpty);
    m.open(ben);
    expect(s.nav.last, contains(Routes.conversationView));
    m.query.text = 'zara';
    m.findPeople();
    expect(s.nav.last, contains(Routes.searchView));
  });

  testWidgets('the search page opened from New chat starts on People with what was typed', (tester) async {
    await tester.runAsync(signedIn);
    final m = SearchViewModel(people: true, text: 'zara');
    expect(m.query.text, 'zara');
    expect(m.filter, m.canFindPeople ? OcSearchFilter.people : OcSearchFilter.everything);
    m.dispose();
  });

  test('new people are looked up by @username only; a name finds only my chats and says how', () async {
    final s = await signedIn();
    s.server.on('/chat-api/people', (b) => {'people': <Object?>[], 'profiles': <String, Object?>{}});
    final m = SearchViewModel(people: true);
    if (!m.canFindPeople) return;   // (the fixture's role can't start private chats)
    m.query.text = 'Ben Test';
    m.changed(m.query.text);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(m.byName, isTrue);
    expect(s.server.paths, isNot(contains('/chat-api/people')), reason: 'a name is not sent to the server');
    m.query.text = '@benny';
    m.changed(m.query.text);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(m.byName, isFalse);
    expect(s.server.calls.lastWhere((c) => c.$1 == '/chat-api/people').$2['q'], '@benny');
    m.dispose();
  });
}


/// Calls as lines in the private chat: how each one is worded, a tap calls back the same way, the menu only removes it.
void callLines() {
  test('call lines in the chat: "Voice call · 3:12", "Missed video call · Tap to call back", "No answer"; the list says it too', () async {
    final s = await signedIn();
    const ana = '6b1e9be452f3730f6bbe9be4', stored = 'pm:${ana}_$ben';
    String t(String k) => locator<ConfigService>().t(k);
    var n = 0;
    Map<String, Object?> line(String by, String kind, String status, [int? dur]) => {
          'id': '6b1e9c1c968bc6553d75${(n++).toString().padLeft(4, '0')}', 'by': by, 'text': '', 'ts': 1797169000000 + n * 1000, 'room': stored,
          'reply': null, 'reactions': <String, Object?>{}, 'call': {'id': 'c$n', 'kind': kind, 'status': status, 'duration': ?dur},
        };
    for (final m in [line(ana, 'voice', 'ended', 192), line(ben, 'video', 'missed'), line(ana, 'voice', 'missed'), line(ben, 'voice', 'declined')]) {
      s.live.emit({'type': 'msg', 'm': m});
    }
    await settled();
    final m = ConversationViewModel(roomId: 'pm:$ben');
    final calls = locator<ChatService>().messages('pm:$ben').where((x) => x.call != null).toList();
    expect(calls, hasLength(4));
    expect([for (final c in calls) (m.callTitle(c), m.callDetail(c), m.callMissed(c))], [
      (t('calls.voiceCall'), '3:12', false),
      (t('calls.push.missedVideo'), t('calls.tapToCallBack'), true),
      (t('calls.voiceCall'), t('calls.noAnswer'), false),
      (t('calls.voiceCall'), t('calls.youDeclined'), false),
    ]);
    expect(m.actions(calls.first).map((a) => a.id), ['hide'], reason: 'nothing to reply to, copy or forward');
    expect(locator<ChatService>().messagePreview(calls[1]), t('calls.push.missedVideo'));
    expect(locator<ChatService>().messagePreview(calls[0]), '${t('calls.voiceCall')} · 3:12');

    // a tap on the missed video call calls back by video
    s.server.on('/chat-api/call-start', (_) => {'id': 'k3', 'status': 'ringing', 'iceServers': []});
    late FakeEngine e;
    locator.unregister<CallService>();
    locator.registerSingleton<CallService>(CallService(engine: () => e = FakeEngine())..attach());
    m.callBack(calls[1]);
    await pumpEventQueue();
    expect(e.video, isTrue);
    final start = s.server.calls.lastWhere((c) => c.$1 == '/chat-api/call-start').$2;
    expect((start['to'], start['kind']), (ben, 'video'));
    await locator<CallService>().hangUp();
    m.dispose();
  });
}

/// The call screen while a screen is shared: mine (a clear card and Stop sharing), theirs (the whole middle, nothing
/// over it, my Share off meanwhile).
void sharingScreens() {
  testWidgets('sharing: my card with Stop sharing; their screen in the middle and my Share button off', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late CallService calls;
    late FakeEngine e;
    await tester.runAsync(() async {
      final s = await signedIn();
      s.server
        ..on('/chat-api/call-start', (_) => {'id': 'k1', 'status': 'ringing', 'iceServers': []})
        ..on('/chat-api/call-update', (_) => {});
      calls = CallService(engine: () => e = _PictureEngine())..attach();
      locator.unregister<CallService>();
      locator.registerSingleton<CallService>(calls);
      await calls.start(ben, video: true);
      s.live.emit({'type': 'callAnswer', 'id': 'k1', 'sdp': 'v=0 their answer'});
      await pumpEventQueue();
      e.onLink!(OcCallLink.connected);
      await pumpEventQueue();
      await calls.toggleShare();
    });
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
      child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const CallView()),
    ));
    await tester.pump();
    expect(find.byKey(const Key('call-sharing')), findsOneWidget);
    await tester.tap(find.byKey(const Key('call-share-stop')));
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
    expect(calls.current!.sharing, isFalse);
    expect(find.byKey(const Key('call-sharing')), findsNothing);

    // they share: their screen gets the middle; my Share can't start a second one
    e.onNote!({'share': true});
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
    expect(find.byKey(const Key('call-their-screen')), findsOneWidget);
    expect(find.byKey(const Key('call-they-share')), findsOneWidget);
    await tester.tap(find.byKey(const Key('call-share')));
    await tester.runAsync(pumpEventQueue);
    expect(calls.current!.sharing, isFalse);
    expect(tester.takeException(), isNull);
    await tester.runAsync(calls.hangUp);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

/// a fake engine with pictures (their video and mine)
class _PictureEngine extends FakeEngine {
  @override
  bool get remoteHasVideo => true;
  @override
  Widget remoteView({bool whole = false}) => const ColoredBox(color: Color(0xFF223344));
  @override
  Widget localView() => const ColoredBox(color: Color(0xFF445566));
}
