import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/call_engine.dart';
import 'package:talkbie/services/call_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/data_service.dart';
import 'package:talkbie/services/group_call_engine.dart';
import 'package:talkbie/services/group_call_service.dart';
import 'package:talkbie/services/permission_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_viewmodel.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/views/group_call/group_call_view.dart';

import 'package:talkbie/services/oc_ring.dart';
import 'package:talkbie/utils/patient.dart';
import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2', cleo = '6b1e9be452f3730f6bbe9c00';

/// (an id that sorts before mine)
const abel = '5b1e9be452f3730f6bbe9c00';
const gid = '6c1e9be452f3730f6bbe9d00', room = 'g:$gid', call = '7c1e9be452f3730f6bbe9e00';

Map<String, Object?> person(String uid, {String? sid, bool cam = false, bool mic = true}) => {'uid': uid, 'sid': sid ?? 's-$uid', 'cam': cam, 'mic': mic};
Map<String, Object?> state(List<Map<String, Object?>> people, {String kind = 'voice', String status = 'live', String by = ben}) =>
    {'id': call, 'room': room, 'kind': kind, 'by': by, 'at': DateTime.now().millisecondsSinceEpoch, 'status': status, 'people': people, if (people.length > 1) 'since': DateTime.now().millisecondsSinceEpoch - 65000};
Map<String, Object?> entry(List<Map<String, Object?>> people, {String sid = 's-$ana', String kind = 'voice', String by = ben}) => {'call': state(people, kind: kind, by: by), 'sid': sid, 'iceServers': [], 'profiles': <String, Object?>{}};

/// The media without phones: records which links were asked for.
class FakeGroupEngine extends OcGroupEngine {
  final log = <String>[];
  bool closed = false, muted = false, camera = false;
  Map<String, OcCallQuality> now = {};

  @override
  Future<void> open({required List<ApiIceServer> ice, required bool video}) async => camera = video;
  @override
  Future<String> offer(String uid) async {
    log.add('offer $uid');
    return 'v=0 offer';
  }

  @override
  Future<String> answer(String uid, String offer) async {
    log.add('answer $uid');
    return 'v=0 answer';
  }

  @override
  Future<void> accept(String uid, String answer) async => log.add('accept $uid');
  @override
  Future<void> addCandidates(String uid, List<ApiIceCandidate> candidates) async => log.add('candidates $uid ${candidates.length}');
  @override
  Future<void> drop(String uid) async => log.add('drop $uid');
  @override
  void setMuted(bool muted) => this.muted = muted;
  @override
  Future<void> setCamera(bool on) async => camera = on;
  @override
  Future<void> flip() async {}
  @override
  Future<void> setSpeaker(bool on) async {}
  @override
  Future<Map<String, OcCallQuality>> quality() async => now;
  @override
  Widget? view(String uid) => ColoredBox(key: Key('picture-$uid'), color: Colors.teal);
  @override
  Widget? localView() => const ColoredBox(key: Key('picture-me'), color: Colors.brown);
  @override
  Future<void> close() async => closed = true;
}

typedef Phone = ({FakeServer server, FakeLive live, FakeNavigation nav, GroupCallService calls, List<FakeGroupEngine> engines});

