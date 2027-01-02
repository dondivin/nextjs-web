import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/db/oc_database.dart';
import 'package:talkbie/services/db/oc_repositories.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/services/menu_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/sync_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_viewmodel.dart';
import 'package:talkbie/ui/views/conversation/conversation_view.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';
const pm = 'pm:$ben', stored = 'pm:${ana}_$ben';
String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);

typedef Env = ({FakeServer server, FakeNavigation nav, FakeLive live});

Future<Env> member({OcDatabase? db, bool team = false}) async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'}, db: db);
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  s.server
    ..on('/chat-api/receipt', (_) => {'ok': true})
    ..on('/chat-api/presence', (_) => {'ok': true})
    ..on('/chat-api/remove', (_) => {'ok': true})
    ..on('/chat-api/pin-message', (b) => {'pin': b['on'] == true ? 5 : null})
    ..on('/chat-api/pins', (_) => {'list': <Object?>[], 'profiles': <String, Object?>{}});
  locator<ChatService>().attach();
  s.live.emit(fixture(team ? 'hello_team.json' : 'hello_member.json'));
  await settled();
  return s;
}

int get base => locator<ChatService>().messages(pm).where((m) => !m.id.startsWith('local-')).last.ts;
Map<String, Object?> msg(String id, String text, int ts, {String by = ben, String room = stored, Map<String, Object?> more = const {}}) =>
    {'id': id, 'by': by, 'text': text, 'ts': ts, 'room': room, 'reply': null, 'reactions': <String, Object?>{}, 'up': ts, ...more};
Future<void> say(Env s, Map<String, Object?> m) async {
  s.live.emit({'type': 'msg', 'm': m});
  await settled();
}

