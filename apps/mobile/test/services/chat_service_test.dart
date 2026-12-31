import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_limits.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/storage_service.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';
String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);

Map<String, Object?> msg(String id, String room, String? by, String text, int ts, {Map<String, Object?> extra = const {}}) =>
    {'id': id, 'by': by, 'text': text, 'ts': ts, 'room': room, 'reply': null, 'reactions': <String, Object?>{}, ...extra};

Map<String, Object?> match(String id, String status, {int? hs, int? as_, String? startsAt}) =>
    {'id': id, 'sport': 'football', 'league': 'Premier Division', 'home': 'Harbour City', 'away': 'Northgate', 'status': status, 'minute': status == 'live' ? 67 : null, 'hs': hs, 'as': as_, 'startsAt': startsAt};

Future<({ChatService chat, FakeLive live, FakeServer server})> member({String hello = 'hello_member.json'}) async {
  final s = await setUpServices();
  await locator<ConfigService>().load();
  final chat = locator<ChatService>()..attach();
  s.live.emit(fixture(hello));
  return (chat: chat, live: s.live, server: s.server);
}

void main() {
  test('stored ids → app ids (API §4)', () {
    String? app(String s, {bool staff = false}) => OcRoomIds.app(s, uid: ana, staff: staff);
    expect(app('lounge'), 'lounge');
    expect(app('6b1e9c1c968bc6553d741433'), '6b1e9c1c968bc6553d741433');
    expect(app('g:abc'), 'g:abc');
    expect(app('dm:$ana'), 'support');
    expect(app('dm:$ben'), isNull);
    expect(app('dm:$ben', staff: true), 'sup:$ben');
    expect(app('pm:${ana}_$ben'), 'pm:$ben');
    expect(app('pm:${ben}_$ana'), 'pm:$ben');
    expect(app('pm:x_y'), isNull);
  });

  test('a member: help chat, lounge, private chat, in the list order, with previews', () async {
    final c = (await member()).chat;
    final rows = c.rows(OcRoomFilter.all);
    expect([for (final r in rows) r.room.kind], [OcRoomKind.support, OcRoomKind.lounge, OcRoomKind.pm]);
    expect(rows[0].room.title, 'TalkBie team');
    expect(rows[0].preview, t('chat.lastByYou', {'text': 'Hello team, I need help'}));
    expect(rows[0].tick, OcTick.sent);
    expect(rows[2].room.title, 'Ben Test');
    // Ben reacted 🔥 to my message after his last one: the reaction is the preview (private chat: no name)
    expect(rows[2].preview, t('chat.reactedDm', {'emoji': '🔥', 'text': 'Yes, see you in the match room'}));
    expect(rows[2].unread, 2);   // Ben's two messages, nothing seen yet
    expect(c.rows(OcRoomFilter.matches), isEmpty);
  });

  test('unread: seen up to the last message, kept on the phone', () async {
    final c = (await member()).chat;
    await c.markSeen('pm:$ben');
    expect(c.unread('pm:$ben'), 0);
    expect(locator<StorageService>().read('${OcStorageKeys.seen}$ana'), contains('pm:$ben'));
  });

  test('new message: added in time order, the chat goes up; same clientId replaces; deleted removes', () async {
    final x = await member();
    final room = 'pm:${ana}_$ben';
    x.live.emit({'type': 'msg', 'm': msg('n1', room, ben, 'Kick-off soon', 1797168999000)});
    var rows = x.chat.rows(OcRoomFilter.all);
    expect(rows[2].room.id, 'pm:$ben');
    expect(x.chat.messages('pm:$ben').last.text, 'Kick-off soon');
    expect(rows[2].unread, 3);

    x.live.emit({'type': 'msg', 'm': msg('tmp', room, ana, 'sending…', 1797169000000, extra: {'clientId': 'c1'})});
    x.live.emit({'type': 'msg', 'm': msg('real', room, ana, 'sent', 1797169000000, extra: {'clientId': 'c1'})});
    expect(x.chat.messages('pm:$ben').where((m) => m.clientId == 'c1'), hasLength(1));
    expect(x.chat.messages('pm:$ben').last.id, 'real');

    x.live.emit({'type': 'msg', 'm': msg('real', room, ana, '', 1797169000000, extra: {'deleted': true})});
    expect(x.chat.messages('pm:$ben').any((m) => m.id == 'real'), isFalse);
    rows = x.chat.rows(OcRoomFilter.all);
    expect(rows.firstWhere((r) => r.room.id == 'pm:$ben').preview, 'Kick-off soon');
  });

  test('online and typing from peersDelta; my own connection does not count', () async {
    final x = await member();
    final me = fixture('hello_member.json')['conn'];
    x.live.emit({'type': 'peersDelta', 'set': [
      {'c': 'ben-phone', 'by': ben, 'presence': {'room': 'pm:$ana', 'typing': true, 'uid': ben}},
      {'c': me, 'by': ana, 'presence': {'room': 'lounge', 'typing': true, 'uid': ana}},
      {'c': 'guest-1', 'by': null, 'presence': {'room': 'lounge', 'typing': false, 'uid': null}},
    ], 'del': <String>[]});
    expect(x.chat.isOnline(ben), isTrue);
    expect(x.chat.onlineIds, {ben});
    expect(x.chat.guestsOnline, 1);
    final pm = x.chat.rows(OcRoomFilter.all).firstWhere((r) => r.room.id == 'pm:$ben');
    expect(pm.previewKind, OcPreviewKind.typing);
    expect(pm.preview, t('chat.isTyping', {'name': 'Ben Test'}));
    expect(pm.online, isTrue);
    expect(x.chat.hereCount('lounge'), 1);   // the guest; not me
    // his phone changes network: gone and back in a moment, he never left
    ChatService.stays = const Duration(milliseconds: 80);
    addTearDown(() => ChatService.stays = OcLimits.onlineStays);
    void gone(String c) => x.live.emit({'type': 'peersDelta', 'set': <Object>[], 'del': [c]});
    gone('ben-phone');
    expect(x.chat.isOnline(ben), isTrue);
    expect(x.chat.typers('pm:$ben'), isEmpty);
    x.live.emit({'type': 'peersDelta', 'set': [{'c': 'ben-phone-2', 'by': ben, 'presence': {'room': null, 'typing': false, 'uid': ben}}], 'del': <String>[]});
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(x.chat.isOnline(ben), isTrue);
    // gone for good
    gone('ben-phone-2');
    final before = x.chat.version;
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(x.chat.isOnline(ben), isFalse);
    expect(x.chat.version, greaterThan(before), reason: 'the screens are told');
  });

  test('requests: pending-in shows; answered (none) goes away; my pending request waits in the list', () async {
    final x = await member();
    const cleo = '6b1e9be452f3730f6bbe9c00';
    x.live.emit({'type': 'pm', 'uid': cleo, 'rel': {'uid': cleo, 'status': 'pending-in', 'note': 'Same team!', 'at': 1797169000000}, 'profiles': {cleo: {'name': 'Cleo Test'}}});
    expect(x.chat.requests.single.note, 'Same team!');
    expect(x.chat.nameOf(cleo), 'Cleo Test');
    x.live.emit({'type': 'pm', 'uid': cleo, 'rel': {'uid': cleo, 'status': 'none'}});
    expect(x.chat.requests, isEmpty);
    x.live.emit({'type': 'pm', 'uid': cleo, 'rel': {'uid': cleo, 'status': 'pending-out', 'at': 1797169100000}});
    final row = x.chat.rows(OcRoomFilter.all).firstWhere((r) => r.room.id == 'pm:$cleo');
    expect(row.preview, t('pm.waitingShort'));
  });

  test('matches: tabs, live first, events are not unread, the Matches badge', () async {
    final x = await member();
    const live = 'aaaaaaaaaaaaaaaaaaaaaaaa', soon = 'bbbbbbbbbbbbbbbbbbbbbbbb';
    x.live.emit({'type': 'matches', 'matches': [match(soon, 'upcoming', startsAt: '2030-01-01T20:45:00Z'), match(live, 'live', hs: 2, as_: 1)]});
    x.live.emit({'type': 'msg', 'm': msg('e1', live, null, '', 1797169000000, extra: {'ev': {'k': 'goal', 'min': 58, 'side': 'home', 'team': 'Harbour City', 'player': 'Dahl', 'score': [2, 1], 'key': 'g58'}})});
    x.live.emit({'type': 'msg', 'm': msg('m1', live, ben, 'we go again', 1797169001000)});
    expect(x.chat.rows(OcRoomFilter.all).any((r) => r.room.isMatch), isFalse);
    final rows = x.chat.rows(OcRoomFilter.matches);
    expect(rows.first.room.id, live);
    expect(rows.first.unread, 1);   // the goal doesn't count
    expect(x.chat.matchUnread, 1);
    expect(x.chat.rows(OcRoomFilter.live).single.room.id, live);
    expect(x.chat.rows(OcRoomFilter.upcoming).single.preview, t('chat.starts', {'time': x.chat.kickoff(x.chat.matches.first)}));
    expect(x.chat.eventLine(x.chat.messages(live).first.ev!), "⚽ 58' Dahl (Harbour City) · 2–1");
  });

  test('reactions: the latest one on my message is the preview', () async {
    final x = await member();
    final room = 'pm:${ana}_$ben';
    final mine = x.chat.messages('pm:$ben').firstWhere((m) => m.by == ana);
    final before = [for (final r in x.chat.rows(OcRoomFilter.all)) (r.room.id, r.ts)];
    x.live.emit({'type': 'msg', 'm': {...mine.toJson(), 'reactions': {'fire': {ben: true}}, 'lr': {'by': ben, 'k': 'fire', 'at': 1797169500000}, 'room': room}});
    final row = x.chat.rows(OcRoomFilter.all).firstWhere((r) => r.room.id == 'pm:$ben');
    expect(row.preview, t('chat.reactedDm', {'emoji': '🔥', 'text': mine.text}));
    expect([for (final r in x.chat.rows(OcRoomFilter.all)) (r.room.id, r.ts)], before, reason: 'a reaction moves no chat');
  });

  test('a guest sees the lounge only; the team sees help chats', () async {
    var c = (await member(hello: 'hello_guest.json')).chat;
    expect([for (final r in c.rooms) r.kind], [OcRoomKind.lounge]);
    c = (await member(hello: 'hello_team.json')).chat;
    expect(c.rooms.first.kind, OcRoomKind.sup);
    expect(c.rooms.first.title, 'Ana Test');
  });

  test('the list is kept on the phone and shown before hello; sign-out forgets it', () async {
    await member(hello: 'hello_guest.json');
    await pumpEventQueue();
    expect(locator<StorageService>().read('${OcStorageKeys.hello}guest'), isNotNull);
    // a new start: the kept copy, marked as such, until the stream says hello
    final again = ChatService()..attach();
    expect(again.ready, isTrue);
    expect(again.fromKept, isTrue);
    await again.signedOut();
    expect(again.ready, isFalse);
  });

  test('the list shows complete: not before the first answer is kept and read back; at a new start, the phone copy '
      'is read before the first screen', () async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
    await locator<ConfigService>().load();
    await locator<SessionService>().restore();
    final chat = locator<ChatService>()..attach();
    expect(chat.listReady, isFalse, reason: 'nothing kept, no answer yet');
    s.live.emit(fixture('hello_member.json'));
    await settled();
    expect(chat.listReady, isTrue, reason: 'the answer is kept and read back');

    // a new start: the phone copy alone makes the list complete, before any answer from the server
    final again = ChatService()..attach();
    await again.keptLoaded;
    expect(again.listReady, isTrue);
    expect(again.fromKept, isTrue);
    await again.signedOut();
    expect(again.listReady, isFalse);
  });

  test('signed in, but the server sees a guest: the sign-in ended (expired / revoked)', () async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 'old', OcStorageKeys.name: 'Ana Test'});
    await locator<ConfigService>().load();
    final session = locator<SessionService>();
    await session.restore();
    var ended = 0;
    session.onEndedByServer = () => ended++;
    locator<ChatService>().attach();
    s.live.emit(fixture('hello_guest.json'));
    await pumpEventQueue();
    expect(session.signedIn, isFalse);
    expect(ended, 1);
    expect(locator<ChatService>().ready, isFalse, reason: 'the guest list is not shown as mine');
  });
}
