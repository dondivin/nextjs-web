import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/call_service.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/group_call_service.dart';
import 'package:oddsclub/services/live_service.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';

import '../helpers/oc_test_services.dart';
import '../unit/live_service_test.dart' show StreamServer;
import 'calls_test.dart' show FakeEngine, ben, cleo, signedIn, talking;
import 'group_calls_test.dart' as g;

/// Leaving the app during a call: the phone is told to keep the microphone on (Android's notice), and the stream stays
/// open until the call is over.
void main() {
  String t(String k) => locator<ConfigService>().t(k);
  const phone = MethodChannel('talkbie/call_screen');
  final asked = <Map<Object?, Object?>>[];
  setUp(() {
    asked.clear();
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(phone, (c) async {
      if (c.method == 'callNotice') asked.add(c.arguments as Map<Object?, Object?>);
      return null;
    });
  });
  tearDown(() => TestWidgetsFlutterBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(phone, null));

  Future<void> tapHangUp() async {
    await TestWidgetsFlutterBinding.instance.defaultBinaryMessenger.handlePlatformMessage(phone.name, const StandardMethodCodec().encodeMethodCall(const MethodCall('hangUp')), (_) {});
    await pumpEventQueue();
  }

  test('my call: the notice runs from the start, has a timer once we talk, and goes at the end', () async {
    final (calls, _, _, _) = await talking();
    await pumpEventQueue();
    expect(asked.first, {'on': true, 'name': locator<ChatService>().nameOf(ben), 'text': t('calls.calling'), 'channel': t('gcall.on'), 'since': 0});
    expect(asked.last['text'], t('gcall.on'));
    expect(asked.last['since'], calls.current!.startedAt!.millisecondsSinceEpoch);
    final before = asked.length;
    calls.toggleMute();
    await pumpEventQueue();
    expect(asked, hasLength(before), reason: 'nothing new to say');
    await calls.hangUp();
    expect(asked.last, {'on': false});
  });

  test('Hang up on the notice ends the call, and the other phone is told', () async {
    final (calls, _, server, _) = await talking();
    await tapHangUp();
    expect(calls.current?.phase ?? OcCallPhase.ended, OcCallPhase.ended);
    expect(server.paths, contains('/chat-api/call-end'));
    expect(asked.last, {'on': false});
  });

  test('a call that only rings here has no such notice (the microphone is off); answered, it has', () async {
    final s = await signedIn();
    s.server
      ..on('/chat-api/call-get', (_) => {
            'call': {'id': 'k5', 'with': cleo, 'out': false, 'kind': 'voice', 'status': 'ringing', 'at': 1, 'duration': 0},
            'sdp': 'o',
            'iceServers': [],
            'profiles': <String, Object?>{},
          })
      ..on('/chat-api/call-answer', (_) => {'iceServers': []});
    final calls = CallService(engine: FakeEngine.new)..attach();
    s.live.emit({'type': 'call', 'id': 'k5', 'from': cleo, 'kind': 'voice', 'sdp': 'o', 'at': 1});
    await pumpEventQueue();
    expect(asked, isEmpty);
    await calls.accept();
    expect(asked.last['on'], isTrue);
    await calls.hangUp();
    expect(asked.last, {'on': false});
  });

  test('a group call: the group on the notice; Hang up there leaves, the call goes on for the others', () async {
    final x = await g.phone();
    await x.calls.start(g.room, video: false);
    g.tell(x, g.state([g.person(g.ana), g.person(g.ben)]));
    await pumpEventQueue();
    expect(asked.last['on'], isTrue);
    expect(asked.last['text'], t('gcall.on'));
    expect(asked.last['name'], 'Away Days');
    await tapHangUp();
    expect(x.server.paths, contains('/chat-api/gcall-leave'));
    expect(locator<GroupCallService>().busy, isFalse);
    expect(asked.last, {'on': false});
  });

  group('the stream', () {
    late StreamServer srv;
    late LiveService live;
    late FakeServer server;
    Future<void> open() async {
      final s = await setUpServices();
      server = s.server..on('/chat-api/presence', (_) => {'ok': true});
      srv = StreamServer();
      live = LiveService(client: srv.client)..start();
      addTearDown(() {
        live.stop();
        WidgetsBinding.instance.removeObserver(live);
      });
      await pumpEventQueue();
      srv.send(0, fixture('hello_member.json'));
      await pumpEventQueue();
      await live.setRoom('lounge');
    }

    Future<void> leave() async {
      live
        ..didChangeAppLifecycleState(AppLifecycleState.inactive)
        ..didChangeAppLifecycleState(AppLifecycleState.hidden)
        ..didChangeAppLifecycleState(AppLifecycleState.paused);
      await pumpEventQueue();
    }

    Object? told() => server.calls.lastWhere((c) => c.$1 == '/chat-api/presence').$2['room'];

    test('no call: it closes when I leave, and my open chat is still known when I am back', () async {
      await open();
      await leave();
      expect(told(), isNull);
      expect(live.state, OcLiveState.idle);
      live.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await pumpEventQueue();
      expect(srv.opened, hasLength(2));
      srv.send(1, fixture('hello_member.json'));
      await pumpEventQueue();
      expect(told(), 'lounge');
    });

    test('in a call: it stays open, their hang-up comes through, and no chat counts as open', () async {
      await open();
      live.hold(true);
      await leave();
      expect(live.state, OcLiveState.live);
      expect(told(), isNull);
      expect(live.onScreen, isFalse);
      final heard = <ApiStreamEvent>[];
      final sub = live.events.listen(heard.add);
      srv.opened[0].add(utf8.encode('data: ${jsonEncode({'type': 'callEnd', 'id': 'k9', 'status': 'ended', 'duration': 12})}\n\n'));
      await pumpEventQueue();
      expect(heard.single, isA<ApiCallEndEvent>());
      unawaited(sub.cancel());
      // back in the app: the same stream, the open chat told again
      live.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await pumpEventQueue();
      expect(srv.opened, hasLength(1));
      expect(told(), 'lounge');
    });

    test('the call ends while I am away: the stream closes then', () async {
      await open();
      live.hold(true);
      await leave();
      live.hold(false);
      expect(live.state, OcLiveState.idle);
    });

    test('back at once: the stream that was about to close stays', () async {
      await open();
      live
        ..didChangeAppLifecycleState(AppLifecycleState.paused)
        ..didChangeAppLifecycleState(AppLifecycleState.resumed);
      await pumpEventQueue();
      expect(live.state, OcLiveState.live);
    });
  });

  test('a message in the open chat while I am in another app is not read until I am back', () async {
    final s = await signedIn();
    s.server.on('/chat-api/receipt', (_) => {'ok': true});
    final m = ConversationViewModel(roomId: 'lounge');
    await m.open();
    await pumpEventQueue();
    int reads() => s.server.calls.where((c) => c.$1 == '/chat-api/receipt').length;
    final before = reads();
    s.live.didChangeAppLifecycleState(AppLifecycleState.paused);
    s.live.emit({'type': 'msg', 'm': {'id': '6b1e9c1c968bc6553d7417aa', 'by': cleo, 'text': 'Kick-off!', 'ts': DateTime.now().millisecondsSinceEpoch, 'room': 'lounge', 'reply': null, 'reactions': <String, Object?>{}}});
    await pumpEventQueue();
    expect(locator<ChatService>().messages('lounge').any((x) => x.text == 'Kick-off!'), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 900));   // (receipts go out together, 0.8 s later)
    expect(reads(), before);
    expect(locator<ChatService>().unread('lounge'), 1);
    s.live.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(locator<ChatService>().unread('lounge'), 0);
    m.dispose();
  });
}
