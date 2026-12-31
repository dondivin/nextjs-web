import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/services/api/generated/api_client.g.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/sync_service.dart';
import 'package:talkbie/services/db/oc_database.dart';
import 'package:talkbie/services/db/oc_repositories.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/views/search/search_viewmodel.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_view.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';
const pm = 'pm:$ben', stored = 'pm:${ana}_$ben';

void main() {
  test('what shows is what the phone keeps: a message from the stream is stored first, then shown; a change written '
      'to the database by anyone shows by itself; a deletion there takes it off the screen', () async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
    await locator<ConfigService>().load();
    await locator<SessionService>().restore();
    final chat = locator<ChatService>()..attach();
    s.live.emit(fixture('hello_member.json'));
    await settled();
    final repo = locator<SyncService>().messages;
    final base = chat.messages(pm).last.ts;
    Map<String, Object?> m(String id, String text, int dt, {int up = 1}) =>
        {'id': id, 'by': ben, 'text': text, 'ts': base + dt, 'room': stored, 'reply': null, 'reactions': <String, Object?>{}, 'up': up};

    // from the stream: not on screen until the database has it
    s.live.emit({'type': 'msg', 'm': m('n1', 'hello there', 1000)});
    expect(chat.messages(pm).any((x) => x.id == 'n1'), isFalse, reason: 'not shown before it is kept');
    await settled();
    expect(chat.messages(pm).last.id, 'n1');
    expect((await repo.inRoom(stored)).any((x) => x.id == 'n1'), isTrue);

    // written to the database directly (no stream event): the screen follows
    var told = 0;
    void listener() => told++;
    chat.addListener(listener);
    await repo.put([ApiMessage.fromJson(m('n1', 'hello there (edited)', 1000, up: 2))]);
    await settled();
    expect(chat.messages(pm).last.text, 'hello there (edited)');
    expect(told, greaterThan(0), reason: 'the screens are told');

    // gone from the database: gone from the screen
    await repo.remove(['n1']);
    await settled();
    expect(chat.messages(pm).any((x) => x.id == 'n1'), isFalse);
    chat.removeListener(listener);
  });

  test('the date of my message never changes: written offline, delivered later, it keeps its time and its place; '
      'an edit changes neither; unread and ticks go by the server time', () async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
    await locator<ConfigService>().load();
    await locator<SessionService>().restore();
    final chat = locator<ChatService>()..attach();
    s.live.emit(fixture('hello_member.json'));
    await settled();
    final base = DateTime.now().millisecondsSinceEpoch - 20 * 60 * 1000;   // written 20 minutes ago
    final late = base + 15 * 60 * 1000;   // delivered 15 minutes after
    Map<String, Object?> m(String id, String by, String text, int ts, [Map<String, Object?> more = const {}]) =>
        {'id': id, 'by': by, 'text': text, 'ts': ts, 'room': stored, 'reply': null, 'reactions': <String, Object?>{}, 'up': ts, ...more};
    s.live.emit({'type': 'msg', 'm': m('d2', ben, 'are you there?', base + 60000)});
    s.live.emit({'type': 'msg', 'm': m('d1', ana, 'no network', late, {'sentAt': base})});
    await settled();
    List<String> shown() => [for (final x in chat.messages(pm)) if (x.id == 'd1' || x.id == 'd2') x.id];
    ApiMessage mine() => chat.messages(pm).firstWhere((x) => x.id == 'd1');
    expect(shown(), ['d1', 'd2'], reason: 'in its place, not at the end as if new');
    expect(chat.timeOf(mine()), base);

    // edited: same time, same place
    s.live.emit({'type': 'msg', 'm': m('d1', ana, 'no network here', late, {'sentAt': base, 'edited': late + 5000, 'up': late + 5000})});
    await settled();
    expect(mine().text, 'no network here');
    expect(chat.timeOf(mine()), base);
    expect(shown(), ['d1', 'd2']);

    // a later copy with other dates (or none), of mine or theirs: nothing moves, on screen or in the database
    final now = DateTime.now().millisecondsSinceEpoch;
    s.live.emit({'type': 'msg', 'm': m('d1', ana, 'moved?', now, {'up': now})});
    s.live.emit({'type': 'msg', 'm': m('d2', ben, 'moved too?', now, {'up': now, 'reactions': {'fire': {ana: true}}})});
    await settled();
    expect(mine().text, 'moved?');
    expect(shown(), ['d1', 'd2']);
    expect(chat.timeOf(mine()), base);
    final kept = {for (final x in await locator<SyncService>().messages.inRoom(stored)) x.id: x};
    expect((kept['d1']!.ts, kept['d1']!.sentAt, kept['d2']!.ts), (late, base, base + 60000));

    // seen up to the newest server time; one of theirs that waited is still unread when it arrives
    await chat.markSeen(pm);
    expect(chat.unread(pm), 0);
    s.live.emit({'type': 'msg', 'm': m('d3', ben, 'late one', late + 10000, {'sentAt': base - 1000})});
    await settled();
    expect(chat.unread(pm), 1);
    expect(chat.messages(pm).last.id, 'd3', reason: 'theirs shows when it got here');
    expect(chat.timeOf(chat.messages(pm).last), late + 10000);
  });

  test('what I just sent can be opened: the server\'s copy, which knows where the file is, often comes before its answer, and my own '
      'copy never takes its place', () async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
    await locator<ConfigService>().load();
    await locator<SessionService>().restore();
    final chat = locator<ChatService>()..attach();
    s.live.emit(fixture('hello_member.json'));
    await settled();
    const address = '/api/chat-attachments/file/doc-1.pdf';
    for (final (id, first) in [('doc1', true), ('doc2', false)]) {
      void server(String clientId) => s.live.emit({
            'type': 'msg',
            'm': {
              'id': id, 'by': ana, 'text': '', 'ts': DateTime.now().millisecondsSinceEpoch, 'room': stored, 'clientId': clientId, 'reply': null, 'reactions': <String, Object?>{}, //
              'up': DateTime.now().millisecondsSinceEpoch, 'doc': {'url': address, 'name': 'Plan.pdf', 'mime': 'application/pdf', 'size': 3},
            },
          });
      s.server.on('/chat-api/doc', (_) {
        if (first) server(chat.messages(pm).last.clientId!);
        return {'ok': true, 'id': id};
      });
      await chat.sendDocument(pm, OcPickedDoc(name: 'Plan.pdf', mime: 'application/pdf', upload: const OcUpload(bytes: [1, 2, 3], filename: 'Plan.pdf')));
      await settled();
      final now = chat.messages(pm).last;
      expect(now.id, id);
      expect(now.doc!.url, first ? address : '', reason: 'server first: $first');
      if (!first) server(now.clientId!);
      await settled();
      expect(chat.messages(pm).last.doc!.url, address);
      expect((await locator<SyncService>().messages.inRoom(stored)).firstWhere((x) => x.id == id).doc!.url, address);
      expect(chat.messages(pm).where((x) => x.id == id || x.clientId == now.clientId), hasLength(1));
    }
  });

  test('a message from the send queue tells the server when it was written', () async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
    await locator<ConfigService>().load();
    await locator<SessionService>().restore();
    final chat = locator<ChatService>()..attach();
    s.live.emit(fixture('hello_member.json'));
    await settled();
    Map<String, Object?>? body;
    s.server.on('/chat-api/send', (b) {
      body = b;
      return {'id': 'q1'};
    });
    await chat.send('lounge', 'hello all');
    final local = chat.messages('lounge').firstWhere((x) => x.text == 'hello all');
    expect(body?['sentAt'], chat.timeOf(local));
  });

  test('older messages come from the phone first: shown at once, the server is not asked', () async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
    await locator<ConfigService>().load();
    await locator<SessionService>().restore();
    final chat = locator<ChatService>()..attach();
    s.live.emit(fixture('hello_member.json'));
    await settled();
    final first = chat.messages(pm).first;
    // two older messages already stored on the phone (an earlier session)
    await locator<SyncService>().messages.put([
      for (final i in [2, 1])
        ApiMessage.fromJson({'id': 'old$i', 'by': ben, 'text': 'earlier $i', 'ts': first.ts - i * 1000, 'room': stored, 'reply': null, 'reactions': <String, Object?>{}}),
    ]);
    s.server.calls.clear();
    expect(await chat.loadOlder(pm), isTrue);
    expect(chat.messages(pm).take(2).map((m) => m.id), ['old2', 'old1']);
    expect(s.server.paths, isNot(contains('/chat-api/history')), reason: 'the stored page is enough: no wait for the server');
  });

  test('a new start with the server out of reach: the stored chats and messages are there at once', () async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
    await locator<ConfigService>().load();
    await locator<SessionService>().restore();
    locator<ChatService>().attach();
    s.live.emit(fixture('hello_member.json'));
    await settled();
    await pumpEventQueue();
    final before = locator<ChatService>().messages(pm).map((m) => m.id).toList();
    expect(before, isNotEmpty);
    // a new start: no hello comes (offline)
    final again = ChatService()..attach();
    await Future<void>.delayed(const Duration(milliseconds: 300));   // the stored copy is read from the database
    await pumpEventQueue();
    expect(again.ready, isTrue);
    expect(again.fromKept, isTrue);
    expect(again.messages(pm).map((m) => m.id), before);
  });

  test('a change from the stream (a chat request) is saved to the phone at once and is there after a restart', () async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
    await locator<ConfigService>().load();
    await locator<SessionService>().restore();
    final chat = locator<ChatService>()..attach();
    s.live.emit(fixture('hello_member.json'));
    await settled();
    await pumpEventQueue();
    const newcomer = '6b1e9be452f3730f6bbe9c99';
    s.live.emit({'type': 'pm', 'uid': newcomer, 'rel': {'uid': newcomer, 'status': 'pending-in', 'note': 'Same coach?', 'at': 5}});
    await settled();
    expect(chat.rels[newcomer]?.status, ApiPmRelStatus.pendingIn);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    await pumpEventQueue();
    // a new start with no answer from the server: the request is still there
    final again = ChatService()..attach();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await pumpEventQueue();
    expect(again.fromKept, isTrue);
    expect(again.rels[newcomer]?.status, ApiPmRelStatus.pendingIn);
    expect(again.rels[newcomer]?.note, 'Same coach?');
  });

  Future<({ChatService chat, FakeServer server, FakeNavigation nav})> withStored() async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
    await locator<ConfigService>().load();
    await locator<SessionService>().restore();
    final chat = locator<ChatService>()..attach();
    s.live.emit(fixture('hello_member.json'));
    await settled();
    await pumpEventQueue();
    final first = chat.messages(pm).first;
    // an old message kept on the phone, far back (not in the conversation now)
    await locator<SyncService>().messages.put([
      ApiMessage.fromJson({'id': 'far1', 'by': ben, 'text': 'The Harbour ferry leaves at noon', 'ts': first.ts - 86400000, 'room': stored, 'reply': null, 'reactions': <String, Object?>{}}),
    ]);
    return (chat: chat, server: s.server, nav: s.nav);
  }

  test('search on the phone: a stored message far back is found by its words (any case), with no server call', () async {
    final x = await withStored();
    x.server.calls.clear();
    final found = await x.chat.searchMessages('harbour FERRY');
    expect(found.map((h) => (h.room, h.m.id)), [(pm, 'far1')]);
    expect(await x.chat.searchMessages('ferry', room: 'lounge'), isEmpty, reason: 'one chat only');
    expect(await x.chat.searchMessages('f'), isEmpty, reason: 'two letters or more');
    expect(x.server.calls, isEmpty);
  });

  test('database search: sealed messages are found by the text opened on this phone', () async {
    final db = OcDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = MessageRepository(db);
    await repo.put([
      ApiMessage.fromJson({'id': 's1', 'by': ben, 'text': '', 'ts': 10, 'room': stored, 'reply': null, 'reactions': <String, Object?>{}}),
      ApiMessage.fromJson({'id': 'p1', 'by': ben, 'text': '100% sure_thing', 'ts': 20, 'room': stored, 'reply': null, 'reactions': <String, Object?>{}}),
    ]);
    await E2eeRepository(db).putPlain(key: 'k1', id: 's1', ok: true, json: '{"text":"Secret plan for Saturday"}');
    expect((await repo.search('secret plan')).map((m) => m.id), ['s1']);
    expect((await repo.search('0% s')).map((m) => m.id), ['p1'], reason: '% and _ are words, not wildcards');
    expect(await repo.search('0_x'), isEmpty);
  });

  test('in-chat search: from the phone, and the conversation reaches back to the result', () async {
    final x = await withStored();
    x.server.calls.clear();
    final m = ConversationViewModel(roomId: pm);
    m.startSearch();
    m.searchText.text = 'ferry';
    await m.search('ferry');
    expect(m.searchHit?.id, 'far1');
    expect(x.chat.messages(pm).first.id, 'far1', reason: 'the old message is now in the conversation');
    expect(x.server.paths, isNot(contains('/chat-api/history')));
  });

  test('global search lists messages; a tap opens the chat on that message', () async {
    final x = await withStored();
    final m = SearchViewModel();
    m.query.text = 'ferry';
    m.changed('ferry');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await pumpEventQueue();
    expect(m.messageHits.map((h) => h.m.id), ['far1']);
    expect(m.hitPreview(m.messageHits.single), 'The Harbour ferry leaves at noon', reason: 'one-to-one: the words alone');
    expect(m.nothing, isFalse);
    await m.openMessage(m.messageHits.single);
    final a = x.nav.args.last as ConversationViewArguments;
    expect((a.roomId, a.searchFor, a.atMessage), (pm, 'ferry', 'far1'));
  });

  testWidgets('no loading circle or skeleton on the chat list, even before the first answer', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      locator<ChatService>().attach();   // nothing stored, no hello yet
    });
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
      child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const ChatListView()),
    ));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(OcSkeleton), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
