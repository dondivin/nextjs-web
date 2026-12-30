import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/chat_room.dart';
import 'package:oddsclub/models/oc_error.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';
const pm = 'pm:$ben', stored = 'pm:${ana}_$ben';

Future<({ChatService chat, FakeLive live, FakeServer server})> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  final chat = locator<ChatService>()..attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  return (chat: chat, live: s.live, server: s.server);
}

void main() {
  test('send: shown at once (pending), then the server copy replaces it by clientId', () async {
    final x = await member();
    x.server.on('/chat-api/send', (b) => {'ok': true, 'id': 'srv1'});
    final sending = x.chat.send(pm, '  See you at 8  ');
    final local = x.chat.messages(pm).last;
    expect(local.text, 'See you at 8');
    expect(x.chat.stateOf(local), OcSendState.pending);
    await sending;
    final body = x.server.calls.lastWhere((c) => c.$1 == '/chat-api/send').$2;
    expect(body, {'text': 'See you at 8', 'pmTo': ben, 'clientId': local.clientId, 'sentAt': local.ts, 'opId': body['opId']});
    expect(body['opId'], matches(RegExp(r'^[A-Za-z0-9_-]{8,64}$')), reason: 'sent with an opId, so a retry never sends twice');
    expect(x.chat.messages(pm).last.id, 'srv1');
    expect(x.chat.stateOf(x.chat.messages(pm).last), isNull);
    x.live.emit({'type': 'msg', 'm': {'id': 'srv1', 'by': ana, 'text': 'See you at 8', 'ts': 1797170000000, 'room': stored, 'reply': null, 'reactions': <String, Object?>{}, 'clientId': local.clientId}});
    await settled();
    expect(x.chat.messages(pm).where((m) => m.text == 'See you at 8'), hasLength(1));
  });

  test('targets per room (API §4)', () async {
    final x = await member();
    x.server.on('/chat-api/send', (b) => {'ok': true, 'id': 'i${x.server.calls.length}'});
    await x.chat.send('support', 'help');
    expect(x.server.calls.last.$2['dmTo'], ana);
    await x.chat.send('lounge', 'hi all');
    expect(x.server.calls.last.$2['room'], 'lounge');
    final reply = x.chat.messages(pm).first;
    await x.chat.send(pm, 'yes', replyTo: reply);
    expect(x.server.calls.last.$2['reply'], {'id': reply.id});
  });

  test('a failed send stays, marked failed; retry sends it again; discard removes it', () async {
    final x = await member();
    x.server.fail('/chat-api/send', 400, 'nope');
    await expectLater(x.chat.send(pm, 'first try'), throwsA(isA<OcError>()));
    final m = x.chat.messages(pm).last;
    expect(x.chat.stateOf(m), OcSendState.failed);
    x.server.on('/chat-api/send', (b) => {'ok': true, 'id': 'ok1'});
    await x.chat.retry(m);
    expect(x.chat.messages(pm).last.id, 'ok1');
    // no network: nothing thrown, it waits (clock) in the send queue; Discard still takes it away
    x.server.fail('/chat-api/send', 0, 'offline');
    await x.chat.send(pm, 'lost');
    expect(x.chat.stateOf(x.chat.messages(pm).last), OcSendState.pending);
    x.chat.discard(x.chat.messages(pm).last);
    expect(x.chat.messages(pm).any((m) => m.text == 'lost'), isFalse);
  });

  test('react: shown at once, one per person; the same again takes it back', () async {
    final x = await member();
    x.server.on('/chat-api/react', (_) => {'ok': true});
    final m = x.chat.messages(pm).first;   // Ben's
    await x.chat.react(m, 'goal');
    var now = x.chat.messages(pm).first;
    expect(now.reactions['goal']?[ana], isTrue);
    await x.chat.react(now, 'fire');
    now = x.chat.messages(pm).first;
    expect(now.reactions.containsKey('goal'), isFalse);
    expect(now.reactions['fire']?[ana], isTrue);
    expect(x.server.calls.last.$2, {'id': m.id, 'key': 'fire', 'on': true, 'opId': x.server.calls.last.$2['opId']});
    await x.chat.react(now, 'fire');
    expect(x.chat.messages(pm).first.reactions.containsKey('fire'), isFalse);
  });

  test('older messages: prepended; "more: false" ends it', () async {
    final x = await member();
    final first = x.chat.messages(pm).first;
    x.server.on('/chat-api/history', (b) => {'ok': true, 'list': [
      {'id': 'old1', 'by': ben, 'text': 'earlier', 'ts': first.ts - 1000, 'room': stored, 'reply': null, 'reactions': <String, Object?>{}},
    ], 'more': false, 'profiles': <String, Object?>{}});
    expect(x.chat.hasOlder(pm), isTrue);
    expect(await x.chat.loadOlder(pm), isFalse);
    expect(x.chat.messages(pm).first.id, 'old1');
    expect(x.server.calls.last.$2, {'room': pm, 'before': first.ts});
    expect(x.chat.hasOlder(pm), isFalse);
  });

  test('read receipt when the chat is on screen; delivered when a message arrives', () async {
    final x = await member();
    x.server.on('/chat-api/receipt', (_) => {'ok': true});
    await x.chat.markRead(pm);
    await Future<void>.delayed(const Duration(seconds: 1));
    final items = x.server.calls.lastWhere((c) => c.$1 == '/chat-api/receipt').$2['items'] as List;
    expect(items.single, {'room': pm, 'kind': 'read', 'ts': x.chat.messages(pm).where((m) => m.by == ben).last.ts});
    x.live.emit({'type': 'msg', 'm': {'id': 'n9', 'by': ben, 'text': 'yo', 'ts': 1797170000000, 'room': stored, 'reply': null, 'reactions': <String, Object?>{}}});
    await settled();
    await Future<void>.delayed(const Duration(seconds: 1));
    final again = x.server.calls.lastWhere((c) => c.$1 == '/chat-api/receipt').$2['items'] as List;
    expect(again.single, {'room': pm, 'kind': 'delivered', 'ts': 1797170000000});
    expect(x.chat.unread('lounge'), 0, reason: 'my own lounge message is not unread');
  });

  test('gates: guest, rules, waiting, team-only lounge, channel', () async {
    var x = await member();
    expect(x.chat.gate(pm), isNull);
    expect(x.chat.gate('lounge'), isNull);
    x.live.emit({'type': 'pm', 'uid': '6b1e9be452f3730f6bbe9c00', 'rel': {'uid': '6b1e9be452f3730f6bbe9c00', 'status': 'pending-out'}});
    await settled();
    expect(x.chat.gate('pm:6b1e9be452f3730f6bbe9c00'), OcGate.waiting);
    x.live.emit({'type': 'mod', 'muted': {ana: true}});
    await settled();
    expect(x.chat.gate('lounge'), OcGate.muted);
    x.live.emit({'type': 'access', 'canPost': false});
    await settled();
    expect(x.chat.gate('lounge'), OcGate.readOnly);

    final s = await setUpServices();
    await locator<ConfigService>().load();
    locator<ChatService>().attach();
    s.live.emit(fixture('hello_guest.json'));
    await settled();
    expect(locator<ChatService>().gate('lounge'), OcGate.signIn);
  });

  test('message rules use the room: slow mode after sending in a shared room', () async {
    final x = await member();
    x.server.on('/chat-api/send', (b) => {'ok': true, 'id': 'z'});
    await x.chat.send('lounge', 'first');
    final slow = locator<ConfigService>().config!.chat.slowSeconds;
    if (slow > 0) {
      expect(x.chat.slowLeft('lounge'), greaterThan(0));
      expect(x.chat.problem('lounge', 'second'), isNotNull);
    }
    expect(x.chat.slowLeft(pm), 0);
    // links: in an accepted private chat only (not to someone I asked, not in the help chat or a group)
    final no = locator<ConfigService>().t('rule.links');
    expect(x.chat.problem(pm, 'visit www.x.com'), isNull);
    expect(x.chat.problem('support', 'visit www.x.com'), no);
    expect(x.chat.problem('pm:6b1e9be452f3730f6bbe9fff', 'visit www.x.com'), no);
  });
}