OcRoomRow row(String id) => locator<ChatService>().rows(OcRoomFilter.all).firstWhere((r) => r.room.id == id);
Future<void> tick([int ms = 0]) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  late ChatService chat;

  group('drafts', () {
    test('kept when I leave, shown in the list, back when I return, gone once sent; still there after a restart', () async {
      final db = OcDatabase(NativeDatabase.memory());
      var s = await member(db: db);
      chat = locator<ChatService>();
      var m = ConversationViewModel(roomId: pm);
      await m.open();
      m.text.text = 'See you\nat eight';
      m.dispose();
      await tick();
      expect(row(pm).previewKind, OcPreviewKind.draft);
      expect(row(pm).preview, 'See you at eight');

      // the app starts again on the same phone
      s = await member(db: db);
      chat = locator<ChatService>();
      expect(row(pm).previewKind, OcPreviewKind.draft);
      s.server.on('/chat-api/send', (_) => {'id': '6b1e9c1c968bc6553d7415aa'});
      m = ConversationViewModel(roomId: pm);
      await m.open();
      expect(m.text.text, 'See you\nat eight');
      await m.send();
      expect(chat.draftOf(pm), isEmpty);
      m.dispose();
      await tick();
      expect(row(pm).previewKind, isNot(OcPreviewKind.draft));
    });

    test('changing a message does not touch the draft: it comes back after', () async {
      final s = await member();
      chat = locator<ChatService>();
      final now = DateTime.now().millisecondsSinceEpoch;
      await say(s, msg('e1', 'Row F', now, by: ana));
      final m = ConversationViewModel(roomId: pm);
      await m.open();
      m.text.text = 'half a thought';
      await tick(520);
      m.startEdit(chat.messages(pm).last);
      expect(m.text.text, 'Row F');
      m.cancelReply();
      expect(m.text.text, 'half a thought');
      m.dispose();
      expect(chat.draftOf(pm), 'half a thought');
    });

    test('signed out: nothing left', () async {
      await member();
      chat = locator<ChatService>();
      await chat.setDraft(pm, 'secret');
      await chat.signedOut();
      expect(chat.draftOf(pm), isEmpty);
      expect((await RoomMarkRepository().load()).drafts, isEmpty);
    });
  });

  test('mark as unread: a dot and the Unread tab until I open the chat; nothing is told to the other side', () async {
    final s = await member();
    chat = locator<ChatService>();
    await chat.markSeen(pm);
    expect(row(pm).isUnread, isFalse);
    final list = ChatListViewModel(), menus = locator<MenuService>() as FakeMenus;
    menus.next = 'unread';
    final before = s.server.calls.length;
    await list.rowActions(row(pm));
    expect((row(pm).unread, row(pm).marked), (0, true));
    expect(chat.rows(OcRoomFilter.unread).map((r) => r.room.id), contains(pm));
    expect(s.server.calls.length, before);
    final m = ConversationViewModel(roomId: pm);
    await m.open();
    expect(row(pm).isUnread, isFalse);
    m.dispose();
  });

  group('clear chat', () {
    test('its messages leave the phone and stay away when the server sends them again; new ones show; the chat keeps '
        'its place; saved ones stay', () async {
      final s = await member();
      chat = locator<ChatService>();
      final last = base, repo = locator<SyncService>().messages;
      await chat.setSaved(pm, chat.messages(pm).first, true);
      expect(chat.canClear(pm), isTrue);
      await chat.clearChat(pm);
      await settled();
      expect(chat.messages(pm), isEmpty);
      expect(await repo.inRoom(stored), isEmpty);
      expect(row(pm).ts, last, reason: 'it does not fall to the bottom');
      expect(chat.canClear(pm), isFalse);
      expect(chat.saved, hasLength(1));

      s.live.emit(fixture('hello_member.json'));   // (a reconnection brings the last 40 again)
      await settled();
      expect(chat.messages(pm), isEmpty);
      expect(await repo.inRoom(stored), isEmpty);
      expect(await chat.searchMessages('great'), isEmpty);

      await say(s, msg('n1', 'new one', last + 1000));
      expect(chat.messages(pm).map((x) => x.id), ['n1']);
      expect(row(pm).unread, 1);
    });

    test('in the backup: a restored phone stays cleared', () async {
      await member();
      chat = locator<ChatService>();
      await chat.setDraft(pm, 'later');
      await chat.clearChat(pm);
      final kept = await chat.phoneOnly();
      await member();
      chat = locator<ChatService>();
      expect(chat.messages(pm), isNotEmpty);
      await chat.addPhoneOnly(kept);
      await settled();
      expect(chat.messages(pm), isEmpty);
      expect(chat.draftOf(pm), 'later');
      expect(await locator<SyncService>().messages.inRoom(stored), isEmpty);
    });
  });

  group('pinned messages', () {
    test('the server\'s list when the chat opens (older than what the phone holds too); live pins and unpins follow; '
        'newest first, three at most; one deleted goes', () async {
      final s = await member();
      chat = locator<ChatService>();
      final b = base;
      s.server.on('/chat-api/pins', (_) => {
            'list': [msg('old', 'the address', b - 90000000, more: {'pin': 100})],
            'profiles': <String, Object?>{},
          });
      await chat.loadPinned(pm);
      expect(chat.pinnedMessages(pm).map((m) => m.id), ['old']);
      expect(chat.messages(pm).any((m) => m.id == 'old'), isFalse);
      for (var i = 1; i <= 3; i++) {
        await say(s, msg('p$i', 'pin $i', b + i, more: {'pin': 100 + i}));
      }
      expect(chat.pinnedMessages(pm).map((m) => m.id), ['p3', 'p2', 'p1']);
      await say(s, msg('p3', 'pin 3', b + 3, more: {'up': b + 50}));
      expect(chat.pinnedMessages(pm).map((m) => m.id), ['p2', 'p1', 'old']);
      await say(s, msg('p2', '', b + 2, more: {'deleted': true, 'up': b + 60}));
      expect(chat.pinnedMessages(pm).map((m) => m.id), ['p1', 'old']);
    });

    test('pin from the menu: shown at once, sent; refused: undone', () async {
      final s = await member();
      chat = locator<ChatService>();
      final m = ConversationViewModel(roomId: pm);
      final x = chat.messages(pm).first;
      expect(m.actions(x).map((a) => a.id), contains('pin'));
      await m.act(x, 'pin');
      expect(m.pinned.single.id, x.id);
      expect(s.server.calls.last.$1, '/chat-api/pin-message');
      expect((s.server.calls.last.$2['id'], s.server.calls.last.$2['on']), (x.id, true));
      expect(m.actions(chat.messages(pm).first).map((a) => a.id), contains('unpin'));
      s.server.fail('/chat-api/pin-message', 403, 'No');
      await m.act(chat.messages(pm).last, 'pin');
      expect(m.pinned.map((p) => p.id), [x.id]);
    });

    test('offline: it waits and is sent later', () async {
      final s = await member();
      chat = locator<ChatService>();
      s.server.on('/chat-api/pin-message', (_) => throw const OcError(status: 0));
      await chat.setPinned(chat.messages(pm).first, true);
      expect(chat.pinnedMessages(pm), hasLength(1));
      expect((await locator<SyncService>().outbox.all()).single.kind, OcOutboxKind.pin);
    });

    test('a member can not pin in the lounge', () async {
      await member();
      expect(locator<ChatService>().canPinIn('lounge'), isFalse);
      expect(locator<ChatService>().canPinIn('support'), isTrue);
    });
  });

  test('a change to an old message this phone does not hold leaves no hole in the history', () async {
    final s = await member();
    chat = locator<ChatService>();
    final first = chat.messages(pm).first.ts;
    await say(s, msg('far', 'long ago', first - 9000000, more: {'reactions': {'fire': {ben: true}}}));
    expect((await locator<SyncService>().messages.inRoom(stored)).any((m) => m.id == 'far'), isFalse);
    // (its page of history brings it, with what lies between)
    s.server.on('/chat-api/history', (_) => {
          'list': [msg('far', 'long ago', first - 9000000), msg('between', 'and then', first - 5000)],
          'more': false,
          'profiles': <String, Object?>{},
        });
    await chat.loadOlder(pm);
    await settled();
    expect(chat.messages(pm).take(2).map((m) => m.id), ['far', 'between']);
  });

  group('several messages', () {
    test('forwarded together, in the chat\'s order, in one call', () async {
      final s = await member();
      chat = locator<ChatService>();
      final m = ConversationViewModel(roomId: pm), all = chat.messages(pm);
      m.pick(all[2]);
      m.pick(all[0]);
      expect((m.picking, m.picked.length, m.canForwardPicked, m.canCopyPicked), (true, 2, true, true));
      await m.forwardPicked();
      expect(m.picking, isFalse);
      expect(s.nav.last, 'push ${Routes.forwardView}');
      s.server.on('/chat-api/forward', (_) => {'sent': 2, 'failed': <Object?>[]});
      await chat.forwardAll([all[0], all[2]], ['lounge']);
      expect(s.server.calls.last.$2['ids'], [all[0].id, all[2].id]);
      expect(s.server.calls.last.$2['to'], ['lounge']);
    });

    test('delete: for everyone only when all are mine; for me takes them off this phone', () async {
      final s = await member();
      chat = locator<ChatService>();
      final menus = locator<MenuService>() as FakeMenus;
      final m = ConversationViewModel(roomId: pm), all = chat.messages(pm);
      for (final x in all) {
        m.pick(x);
      }
      menus.next = 'hide';
      await m.deletePicked();
      expect(menus.shown.last.actions.map((a) => a.id), ['hide'], reason: 'some are the other person\'s');
      expect(chat.messages(pm), isEmpty);
      final now = DateTime.now().millisecondsSinceEpoch;
      await say(s, msg('x1', 'one', now + 1, by: ana));
      await say(s, msg('x2', 'two', now + 2, by: ana));
      for (final x in chat.messages(pm)) {
        m.pick(x);
      }
      menus.next = 'delete';
      await m.deletePicked();
      expect(menus.shown.last.actions.map((a) => a.id), ['hide', 'delete']);
      expect(s.server.calls.where((c) => c.$1 == '/chat-api/remove').map((c) => c.$2['id']), ['x1', 'x2']);
      expect(chat.messages(pm), isEmpty);
    });

    test('30 at most', () async {
      final s = await member();
      chat = locator<ChatService>();
      final b = base;
      for (var i = 0; i < 32; i++) {
        s.live.emit({'type': 'msg', 'm': msg('m$i', 'n $i', b + i + 1)});
      }
      await settled();
      final m = ConversationViewModel(roomId: pm);
      chat.messages(pm).forEach(m.pick);
      expect(m.picked, hasLength(ConversationViewModel.maxPicked));
    });
  });

  test('voice speed: 1 → 1.5 → 2 → 1, kept for the next time', () async {
    await member();
    final media = locator<MediaService>();
    expect(media.speed, 1);
    await media.nextSpeed();
    expect(media.speed, 1.5);
    expect(FakeMedia().speed, 1.5, reason: 'after a restart too');
    await media.nextSpeed();
    await media.nextSpeed();
    expect(media.speed, 1);
  });

  group('link previews', () {
    test('the team writes a link: the preview comes, goes with the message; ✕ leaves it out', () async {
      final s = await member(team: true);
      chat = locator<ChatService>();
      s.server.on('/chat-api/link-preview', (b) => {'preview': {'url': '${b['url']}/', 'title': 'A page', 'site': 'a.example'}});
      s.server.on('/chat-api/send', (_) => {'id': '6b1e9c1c968bc6553d7415ab'});
      final m = ConversationViewModel(roomId: 'lounge');
      await m.open();
      m.text.text = 'read https://a.example today';
      await tick(650);
      expect(m.link?.title, 'A page');
      await m.send();
      final sent = s.server.calls.lastWhere((c) => c.$1 == '/chat-api/send').$2;
      expect((sent['text'], sent['preview']), ('read https://a.example today', 'https://a.example'));
      expect(m.link, isNull);
      expect(chat.messages('lounge').last.preview?.title, 'A page');

      m.text.text = 'again https://a.example now';
      await tick(650);
      m.removeLink();
      await m.send();
      expect(s.server.calls.lastWhere((c) => c.$1 == '/chat-api/send').$2.containsKey('preview'), isFalse);
      m.dispose();
    });

    test('a member: in a private chat, with or without https://; nothing is asked elsewhere', () async {
      final s = await member();
      s.server.on('/chat-api/link-preview', (b) => {'preview': {'url': '${b['url']}/', 'title': 'A page'}});
      final m = ConversationViewModel(roomId: pm);
      await m.open();
      m.text.text = 'read a-page.com';
      for (var i = 0; i < 80 && m.link == null; i++) {
        await tick(50);
      }
      expect(s.server.calls.last.$2['url'], 'https://a-page.com');
      expect(m.link?.title, 'A page');
      m.dispose();
      final asked = s.server.paths.where((p) => p == '/chat-api/link-preview').length;
      final l = ConversationViewModel(roomId: 'lounge');
      await l.open();
      l.text.text = 'https://a.example';
      await tick(650);
      expect(s.server.paths.where((p) => p == '/chat-api/link-preview').length, asked);
      l.dispose();
    });

    testWidgets('a link in a message can be tapped; the words around it can not', (w) async {
      final to = <String>[];
      await w.pumpWidget(MaterialApp(
        theme: OcTheme.build(ocPalettes.values.first, OcStyle.values.first),
        home: Scaffold(body: OcBubble(mine: false, text: 'bbc.com/sport today @Ana', mentions: const ['Ana'], highlight: 'sport', onLink: to.add)),
      ));
      final box = w.getRect(find.text('bbc.com/sport today @Ana'));
      await w.tapAt(box.centerLeft + const Offset(20, 0));
      expect(to, ['bbc.com/sport']);
      await w.tapAt(box.centerRight - const Offset(8, 0));
      expect(to, hasLength(1));
    });
  });

  testWidgets('on screen: the pinned bar, the link card, and picking by tapping rows; back leaves the selection first', (w) async {
    w.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(w.view.reset);
    late Env s;
    await w.runAsync(() async {
      s = await member();
      final b = base;
      s.server.on('/chat-api/pins', (_) => {'list': [msg('q1', 'the address', b + 1, more: {'pin': 9})], 'profiles': <String, Object?>{}});
      await say(s, msg('q1', 'the address', b + 1, more: {'pin': 9}));
      await say(s, msg('q2', 'https://a.example', b + 2, more: {'preview': {'url': 'https://a.example', 'title': 'A page', 'desc': 'Its words', 'site': 'a.example'}}));
    });
    await w.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes.values.first, OcStyle.values.first), home: const ConversationView(roomId: pm)));
    await w.runAsync(() => tick(50));
    await w.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('pinned-bar')), findsOneWidget);
    expect(find.text('the address'), findsNWidgets(2));
    expect(find.byKey(const Key('link-card')), findsOneWidget);
    await w.longPress(find.text('the address').last);
    await w.pump(const Duration(seconds: 1));
    await w.pump(const Duration(seconds: 1));
    await w.tap(find.text(t('app.select')));
    await w.pump(const Duration(seconds: 1));
    await w.pump(const Duration(seconds: 1));
    await w.pump();   // (the choice counts once the menu is gone)
    expect(find.text(t('app.selectedN', {'n': 1})), findsOneWidget);
    expect(find.byType(OcSelectBar), findsOneWidget);
    expect(find.byType(OcComposer), findsNothing);
    await w.tap(find.byKey(const Key('pick-q2')));
    await w.pump();
    expect(find.text(t('app.selectedN', {'n': 2})), findsOneWidget);
    await w.binding.handlePopRoute();
    await w.pump();
    expect(find.byType(OcSelectBar), findsNothing);
    expect(find.byType(ConversationView), findsOneWidget);
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 3));
  });
}
