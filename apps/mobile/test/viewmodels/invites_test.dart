// An invitation to a group or a channel is a card in the private chat with who sent it, and a link finds its preview before
// it goes (owner, 2027-01-02).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_view.dart';
import 'package:talkbie/ui/views/conversation/conversation_view.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/views/group_info/group_info_view.dart';
import 'package:talkbie/ui/views/group_info/group_info_viewmodel.dart';
import 'package:talkbie/ui/views/requests/requests_view.dart';
import 'package:talkbie/ui/views/requests/requests_viewmodel.dart';

import '../helpers/oc_test_services.dart';
import '../tool/render_store_test.dart' show loadFonts;

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2', cleo = '6b1e9be452f3730f6bbe9c11', pm = 'pm:$ben';
const gid = 'abcabcabcabcabcabcabcabc', chid = 'abcabcabcabcabcabcabcabd', mid = '6b1e9c1c968bc6553d742001', cmid = '6b1e9c1c968bc6553d742002';

Map<String, Object?> place(String id, String status, {String kind = 'group', String name = 'Hillside Neighbours', String? by = ben, List<Object?> questions = const []}) => {
      'id': id, 'name': name, 'description': 'The street, the gate and the garden.', 'rules': '', 'kind': kind, 'join': 'invite', 'gradient': 'linear-gradient(135deg, #3e63dd, #8e4ec6)', 'photo': null,
      'members': 12, 'status': status, 'canRead': status == 'member', 'canPost': status == 'member' && kind == 'group', 'isAdmin': false, 'isOwner': false, 'owned': true, 'media': {'view': 'members', 'save': true},
      'vis': 'hidden', 'preview': false, 'forward': true, 'contact': false, 'questions': questions, 'answered': true, if (status == 'invited') 'invitedBy': ?by,
    };
Map<String, Object?> msg(String id, String by, String gid, {String kind = 'group', String name = 'Hillside Neighbours'}) => {
      'id': id, 'by': by, 'text': 'You’re invited to join $name.', 'ts': 1797168156300 + int.parse(id.substring(20), radix: 16), 'room': 'pm:${ana}_$ben', 'reply': null, 'reactions': <String, Object?>{},
      'invite': {'id': gid, 'name': name, 'kind': kind, 'gradient': 'linear-gradient(135deg, #3e63dd, #8e4ec6)'},
    };

late FakeServer server;
late FakeNavigation nav;
late FakeLive live;
ChatService get chat => locator<ChatService>();
String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);

Future<void> phone({List<Map<String, Object?>> groups = const [], List<Map<String, Object?>> messages = const []}) async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  server = s.server;
  nav = s.nav;
  live = s.live;
  final french = Platform.environment['FRENCH'];
  if (french != null) server.on('/chat-api/config', (_) => jsonDecode(File(french).readAsStringSync()) as Map<String, Object?>);
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  chat.attach();
  final h = fixture('hello_member.json');
  (h['profiles'] as Map)[cleo] = <String, Object?>{'name': 'Cleo Test', 'color': '#2F6FE0', 'gradient': 'linear-gradient(135deg, #2F6FE0, #7CC242)'};
  ((h['pmMsgs'] as Map)[ben] as List).addAll(messages);
  h['groups'] = groups;
  h['gMsgs'] = <String, Object?>{};
  live.emit(h);
  await settled();
  for (final p in ['receipt', 'presence']) {
    server.on('/chat-api/$p', (_) => {'ok': true});
  }
}

Future<void> groupsAre(List<Map<String, Object?>> g) async {
  server.on('/chat-api/groups', (_) => {'ok': true, 'groups': g, 'gMsgs': <String, Object?>{}, 'profiles': <String, Object?>{}});
  await chat.refreshGroups();
  server.calls.clear();
  nav.log.clear();
}

final Key _shot = UniqueKey();
Future<void> show(WidgetTester tester, Widget page, {double text = 1, String? palette, OcStyle? style}) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(RepaintBoundary(
    key: _shot,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: OcTheme.build(ocPalettes[palette ?? ocDefaultPalette]!, style ?? OcStyle.values.first),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: child!),
      home: page,
    ),
  ));
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 600));
  }
}