Future<Phone> phone({Map<String, Object?>? on, bool canPost = true, String kind = 'group', int members = 4, bool attach = true}) async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  final engines = <FakeGroupEngine>[];
  locator.unregister<GroupCallService>();
  final calls = GroupCallService(engine: () {
    engines.add(FakeGroupEngine());
    return engines.last;
  });
  locator.registerSingleton<GroupCallService>(calls);
  s.server
    ..on('/chat-api/calls', (_) => {'calls': [], 'groups': [], 'more': false, 'profiles': <String, Object?>{}})
    ..on('/chat-api/gcall-start', (_) => entry([person(ana)]))
    ..on('/chat-api/gcall-join', (_) => entry([person(ben), person(cleo), person(ana)]))
    ..on('/chat-api/gcall-signal', (_) => {'sent': true})
    ..on('/chat-api/gcall-leave', (_) => {})
    ..on('/chat-api/gcall-beat', (_) => {'gone': false})
    ..on('/chat-api/gcall-set', (b) => {'call': state([person(ben), person(cleo), person(ana, cam: b['cam'] == true, mic: b['mic'] != false)])});
  locator<ChatService>().attach();
  if (attach) locator<CallService>().attach();
  final hello = fixture('hello_member.json')
    ..['groups'] = [
      {
        'id': gid, 'name': 'Away Days', 'description': '', 'rules': '', 'kind': kind, 'join': 'open', 'gradient': 'linear-gradient(135deg, #3e63dd, #8e4ec6)', 'photo': null, 'members': members, 'status': 'member',
        'canRead': true, 'canPost': canPost, 'isAdmin': false, 'isOwner': false, 'owned': true, 'media': {'view': 'members', 'save': true}, 'vis': 'public', 'preview': true, 'forward': true, 'questions': <Object?>[], 'answered': true,
      },
    ];
  (hello['profiles'] as Map<String, Object?>).addAll({cleo: {'name': 'Cleo Test', 'gradient': 'linear-gradient(135deg, #7db342, #2e7d32)'}, abel: {'name': 'Abel Test'}});
  if (on != null) hello['gcalls'] = [on];
  s.live.emit(hello);
  await pumpEventQueue();
  return (server: s.server, live: s.live, nav: s.nav, calls: calls, engines: engines);
}

String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);
List<Map<String, Object?>> sent(Phone x, String path) => [for (final c in x.server.calls) if (c.$1 == '/chat-api/$path') c.$2];
void signal(Phone x, String from, {String? sdp, String? type, String? sid, String toSid = 's-$ana', List<Object?>? candidates}) =>
    x.live.emit({'type': 'gcallSignal', 'id': call, 'from': from, 'sid': sid ?? 's-$from', 'toSid': toSid, 'sdp': ?sdp, 'sdpType': ?type, 'candidates': ?candidates});
