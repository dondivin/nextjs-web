// Replying from a notification, and opening its chat (NoticeService): what the phone hands over, as Notices.kt and
// Notices.swift do.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/services/app_lock_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/notice_service.dart';
import 'package:talkbie/services/phone_lock.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/start_service.dart';
import 'package:talkbie/services/sync_service.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2', pm = 'pm:$ben', key = '0a1b2c3d-reply-1';

class _Notices extends NoticeService {
  final told = <(String, Object?)>[];

  @override
  Future<Object?> tell(String method, [Map<String, Object?>? args]) async {
    told.add((method, args?['room']));
    return null;
  }
}

Future<({ChatService chat, FakeServer server, FakeNavigation nav, FakeLive live, _Notices notices})> phone({bool signedIn = true, bool hello = true}) async {
  final s = await setUpServices(secrets: {if (signedIn) OcStorageKeys.token: 't', if (signedIn) OcStorageKeys.name: 'Ana Test'});
  final n = _Notices();
  locator.unregister<NoticeService>();
  locator.registerSingleton<NoticeService>(n);
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  final chat = locator<ChatService>()..attach();
  if (signedIn && hello) s.live.emit(fixture('hello_member.json'));
  await settled();
  return (chat: chat, server: s.server, nav: s.nav, live: s.live, notices: n);
}

Future<Map<Object?, Object?>> reply(NoticeService n, String room, String text, {String k = key, String? id}) async =>
    (await n.handle(MethodCall('reply', {'room': room, 'text': text, 'key': k, 'id': id})))! as Map<Object?, Object?>;

void main() {
  setUp(() {
    NoticeService.readyIn = const Duration(milliseconds: 300);
    NoticeService.sentIn = const Duration(seconds: 2);
  });
  List<Map<String, Object?>> sends(FakeServer s) => [for (final c in s.calls) if (c.$1 == '/chat-api/send') c.$2];

  test('a reply goes to its chat, once even when the phone hands it over twice', () async {
    final x = await phone();
    x.server.fail('/chat-api/send', 0, 'offline');
    expect(await reply(x.notices, pm, ' On my way '), {'ok': true}, reason: 'no network: it waits in the send queue');
    expect(x.chat.stateOf(x.chat.messages(pm).last), OcSendState.pending);
    x.server.on('/chat-api/send', (b) => {'ok': true, 'id': 'srv1'});
    expect(await reply(x.notices, pm, ' On my way '), {'ok': true});
    await settled();
    expect(x.chat.messages(pm).where((m) => m.text == 'On my way'), hasLength(1));
    expect({for (final b in sends(x.server)) b['opId']}, {key}, reason: 'the server takes one opId once');
    expect(sends(x.server).last, containsPair('pmTo', ben));
    // handed over again after it was sent: the same opId, which the server answers without a second message
    await reply(x.notices, pm, 'On my way');
    expect(sends(x.server).last['opId'], key);
  });

  test('refused: the reason goes back to the notification, and the message stays in the chat to send again', () async {
    final x = await phone();
    x.server.fail('/chat-api/send', 403, 'You cannot write here.');
    expect(await reply(x.notices, pm, 'hello'), {'ok': false, 'why': 'You cannot write here.'});
    expect(x.chat.stateOf(x.chat.messages(pm).last), OcSendState.failed);
  });

  test('already on its way when someone else sends it: one call, and both get its answer', () async {
    final x = await phone();
    x.server.fail('/chat-api/send', 403, 'You cannot write here.');
    await reply(x.notices, pm, 'hello');
    final before = sends(x.server).length, id = x.chat.messages(pm).last.clientId!, sync = locator<SyncService>();
    final both = await Future.wait([sync.deliver(id), sync.deliver(id)]);
    expect(both, everyElement(isA<OcRefused>()), reason: 'a refusal reaches the notification too');
    expect(sends(x.server), hasLength(before + 1));
  });

  test('signed out, not ready in time, or empty: not sent', () async {
    final x = await phone(signedIn: false);
    expect(await reply(x.notices, pm, 'hello'), {'ok': false});
    expect(await reply(x.notices, pm, '   '), {'ok': false});
    expect(sends(x.server), isEmpty);
  });

  test('the app is just starting: the reply waits for the chats kept on the phone', () async {
    final x = await phone(hello: false);
    NoticeService.readyIn = const Duration(seconds: 3);
    NoticeService.sentIn = const Duration(seconds: 15);   // (on a busy computer two seconds can pass: it would be kept in the queue instead)
    x.server.on('/chat-api/send', (b) => {'ok': true, 'id': 'srv1'});
    final going = reply(x.notices, pm, 'hello');
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(sends(x.server), isEmpty);
    x.live.emit(fixture('hello_member.json'));
    expect(await going, {'ok': true});
    expect(sends(x.server), hasLength(1));
  });

  test('in the lounge it quotes the message it answers; in a private chat it does not', () async {
    final x = await phone();
    x.server.on('/chat-api/send', (b) => {'ok': true, 'id': 'srv${sends(x.server).length}'});
    final m = x.chat.messages('lounge').last;
    await reply(x.notices, 'lounge', 'yes', id: m.id);
    expect(sends(x.server).last['reply'], {'id': m.id});
    await reply(x.notices, pm, 'yes', k: '$key-2', id: x.chat.messages(pm).last.id);
    expect(sends(x.server).last['reply'], isNull);
  });

  test('a tap opens the chat over the chat list, also when the tap started the app', () async {
    final x = await phone();
    await x.notices.handle(const MethodCall('open', {'room': pm}));
    expect(x.nav.log, isEmpty, reason: 'the first screen is not there yet');
    await locator<StartService>().home();
    expect(x.nav.log, ['clear ${Routes.chatListView}', 'popUntil', 'push ${Routes.conversationView}']);
    expect((x.nav.args.last as ConversationViewArguments?)?.roomId, pm);
    // the chat already on screen: nothing moves
    await x.live.setRoom(pm);
    await x.notices.handle(const MethodCall('open', {'room': pm}));
    expect(x.nav.log, hasLength(3));
  });

  test('reading a chat removes its notification; signing out removes them all', () async {
    final x = await phone();
    await x.chat.markRead(pm);
    expect(x.notices.told, contains(('clear', pm)));
    await x.notices.signedOut();
    expect(x.notices.told.last, ('clear', null));
    await x.notices.handle(const MethodCall('open', {'room': pm}));
    expect(x.nav.log, isEmpty, reason: 'nobody is signed in');
  });

  test('app lock: started for a reply, the phone is asked only once the app is opened', () async {
    await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test', OcStorageKeys.appLock: '0'});
    await locator<ConfigService>().load();
    final lock = locator<AppLockService>()..startedOffScreen();
    await lock.restore();
    addTearDown(() => WidgetsBinding.instance.removeObserver(lock));
    await locator<SessionService>().restore();
    await lock.unlockAlone();   // (the lock page is built, without a screen)
    final face = locator<PhoneLockService>() as FakePhoneLock;
    expect(face.asked, 0);
    expect(lock.visible, isTrue);
    lock.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await settled();
    expect(face.asked, 1);
  });

  test('a reply refused for the network is still there for the next run', () async {
    final x = await phone();
    x.server.fail('/chat-api/send', 503, 'busy');
    expect(await reply(x.notices, pm, 'later'), {'ok': true});
    x.server.on('/chat-api/send', (b) => {'ok': true, 'id': 'srv9'});
    await locator<SyncService>().run();
    expect(x.chat.messages(pm).last.id, 'srv9');
  });
}
