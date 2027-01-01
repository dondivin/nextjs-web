// Calls that ring when the app is closed: an iPhone registers with Apple's own token (no Firebase), a server that starts
// to send phone pushes is noticed, and Decline reaches the server when only the ring runs.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/call_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/notice_service.dart';
import 'package:talkbie/constants/oc_env.dart';
import 'package:talkbie/services/oc_ring.dart';
import 'package:talkbie/services/push_service.dart';
import 'package:talkbie/services/session_service.dart';

import '../helpers/oc_test_services.dart';
import 'calls_test.dart' show FakeEngine;

const ben = '64b7f0c2a1d3e4f5a6b7c8d9', apple = 'ab12cd34ab12cd34ab12cd34ab12cd34ab12cd34ab12cd34ab12cd34ab12cd34';

class _Phone extends NoticeService {
  String? token = apple;
  @override
  Future<Object?> tell(String method, [Map<String, Object?>? args]) async => method == 'token' ? token : null;
}

Map<String, Object?> sends(List<String> native) => {...fixture('config_en.json'), 'push': {'web': null, 'native': native}};

CallEvent declined(String from) => CallEventActionCallDecline(CallKitParams(id: OcRing.uuidOf('p1'), extra: {'callId': 'p1', 'from': from, 'name': 'Ben', 'video': false}));

