// Calls that ring when the app is closed: an iPhone registers with Apple's own token (no Firebase), a server that starts
// to send phone pushes is noticed, and Decline reaches the server when only the ring runs.
import 'package:flutter/services.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/notice_service.dart';
import 'package:talkbie/services/oc_ring.dart';
import 'package:talkbie/services/push_service.dart';
import 'package:talkbie/services/session_service.dart';

import '../helpers/oc_test_services.dart';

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