void tell(Phone x, Map<String, Object?> c, {bool ring = false}) => x.live.emit({'type': 'gcall', 'call': c, if (ring) 'ring': true, 'profiles': <String, Object?>{}});
Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  tearDown(() {
    if (locator.isRegistered<GroupCallService>()) locator<GroupCallService>().reset();
  });

  test('going in: an offer to everybody there, their answers used, my candidates sent to the right person', () async {
    final x = await phone(on: state([person(ben), person(cleo)]));
    x.server.on('/chat-api/gcall-start', (_) => entry([person(ben), person(cleo), person(ana)]));
    await x.calls.join(room);
    await pumpEventQueue();
    final e = x.engines.single, c = x.calls.current!;
    expect(c.phase, OcGroupPhase.active);
    expect(x.nav.log.last, contains('/group-call-view'));
    expect(e.log, ['offer $ben', 'offer $cleo']);
    expect(sent(x, 'gcall-signal').map((b) => (b['to'], b['toSid'], b['sdpType'])), [(ben, 's-$ben', 'offer'), (cleo, 's-$cleo', 'offer')]);

    signal(x, ben, sdp: 'v=0 a', type: 'answer');
    await pumpEventQueue();
    expect(e.log.last, 'accept $ben');
    // (one meant for an older visit of mine is ignored)
    signal(x, cleo, sdp: 'v=0 a', type: 'answer', toSid: 'old');
    await pumpEventQueue();
    expect(e.log.last, 'accept $ben');
    e.onLink!(ben, OcCallLink.connected);
    expect(c.links[ben]!.connected, isTrue);
    expect(c.links[cleo]!.connected, isFalse);

    e.onCandidate!(cleo, const ApiIceCandidate(candidate: 'candidate:1', sdpMid: '0', sdpMLineIndex: 0));
    await wait(200);
    final last = sent(x, 'gcall-signal').last;
    expect((last['to'], (last['candidates']! as List).length), (cleo, 1));

    // leaving: the server is told, the media stops, the screen goes
    await x.calls.leave();
    expect(sent(x, 'gcall-leave').single, {'id': call, 'sid': 's-$ana'});
    expect(e.closed, isTrue);
    await wait(1100);
    expect(x.calls.current, isNull);
  });

  test('someone comes in while I am there: they offer, I answer; they leave: the link goes; back with a new visit: a new link', () async {
    final x = await phone();
    await x.calls.start(room, video: false);
    final e = x.engines.single, c = x.calls.current!;
    expect(e.log, isEmpty, reason: 'nobody there yet');
    tell(x, state([person(ana), person(ben)]));
    await pumpEventQueue();
    expect(e.log, isEmpty, reason: 'the newcomer makes the offer');
    signal(x, ben, sdp: 'v=0 o', type: 'offer', candidates: [{'candidate': 'candidate:9'}]);
    await pumpEventQueue();
    expect(e.log, ['answer $ben', 'candidates $ben 1']);
    expect(sent(x, 'gcall-signal').single['sdpType'], 'answer');
    e.onLink!(ben, OcCallLink.connected);

    tell(x, state([person(ana)]));
    await pumpEventQueue();
    expect(e.log.last, 'drop $ben');
    expect(c.links, isEmpty);

    tell(x, state([person(ana), person(ben, sid: 'again')]));
    signal(x, ben, sid: 'again', sdp: 'v=0 o', type: 'offer');
    await pumpEventQueue();
    expect(e.log.last, 'answer $ben');
    expect(c.links[ben]!.sid, 'again');
  });

  test('both offer at once: the lower id keeps its offer', () async {
    final x = await phone(on: state([person(ben), person(abel)]));
    x.server.on('/chat-api/gcall-start', (_) => entry([person(ben), person(abel), person(ana)]));
    await x.calls.join(room);
    await pumpEventQueue();
    final e = x.engines.single;
    signal(x, ben, sdp: 'v=0 o', type: 'offer');   // (his id comes after mine: mine stands)
    signal(x, abel, sdp: 'v=0 o', type: 'offer');   // (his comes first: I answer his)
    await pumpEventQueue();
    expect(e.log, ['offer $ben', 'offer $abel', 'answer $abel']);
  });

  test('an offer nobody answers goes out again; a link that fails is made again by the same side', () async {
    final x = await phone(on: state([person(ben)]));
    x.calls.times
      ..answerWithin = const Duration(milliseconds: 60)
      ..dropAfter = const Duration(milliseconds: 40)
      ..takeOver = const Duration(milliseconds: 150);
    x.server.on('/chat-api/gcall-start', (_) => entry([person(ben), person(ana)]));
    await x.calls.join(room);
    await wait(90);
    final e = x.engines.single, link = x.calls.current!.links[ben]!;
    expect(e.log.where((l) => l == 'offer $ben').length, 2);
    e.onLink!(ben, OcCallLink.connected);
    await wait(150);
    expect(e.log.where((l) => l == 'offer $ben').length, 2, reason: 'connected: no more offers');
    // a short drop that comes back by itself changes nothing
    e.onLink!(ben, OcCallLink.lost);
    e.onLink!(ben, OcCallLink.connected);
    await wait(80);
    expect(e.log.where((l) => l == 'offer $ben').length, 2);
    e.onLink!(ben, OcCallLink.failed);
    await wait(20);
    expect(e.log.where((l) => l == 'offer $ben').length, 3);
    expect(link.connected, isFalse);
    // someone who came after me but whose offer never arrives: I make it in the end
    tell(x, state([person(ben), person(ana), person(cleo)]));
    await wait(60);
    expect(e.log, isNot(contains('offer $cleo')));
    await wait(150);
    expect(e.log, contains('offer $cleo'));
  });

  test('another network: every link is made again from here', () async {
    final x = await phone(on: state([person(ben)]));
    x.server.on('/chat-api/gcall-start', (_) => entry([person(ben), person(ana)]));
    await x.calls.join(room);
    x.engines.single.onLink!(ben, OcCallLink.connected);
    locator<DataService>()
      ..seen([ConnectivityResult.wifi])
      ..seen([ConnectivityResult.mobile]);
    await pumpEventQueue();
    await wait(700);
    expect(x.engines.single.log.where((l) => l == 'offer $ben').length, 2);
  });

  test('it rings here: joining goes in, declining only stops my phone; a second ring while in a call is left alone', () async {
    final x = await phone();
    tell(x, state([person(ben)]), ring: true);
    await pumpEventQueue();
    expect(x.calls.current!.phase, OcGroupPhase.ringing);
    expect(x.nav.log.last, contains('/group-call-view'));
    expect(locator<CallService>().busy, isTrue, reason: 'someone calling me now hears busy');
    x.calls.decline();
    expect(x.calls.current, isNull);
    expect(sent(x, 'gcall-leave'), isEmpty);
    expect(x.calls.on[room], isNotNull, reason: 'it goes on for the others: the chat offers Join');

    tell(x, state([person(ben)]), ring: true);
    await pumpEventQueue();
    await x.calls.accept();
    expect(sent(x, 'gcall-join').single, containsPair('id', call));
    expect(x.calls.current!.phase, OcGroupPhase.active);
    final before = x.calls.current;
    tell(x, {...state([person(cleo)]), 'id': '7c1e9be452f3730f6bbe9eff', 'room': 'g:other'}, ring: true);
    await pumpEventQueue();
    expect(x.calls.current, same(before));
  });

  test('the ring stops when the call ends, and by itself after a while', () async {
    final x = await phone();
    x.calls.times.ringFor = const Duration(milliseconds: 80);
    tell(x, state([person(ben)]), ring: true);
    await pumpEventQueue();
    tell(x, state([], status: 'ended'));
    await pumpEventQueue();
    expect(x.calls.current, isNull);
    expect(x.calls.on, isEmpty);
    tell(x, state([person(ben)]), ring: true);
    await wait(120);
    expect(x.calls.current, isNull);
    expect(x.calls.on, hasLength(1));
  });

  test('rung by a push on the phone\'s own screen: accepted there, it goes in; over already: nothing', () async {
    final x = await phone();
    x.server.on('/chat-api/gcall-get', (_) => {'call': state([person(ben)]), 'profiles': <String, Object?>{}});
    final calls = locator<CallService>();
    expect(await calls.rungFromPush(id: call, from: room, video: false), isTrue);
    expect(x.calls.current!.system, isTrue);
    await calls.acceptRung(id: call, from: room, video: false);
    expect(x.calls.current!.phase, OcGroupPhase.active);
    await calls.endedOnPhone(call);
    expect(x.calls.current!.phase, OcGroupPhase.ended);
    await wait(1100);

    x.server.on('/chat-api/gcall-get', (_) => {'call': state([], status: 'ended'), 'profiles': <String, Object?>{}});
    expect(await calls.rungFromPush(id: call, from: room, video: false), isFalse);
    expect(x.calls.current, isNull);
  });

  test('a phone just woken up, no network yet: it goes on ringing; Accept goes in once the network is there', () async {
    final x = await phone();
    OcPatience.every = const Duration(milliseconds: 20);
    addTearDown(() => OcPatience.every = const Duration(milliseconds: 800));
    var tries = 0;
    Never offline(String path) => throw OcError(status: 0, message: 'offline', path: path);
    final join = x.server.handlers['/chat-api/gcall-join']!;
    var joins = 0;
    x.server
      ..on('/chat-api/gcall-get', (_) => ++tries < 4 ? offline('/chat-api/gcall-get') : {'call': state([person(ben)]), 'profiles': <String, Object?>{}})
      ..on('/chat-api/gcall-join', (b) => ++joins < 2 ? offline('/chat-api/gcall-join') : join(b));
    final calls = locator<CallService>();
    OcRing.rings(call);   // (as its ring says; earlier tests ended this call)
    expect(await calls.rungFromPush(id: call, from: room, video: false), isFalse);
    expect(OcRing.endedByUs(call), isFalse, reason: 'the ring stays');
    await calls.acceptRung(id: call, from: room, video: false);
    expect(x.calls.current!.phase, OcGroupPhase.active);
    expect(joins, 2);
  });

  test('checking in: taken out by the server → in again with a new visit; no connection for long → out, and said', () async {
    final x = await phone(on: state([person(ben)]));
    x.calls.times
      ..beatEvery = const Duration(milliseconds: 40)
      ..lostFor = const Duration(milliseconds: 100);
    x.server.on('/chat-api/gcall-start', (_) => entry([person(ben), person(ana)]));
    await x.calls.join(room);
    x.calls.toggleMute();
    var gone = true;
    x.server
      ..on('/chat-api/gcall-beat', (_) {
        final r = {'gone': gone};
        gone = false;
        return r;
      })
      ..on('/chat-api/gcall-join', (_) => entry([person(ben), person(ana, sid: 'second')], sid: 'second'));
    await wait(60);
    final c = x.calls.current!;
    expect(c.sid, 'second');
    expect(x.engines.single.log.where((l) => l == 'offer $ben').length, 2);
    expect(sent(x, 'gcall-set').last, {'id': call, 'sid': 'second', 'mic': false}, reason: 'still muted for the others');

    x.server.on('/chat-api/gcall-beat', (_) => throw const OcError(status: 0, message: 'offline', path: '/chat-api/gcall-beat'));
    await wait(60);
    expect(c.lost, isTrue);
    await wait(180);
    expect(c.phase, OcGroupPhase.ended);
    expect(x.engines.single.closed, isTrue);
    expect(sent(x, 'gcall-leave').single['stay'], isTrue, reason: 'nobody hung up: the others go on');
  });

  test('alone for long: out by itself; not while someone is there', () async {
    final x = await phone();
    x.calls.times.aloneFor = const Duration(milliseconds: 80);
    await x.calls.start(room, video: false);
    tell(x, state([person(ana), person(ben)]));
    await wait(120);
    expect(x.calls.current!.phase, OcGroupPhase.active);
    tell(x, state([person(ana)]));
    await wait(120);
    expect(x.calls.current!.phase, OcGroupPhase.ended);
    expect(sent(x, 'gcall-leave').single['stay'], isTrue);
  });

  test('I started it and hang up: over for everybody, said again while there is no network', () async {
    final until = OcPatience.every;
    OcPatience.every = const Duration(milliseconds: 20);
    addTearDown(() => OcPatience.every = until);
    final x = await phone();
    x.server.on('/chat-api/gcall-start', (_) => entry([person(ana)], by: ana));
    await x.calls.start(room, video: false);
    expect(x.calls.endsForAll, isTrue);
    var offline = 2;
    x.server.on('/chat-api/gcall-leave', (_) => offline-- > 0 ? throw const OcError(status: 0, message: 'offline', path: '/chat-api/gcall-leave') : <String, Object?>{});
    await x.calls.leave();
    await wait(120);
    expect(sent(x, 'gcall-leave'), List.filled(3, {'id': call, 'sid': 's-$ana'}), reason: 'a plain hang-up: the server ends it');
  });

  test('someone else started it: I only leave; when they end it, it is over here at once', () async {
    final x = await phone(on: state([person(ben)]));
    x.server.on('/chat-api/gcall-start', (_) => entry([person(ben), person(ana)]));
    await x.calls.join(room);
    expect(x.calls.endsForAll, isFalse);
    tell(x, state(const [], status: 'ended'));
    expect(x.calls.current!.phase, OcGroupPhase.ended);
    expect(x.engines.single.closed, isTrue);
    expect(x.calls.on, isEmpty, reason: 'no Join in the chat any more');
    expect(sent(x, 'gcall-leave'), isEmpty);
  });

  test('camera and microphone: the server is asked before my camera goes on; four on already: it stays off', () async {
    final x = await phone(on: state([person(ben), person(cleo)]));
    x.server.on('/chat-api/gcall-start', (_) => entry([person(ben), person(cleo), person(ana)]));
    await x.calls.join(room);
    final e = x.engines.single, c = x.calls.current!;
    x.calls.toggleMute();
    expect(e.muted, isTrue);
    await pumpEventQueue();
    expect(sent(x, 'gcall-set').last['mic'], false);
    await x.calls.toggleCamera();
    expect((e.camera, c.cam, c.speaker), (true, true, true));
    await x.calls.toggleCamera();
    expect((e.camera, c.cam), (false, false));
    x.server.on('/chat-api/gcall-set', (_) => throw const OcError(status: 409, message: '4 cameras are on already.', path: '/chat-api/gcall-set'));
    await x.calls.toggleCamera();
    expect((e.camera, c.cam), (false, false));
  });

  test('no microphone, a full call, left while going in: never half in', () async {
    final x = await phone(on: state([person(ben)]));
    (locator<PermissionService>() as FakePermissions).states[OcPermission.microphone] = OcPermissionState.blocked;
    await x.calls.join(room);
    expect(x.calls.current, isNull);
    expect(sent(x, 'gcall-start'), isEmpty);
    (locator<PermissionService>() as FakePermissions).states[OcPermission.microphone] = OcPermissionState.granted;

    x.server.on('/chat-api/gcall-start', (_) => throw const OcError(status: 409, message: 'This call is full: 8 people at most.', path: '/chat-api/gcall-start'));
    await x.calls.join(room);
    expect(x.calls.current!.phase, OcGroupPhase.ended);
    expect(x.engines, isEmpty, reason: 'the microphone never opened');
    await wait(1100);

    x.server.on('/chat-api/gcall-start', (_) {
      unawaited(x.calls.leave());   // (I leave before the server's answer is here)
      return entry([person(ben), person(ana)]);
    });
    await x.calls.join(room);
    await pumpEventQueue();
    expect(sent(x, 'gcall-leave').single['sid'], 's-$ana', reason: 'the server is told, or I would sit in it');
    expect(x.engines, isEmpty);
  });

  test('in the chat: call buttons for members who may write, asked first; a call that is on shows who and Join; its lines', () async {
    final x = await phone();
    final m = ConversationViewModel(roomId: room);
    expect(m.canCallGroup, isTrue);
    expect(m.canCall, isFalse);
    final asked = FakeDialogs.of();
    await m.voiceCall();
    expect(asked.shown.last, contains(t('gcall.startTitle')));
    expect(sent(x, 'gcall-start'), isEmpty, reason: 'not without a yes');
    expect(m.liveCall, isNull);
    tell(x, state([person(ben), person(cleo)]));
    await pumpEventQueue();
    expect(m.livePeople(m.liveCall!), 'Ben Test, Cleo Test');
    await m.voiceCall();
    expect(sent(x, 'gcall-start'), hasLength(1), reason: 'one is on: go into it');
    expect(m.liveCall, isNull, reason: 'I am in it');

    ApiMessage line(Map<String, Object?> note, {String by = ben}) => ApiMessage.fromJson({'id': 'n', 'room': room, 'by': by, 'text': 'x', 'ts': 1, 'reactions': <String, Object?>{}, 'note': note});
    final chat = locator<ChatService>();
    expect(chat.noteLine(line({'k': 'call', 's': 0, 'id': call, 'kind': 'voice', 'live': true})), t('gcall.started', {'name': 'Ben Test'}));
    expect(chat.noteLine(line({'k': 'call', 's': 0, 'id': call, 'kind': 'voice', 'live': true}, by: ana)), t('gcall.startedYou'));
    expect(chat.noteLine(line({'k': 'call', 's': 312, 'id': call, 'kind': 'video', 'n': 3})), 'Group video call, 5:12');
    expect(chat.noteLine(line({'k': 'call', 's': 0, 'id': call, 'kind': 'voice', 'n': 1})), 'Group voice call, nobody joined');
  });

  test('no call buttons in a channel, or in a group I only read', () async {
    await phone(kind: 'channel');
    expect(ConversationViewModel(roomId: room).canCallGroup, isFalse);
    await phone(canPost: false);
    expect(ConversationViewModel(roomId: room).canCallGroup, isFalse);
  });

  test('the Calls tab: group calls between the others, by time; a tap opens the group', () async {
    final x = await phone();
    final now = DateTime.now().millisecondsSinceEpoch;
    x.server.on('/chat-api/calls', (_) => {
          'calls': [
            {'id': 'c1', 'with': ben, 'out': true, 'kind': 'voice', 'status': 'ended', 'at': now - 1000, 'duration': 5},
            {'id': 'c2', 'with': cleo, 'out': false, 'kind': 'voice', 'status': 'missed', 'at': now - 9000, 'duration': 0},
          ],
          'groups': [
            {'id': call, 'room': room, 'kind': 'video', 'by': ben, 'at': now - 5000, 'duration': 0, 'joined': 1, 'missed': true},
          ],
          'more': false, 'profiles': <String, Object?>{},
        });
    await locator<CallService>().refresh();
    final m = ChatListViewModel();
    expect(m.callRows.map((c) => c.id), ['c1', call, 'c2']);
    expect((m.callRows[1].who.name, m.callRows[1].line, m.callRows[1].missed), ('Away Days', t('gcall.missed'), true));
    await m.openCall(m.callRows[1]);
    expect(x.nav.log.last, contains('/conversation-view'));
    // removed at once
    x.server.on('/chat-api/calls-delete', (_) => {'removed': 1});
    await locator<CallService>().remove([call]);
    expect(m.callRows.map((c) => c.id), ['c1', 'c2']);
  });

  Future<void> show(WidgetTester tester, Size size) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const GroupCallView()));
    await tester.pump();
  }

  testWidgets('the screen: Decline / Join while it rings; then a tile each, who is muted, connecting, talking; eight fit a small phone', (tester) async {
    late Phone x;
    await tester.runAsync(() async {
      x = await phone();
      tell(x, state([person(ben)], kind: 'video'), ring: true);
      await pumpEventQueue();
    });
    await show(tester, const Size(360, 640));
    expect(find.text('Away Days'), findsOneWidget);
    expect(find.text(t('gcall.rings', {'name': 'Ben Test'})), findsOneWidget);
    await tester.tap(find.byKey(const Key('gcall-accept')));
    await tester.runAsync(() => wait(50));
    await tester.pump();
    expect(find.byKey(const Key('gcall-tile-$ben')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('gcall-tile-$ben')), matching: find.text(t('calls.connecting'))), findsOneWidget);
    expect(find.text(t('gcall.you')), findsOneWidget);
    expect(find.text(t('gcall.leave')), findsOneWidget, reason: 'Ben started it: I only leave');
    // (my own picture has my initials, not those of "You")
    expect(find.text('YO'), findsNothing);

    await tester.runAsync(() async {
      x.engines.single
        ..onLink!(ben, OcCallLink.connected)
        ..onLink!(cleo, OcCallLink.connected);
      tell(x, state([person(ben, cam: true), person(cleo, mic: false), person(ana)], kind: 'video'));
      await pumpEventQueue();
    });
    await tester.pump();
    expect(find.byKey(const Key('picture-$ben')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('gcall-tile-$cleo')), matching: find.byIcon(Icons.mic_off_rounded)), findsOneWidget);
    expect(find.textContaining('1:0'), findsOneWidget, reason: 'the timer');

    // mine: the red button says what it does
    await tester.runAsync(() async {
      tell(x, state([person(ben, cam: true), person(cleo, mic: false), person(ana)], kind: 'video', by: ana));
      await pumpEventQueue();
    });
    await tester.pump();
    expect(find.text(t('gcall.endAll')), findsOneWidget);
    expect(find.text(t('gcall.leave')), findsNothing);

    // eight people on a small phone: nothing overflows
    await tester.runAsync(() async {
      tell(x, state([for (var i = 0; i < 7; i++) person('5b1e9be452f3730f6bbe9c0$i'), person(ana)]));
      await pumpEventQueue();
    });
    await tester.pump();
    expect(find.byWidgetPredicate((w) => w.key.toString().contains('gcall-tile-')), findsNWidgets(8));
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async => x.calls.reset());
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