void main() {
  late _Phone phone;
  Future<FakeServer> iphone(List<String> native) async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana'});
    s.server
      ..on('/chat-api/config', (_) => sends(native))
      ..on('/chat-api/push-subscribe', (_) => {'ok': true})
      ..on('/chat-api/push-unsubscribe', (_) => {'ok': true});
    locator.unregister<NoticeService>();
    locator.registerSingleton<NoticeService>(phone = _Phone());
    await locator<ConfigService>().load();
    await locator<SessionService>().restore();
    PushService.enabled = PushService.iphone = true;
    addTearDown(() => PushService.enabled = PushService.iphone = false);
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('flutter_callkit_incoming'), (c) async => c.method == 'getDevicePushTokenVoIP' ? 'cafe' * 16 : c.method == 'activeCalls' ? [] : null);
    m.setMockMethodCallHandler(const MethodChannel('flutter_callkit_incoming_events'), (_) async => null);
    return s.server;
  }

  List<Map<String, Object?>> told(FakeServer s) => [for (final c in s.calls) if (c.$1 == '/chat-api/push-subscribe') c.$2];

  test('an iPhone gives the server Apple’s token and its call token, with no Firebase', () async {
    final s = await iphone(['apns', 'fcm']);
    await locator<PushService>().attach();
    await pumpEventQueue();
    final n = told(s).single['native'] as Map;
    expect((n['kind'], n['token'], n['platform'], n['voip']), ('apns', apple, 'ios', 'cafe' * 16));
    await locator<PushService>().off();
    expect(s.paths, contains('/chat-api/push-unsubscribe'));
  });

  test('a server that sends no phone push gets nothing; once it does, the phone registers without a new start', () async {
    final s = await iphone([]);
    await locator<PushService>().attach();
    await pumpEventQueue();
    expect(told(s), isEmpty);
    s.on('/chat-api/config', (_) => sends(['apns']));
    await locator<ConfigService>().load();
    await pumpEventQueue();
    expect(told(s), isNotEmpty);
    await locator<PushService>().off();
  });

  test('Apple gives no token: nothing is sent', () async {
    final s = await iphone(['apns']);
    phone.token = null;
    await locator<PushService>().attach();
    await pumpEventQueue();
    expect(told(s), isEmpty);
    await locator<PushService>().off();
  });

  group('what the phone says about its ring', () {
    const ring = {'callId': 'p1', 'from': ben, 'name': 'Ben', 'video': false};
    /// the ringing plugin, as it is: asked to end a ring, it says so as if the person had done it
    Future<(FakeServer, CallService, Future<void> Function(String), Future<void> Function(AppLifecycleState))> ringing() async {
      final s = await iphone([]);
      locator.unregister<CallService>();
      final calls = CallService(engine: FakeEngine.new)..attach();
      locator.registerSingleton<CallService>(calls);
      s
        ..on('/chat-api/calls', (_) => {'calls': [], 'more': false, 'profiles': <String, Object?>{}})
        ..on('/chat-api/call-ring', (_) => {})
        ..on('/chat-api/call-ice', (_) => {})
        ..on('/chat-api/call-end', (_) => {'status': 'ended', 'duration': 0})
        ..on('/chat-api/call-answer', (_) => {'iceServers': []})
        ..on('/chat-api/call-get', (_) => {
              'call': {'id': 'p1', 'with': ben, 'out': false, 'kind': 'voice', 'status': 'ringing', 'at': 1, 'duration': 0},
              'sdp': 'v=0 their offer', 'candidates': <Object?>[], 'iceServers': <Object?>[], 'profiles': <String, Object?>{},
            });
      final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var accepted = false;
      Future<void> says(String what) async {
        if (what == 'ACCEPT') accepted = true;
        await m.handlePlatformMessage('flutter_callkit_incoming_events',
            const StandardMethodCodec().encodeSuccessEnvelope({'event': 'com.hiennv.flutter_callkit_incoming.ACTION_CALL_$what', 'body': {'id': OcRing.uuidOf('p1'), 'extra': ring}}), (_) {});
      }

      m.setMockMethodCallHandler(const MethodChannel('flutter_callkit_incoming'), (c) async {
        if (c.method == 'endCall') unawaited(Future(() => says(accepted ? 'ENDED' : 'DECLINE')));
        return c.method == 'activeCalls' ? [] : null;
      });
      await locator<PushService>().attach();
      await pumpEventQueue();
      addTearDown(() async {
        await calls.hangUp();
        await locator<PushService>().off();
      });
      return (s, calls, says, (AppLifecycleState st) async => locator<PushService>().didChangeAppLifecycleState(st));
    }

    test('Accept while the app was in the background: the call goes on when the app comes to the front', () async {
      final (s, calls, says, state) = await ringing();
      await state(AppLifecycleState.paused);
      // (the ring, Accept, and the app in front, all before the server has answered the first question)
      final net = Completer<void>();
      s.slow = net.future;
      await says('INCOMING');
      await pumpEventQueue();
      await says('ACCEPT');
      await state(AppLifecycleState.resumed);
      await pumpEventQueue();
      net.complete();
      await pumpEventQueue();
      expect(calls.current?.phase, OcCallPhase.connecting);
      expect(s.paths.where((p) => p == '/chat-api/call-answer'), hasLength(1));
      expect(s.paths, isNot(contains('/chat-api/call-end')));
    });

    test('the app is in front: its own page rings instead, and the phone taking its ring away declines nothing', () async {
      final (s, calls, says, _) = await ringing();
      await says('INCOMING');
      await pumpEventQueue();
      expect(calls.current?.phase, OcCallPhase.incoming);
      expect(calls.current!.system, isFalse);
      expect(s.paths, isNot(contains('/chat-api/call-end')));
    });

    test('Decline and Hang up by the person still count', () async {
      final (s, calls, says, state) = await ringing();
      await state(AppLifecycleState.paused);
      await OcRing.end('p1');   // (its last ring was taken away; now it rings again)
      await pumpEventQueue();
      await says('INCOMING');
      await pumpEventQueue();
      await says('DECLINE');
      await pumpEventQueue();
      expect(calls.current!.phase, OcCallPhase.ended);
      expect(s.calls.lastWhere((c) => c.$1 == '/chat-api/call-end').$2['reason'], 'decline');
    });
  });

  test('there is only ever one TalkBie: a second screen would be a second app, and both would answer the call', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final main = RegExp(r'<activity\s+android:name="\.MainActivity"[^>]*>').firstMatch(manifest)![0]!;
    expect(main, contains('android:launchMode="singleTask"'));
  });

  test('a call push rings with who calls and their picture (Google keeps the name `from` for itself: `caller`)', () async {
    final shown = <Map<Object?, Object?>>[];
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('flutter_callkit_incoming'), (c) async {
      if (c.method == 'showCallkitIncoming') shown.add(c.arguments as Map);
      return null;
    });
    const push = {'kind': 'call', 'id': 'p1', 'name': 'Ben', 'video': '1', 'pic': 'https://api.example.com/ben.jpg'};
    await OcRing.fromPush({...push, 'caller': ben});
    await OcRing.fromPush({...push, 'from': ben});   // (Apple's)
    expect(shown, hasLength(2));
    for (final x in shown) {
      expect(OcRing.callOf(x['extra'] as Map), (id: 'p1', from: ben, name: 'Ben', video: true));
      expect(x['avatar'], 'https://api.example.com/ben.jpg');
    }
    // what the phone draws itself: the initials on their colours without a photo, and what kind of call it is
    await OcRing.fromPush({...push, 'caller': ben, 'pic': '/api/media/file/ben.webp', 'tint': 'linear-gradient(135deg, #2F6FE0, #7A5AF8)', 'body': 'Incoming video call'});
    expect(shown.last['extra'], containsPair('tint', 'linear-gradient(135deg, #2F6FE0, #7A5AF8)'));
    expect(shown.last['extra'], containsPair('said', 'Incoming video call'));
    expect(shown.last['avatar'], '${OcEnv.apiBase}/api/media/file/ben.webp', reason: 'on the app\u2019s own server when it names none');
  });

  test('the page of a ringing call is ours, with every part the ringing plugin looks for', () {
    const res = 'android/app/src/main/res';
    for (final d in ['layout', 'layout-w600dp-land']) {
      expect(File('$res/$d/activity_callkit_incoming.xml').readAsStringSync(), contains('@layout/ring_page'));
    }
    final page = File('$res/layout/ring_page.xml').readAsStringSync();
    final plugin = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, Object?>;
    final at = Uri.parse((plugin['packages']! as List).cast<Map<String, Object?>>().firstWhere((p) => p['name'] == 'flutter_callkit_incoming')['rootUri']! as String);
    final code = File.fromUri(Uri.parse('$at/android/src/main/kotlin/com/hiennv/flutter_callkit_incoming/CallkitIncomingActivity.kt')).readAsStringSync();
    final wanted = {for (final m in RegExp(r'findViewById\(R\.id\.(\w+)\)').allMatches(code)) m[1]!};
    expect(wanted, containsAll(['tvNameCaller', 'ivAvatar']));
    for (final id in wanted) {
      expect(page, contains('@+id/$id"'), reason: id);
    }
    expect(page, contains('com.talkbie.app.RingFace'));
    // ...and the names it hands them over by
    final rings = File('android/app/src/main/kotlin/com/talkbie/app/Rings.kt').readAsStringSync();
    final names = File.fromUri(Uri.parse('$at/android/src/main/kotlin/com/hiennv/flutter_callkit_incoming/CallkitConstants.kt')).readAsStringSync();
    for (final m in RegExp(r'"(EXTRA_CALLKIT_\w+)"').allMatches(rings)) {
      expect(names, contains('"${m[1]}"'));
    }
  });

  test('it rings while the app is closed: the caller is told, only when something shows here', () async {
    final s = FakeServer()..on('/chat-api/call-ring', (_) => <String, Object?>{});
    Future<void> rings(Map<String, dynamic> push, {bool shows = true, String? token = 't'}) =>
        ocRingsWhileClosed(push, shows: () async => shows, token: () async => token, transport: s);
    await rings({'kind': 'call', 'id': 'p1', 'caller': ben});
    expect(s.calls.single.$1, '/chat-api/call-ring');
    expect(s.calls.single.$2, {'id': 'p1'});
    await rings({'kind': 'call', 'id': 'p1', 'caller': ben}, shows: false);
    await rings({'kind': 'call', 'id': 'p1', 'caller': ben}, token: null);
    await rings({'kind': 'call', 'id': 'p1', 'caller': 'g:$ben'});
    await rings({'kind': 'missedCall', 'id': 'p1', 'caller': ben});
    expect(s.calls, hasLength(1));
  });

  test('everything the server puts in a message push reaches the Android notification', () {
    final server = File('../api/src/chat/push-native.ts').readAsStringSync(), phone = File('android/app/src/main/kotlin/com/talkbie/app/Notices.kt').readAsStringSync();
    final from = server.indexOf('export function drawnData'), drawn = server.substring(from, server.indexOf('\n}', from));
    final sent = {for (final m in RegExp(r'[{,] ?\n? *(\w+): ').allMatches(drawn)) m[1]!};
    final read = {for (final m in RegExp(r'"(\w+)"').allMatches(RegExp(r'val FIELDS = listOf\((.*)\)').firstMatch(phone)![1]!)) m[1]!};
    expect(sent, containsAll(['who', 'said', 'sealed', 'pic', 'tint', 'roomTint']));
    expect(sent.difference(read), isEmpty);
  });

  test('Decline while the app is closed reaches the server; a group’s, or one while signed out, does not', () async {
    final s = FakeServer()..on('/chat-api/call-end', (_) => {'status': 'declined', 'duration': 0});
    await ocDeclineWhileClosed(declined(ben), token: () async => 't', transport: s);
    expect(s.calls.single.$2, {'id': 'p1', 'reason': 'decline'});
    await ocDeclineWhileClosed(declined('g:$ben'), token: () async => 't', transport: s);
    await ocDeclineWhileClosed(declined(ben), token: () async => null, transport: s);
    expect(s.calls, hasLength(1));
    s.fail('/chat-api/call-end', 500, 'down');
    await ocDeclineWhileClosed(declined(ben), token: () async => 't', transport: s);   // (says nothing)
  });
}