Future<void> shoot(WidgetTester tester, String name) async {
  final out = Platform.environment['SHOTS'];
  if (out == null) return;
  await tester.runAsync(() async {
    final img = await tester.renderObject<RenderRepaintBoundary>(find.byKey(_shot)).toImage(pixelRatio: 1.5);
    File('$out/$name.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  });
}

Future<void> close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

void screen(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('an invitation', () {
    test('its card: Join while it can be joined, then what there is to do; a channel in its own words', () async {
      await phone(groups: [place(gid, 'invited')], messages: [msg(mid, ben, gid)]);
      final m = ConversationViewModel(roomId: pm);
      await m.open();
      final x = chat.messages(pm).last;
      for (final (status, action, acts) in [('invited', 'groups.join', true), ('member', 'invite.open', true), ('requested', 'groups.requestedShort', true), ('none', 'invite.view', true)]) {
        await groupsAre([place(gid, status)]);
        final i = m.inviteOf(x);
        expect([i.name, i.action, i.tap != null, i.lines.first], ['Hillside Neighbours', t(action), acts, t('invite.label')], reason: status);
        expect(i.lines, hasLength(2), reason: 'how many are in it');
      }
      await groupsAre([]);
      expect([m.inviteOf(x).action, m.inviteOf(x).tap, m.inviteOf(x).open, m.inviteOf(x).name], [t('invite.over'), null, null, 'Hillside Neighbours'], reason: 'taken back, or the group is gone');
      // what I sent: nothing to join
      await groupsAre([place(gid, 'member')]);
      expect(m.inviteOf(ApiMessage.fromJson(msg(mid, ana, gid))).action, t('invite.view'));
      // a channel
      await groupsAre([place(chid, 'member', kind: 'channel')]);
      final c = m.inviteOf(ApiMessage.fromJson(msg(cmid, ben, chid, kind: 'channel')));
      expect([c.lines.first, c.action], [t('invite.label.channel'), t('invite.open.channel')]);
      m.dispose();
    });

    test('Join: joins and opens the chat over this one; its questions first when it asks some', () async {
      await phone(groups: [place(gid, 'invited')], messages: [msg(mid, ben, gid)]);
      final m = ConversationViewModel(roomId: pm);
      await m.open();
      await groupsAre([place(gid, 'invited')]);
      server.on('/chat-api/group-join', (_) => {'ok': true, 'status': 'member'});
      await m.acceptInvite(gid);
      expect(server.paths, contains('/chat-api/group-join'));
      expect(nav.log, ['push ${Routes.conversationView}']);
      await groupsAre([place(gid, 'invited', questions: [{'id': 'q1', 'text': 'Which block?', 'kind': 'text', 'options': <String>[], 'required': true, 'badge': 'none'}])]);
      await m.acceptInvite(gid);
      expect(server.paths, isNot(contains('/chat-api/group-join')));
      expect(nav.log, ['push ${Routes.joinQuestionsView}']);
      m.dispose();
    });

    test('the group is on no list before I join; the invitation counts as unread in its chat and says what it is', () async {
      await phone(groups: [place(gid, 'invited'), place(chid, 'invited', kind: 'channel')]);
      live.emit({'type': 'msg', 'm': {...msg(mid, ben, gid), 'ts': DateTime.now().millisecondsSinceEpoch}});
      await settled();
      for (final f in OcRoomFilter.values) {
        expect(chat.rows(f).where((r) => r.room.group != null), isEmpty, reason: '$f');
      }
      final row = chat.rows(OcRoomFilter.all).firstWhere((r) => r.room.id == pm);
      expect(row.isUnread, isTrue);
      expect(chat.messagePreview(chat.messages(pm).last), '${t('invite.label')}: Hillside Neighbours');
      expect(ChatService.isCard(chat.messages(pm).last), isTrue);
      // (the channel has no message on this phone: it waits with the requests)
      expect(chat.invites.map((g) => g.id), [chid]);
      await groupsAre([place(gid, 'member'), place(chid, 'invited', kind: 'channel')]);
      expect(chat.rows(OcRoomFilter.all).map((r) => r.room.id), contains('g:$gid'));
    });

    test('from someone I don’t chat with: with the requests, where I join or refuse', () async {
      await phone(groups: [place(gid, 'invited', by: cleo)]);
      final m = RequestsViewModel();
      expect(m.invites.map((g) => m.invitedBy(g)), [t('invite.from', {'name': 'Cleo Test'})]);
      server
        ..on('/chat-api/group-leave', (_) => {'ok': true})
        ..on('/chat-api/groups', (_) => {'ok': true, 'groups': <Object?>[], 'gMsgs': <String, Object?>{}, 'profiles': <String, Object?>{}});
      await m.refuse(m.invites.single);
      expect(server.paths, contains('/chat-api/group-leave'));
      expect(m.invites, isEmpty);
      await groupsAre([place(gid, 'invited', by: cleo)]);
      server.on('/chat-api/group-join', (_) => {'ok': true, 'status': 'member'});
      await m.join(m.invites.single);
      expect(nav.log, ['push ${Routes.conversationView}']);
      // and from the group's page
      await groupsAre([place(gid, 'invited', by: cleo)]);
      final g = GroupInfoViewModel(groupId: gid);
      expect(g.invited, isTrue);
      await g.decline();
      expect(nav.log.last, startsWith('back'));
    });

    testWidgets('on the screen: the card, Join under it, a tap joins', (tester) async {
      screen(tester);
      await tester.runAsync(() => phone(groups: [place(gid, 'invited')], messages: [msg(mid, ben, gid)]));
      server.on('/chat-api/group-join', (_) => {'ok': true, 'status': 'member'});
      await show(tester, const ConversationView(roomId: pm));
      expect(find.byKey(const Key('invite-$mid')), findsOneWidget);
      expect(find.textContaining('You’re invited'), findsNothing, reason: 'the words are for older apps');
      nav.log.clear();
      await tester.tap(find.byKey(const Key('invite-do-$mid')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(seconds: 1));
      expect(server.paths, contains('/chat-api/group-join'));
      // anywhere on the bubble, its edges and the empty line of the time too: the group's page; its chat once I'm in it
      final card = tester.getRect(find.byKey(const Key('invite-$mid'))), join = tester.getRect(find.byKey(const Key('invite-do-$mid')));
      final places = [card.center, card.topLeft - const Offset(8, 6), card.topRight + const Offset(6, 2), Offset(card.right + 4, join.center.dy), Offset(card.right - 60, join.bottom + 1)];
      for (final (status, page) in [('invited', Routes.groupInfoView), ('member', Routes.conversationView)]) {
        await tester.runAsync(() => groupsAre([place(gid, status)]));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        for (final at in places) {
          nav.log.clear();
          await tester.tapAt(at);
          await tester.pump(const Duration(milliseconds: 20));
          expect(nav.log, ['push $page'], reason: '$status $at');
        }
      }
      await tester.runAsync(() => groupsAre([]));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      nav.log.clear();
      await tester.tapAt(card.center);
      await tester.pump(const Duration(seconds: 1));
      expect(nav.log, isEmpty, reason: 'it no longer works');
      await close(tester);
    });
  });

  group('the preview of a link', () {
    Future<ConversationViewModel> open() async {
      await phone();
      server.on('/chat-api/send', (_) => {'id': mid});
      final m = ConversationViewModel(roomId: pm);
      await m.open();
      return m;
    }

    Map<String, Object?> sent() => server.calls.lastWhere((c) => c.$1 == '/chat-api/send').$2;
    int asked() => server.paths.where((p) => p == '/chat-api/link-preview').length;
    Future<void> wait(bool Function() until) async {
      for (var i = 0; i < 80 && !until(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      expect(until(), isTrue);
    }

    test('pasted: looked for at once, and the site is said meanwhile; ✕ stops it', () async {
      final m = await open();
      final answer = Completer<void>();
      server
        ..slow = answer.future
        ..on('/chat-api/link-preview', (b) => {'preview': {'url': b['url'], 'title': 'A page'}});
      m.text.text = 'https://www.a-page.com/one';
      await wait(() => m.linkLooking != null);
      expect([m.linkLooking, m.link], ['a-page.com', null]);
      answer.complete();
      await wait(() => m.link != null);
      expect([m.linkLooking, m.link?.title], [null, 'A page']);
      final late = Completer<void>();
      server.slow = late.future;
      m.text.text = 'https://b-page.com';
      await wait(() => m.linkLooking != null);
      m.removeLink();
      late.complete();
      await settled();
      expect([m.linkLooking, m.link], [null, null], reason: 'it comes after the ✕: not shown');
      await m.send();
      await settled();
      expect(sent().containsKey('preview'), isFalse);
      m.dispose();
    });

    test('sent before it came: the message takes it along', () async {
      final m = await open();
      server.on('/chat-api/link-preview', (_) => {'preview': {'url': 'https://a-page.com', 'title': 'A page', 'image': 'data:image/webp;base64,AAAA', 'w': 300, 'h': 200}});
      m.text.text = 'look a-page.com';
      await m.send();
      await wait(() => server.paths.contains('/chat-api/send'));
      expect([sent()['text'], sent()['preview'], sent().containsKey('link')], ['look a-page.com', 'https://a-page.com', false]);
      await wait(() => chat.messages(pm).last.preview != null);
      expect(chat.messages(pm).last.preview?.image, startsWith('data:'), reason: 'on my phone too');
      m.dispose();
    });

    test('a page without one: the link goes alone, and it isn’t asked twice; a refusal doesn’t hold the message', () async {
      final m = await open();
      server.on('/chat-api/link-preview', (_) => {'preview': null});
      m.text.text = 'https://none.com';
      await wait(() => asked() == 1 && m.linkLooking == null);
      await m.send();
      await settled();
      expect([asked(), sent()['text'], sent().containsKey('preview')], [1, 'https://none.com', false]);
      server.on('/chat-api/link-preview', (_) => throw const OcError(status: 429, message: 'slowly', path: '/chat-api/link-preview'));
      m.text.text = 'https://slow.com';
      await m.send();
      await wait(() => sent()['text'] == 'https://slow.com');
      m.dispose();
    });
  });

  testWidgets('everything fits, at every size of text and in every style', (tester) async {
    screen(tester);
    final out = Platform.environment['SHOTS'];
    await tester.runAsync(loadFonts);   // (the stand-in font is much wider than ours)
    await tester.runAsync(() => phone(
          groups: [
            place(gid, 'invited'), place(chid, 'member', kind: 'channel', name: 'Bread news'),
            place('abcabcabcabcabcabcabcabe', 'invited', by: cleo, name: 'Saturday football at the old stadium, everyone welcome'),
            place('abcabcabcabcabcabcabcabf', 'invited', by: cleo, kind: 'channel', name: 'Kimironko market'),
          ],
          messages: [msg(mid, ben, gid), msg(cmid, ben, chid, kind: 'channel', name: 'Bread news'), msg('6b1e9c1c968bc6553d742003', ana, chid, kind: 'channel', name: 'Bread news'), msg('6b1e9c1c968bc6553d742004', ben, 'abcabcabcabcabcabcabcaaa', name: 'Old group')],
        ));
    final hold = Completer<void>();
    server.on('/chat-api/link-preview', (_) => {'preview': null});
    final night = ocPalettes[ocDefaultPalette]!.nightId!;
    for (final (name, page) in <(String, Widget)>[
      ('chat', const ConversationView(roomId: pm)), ('requests', const RequestsView()), ('list', const ChatListView()), ('group', const GroupInfoView(groupId: gid)),
    ]) {
      for (final (look, palette, text) in [('day', ocDefaultPalette, 1.0), ('night', night, 1.0), ('big', ocDefaultPalette, 2.0)]) {
        for (final style in out != null || name != 'chat' ? [OcStyle.values.first] : OcStyle.values) {
          await show(tester, page, text: text, palette: palette, style: style);
          expect(tester.takeException(), isNull, reason: '$name $look ${style.id}');
          await shoot(tester, '$name-$look');
          if (name == 'chat') {
            server.slow = hold.future;
            await tester.enterText(find.byType(EditableText).last, 'https://www.bbc.com/sport');
            await tester.pump(const Duration(milliseconds: 50));
            await tester.pump(const Duration(milliseconds: 700));
            expect(find.byKey(const Key('link-looking')), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'looking $look ${style.id}');
            await shoot(tester, 'looking-$look');
            await tester.enterText(find.byType(EditableText).last, '');
            server.slow = null;
            await tester.pump(const Duration(seconds: 1));
          }
        }
      }
    }
    hold.complete();
    await close(tester);
  });
}
