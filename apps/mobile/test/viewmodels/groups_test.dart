import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/group_info/group_info_view.dart';
import 'package:talkbie/ui/views/group_info/group_info_viewmodel.dart';
import 'package:talkbie/ui/views/invite_link/invite_link_viewmodel.dart';
import 'package:talkbie/ui/views/room_members/room_members_viewmodel.dart';
import 'package:talkbie/services/page_note_service.dart';
import 'package:talkbie/ui/views/invite_link/invite_link_view.dart';
import 'package:talkbie/ui/views/invite_people/invite_people_view.dart';
import 'package:talkbie/ui/views/join_link/join_link_view.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_viewmodel.dart';
import 'package:talkbie/ui/views/find_groups/find_groups_viewmodel.dart';
import 'package:talkbie/ui/views/join_questions/join_questions_view.dart';
import 'package:talkbie/ui/views/join_questions/join_questions_viewmodel.dart';
import 'package:talkbie/ui/views/remove_room/remove_room_view.dart';
import 'package:talkbie/ui/views/remove_room/remove_room_viewmodel.dart';
import 'package:talkbie/ui/views/room_form/room_form_view.dart';
import 'package:talkbie/ui/views/room_form/room_form_viewmodel.dart';
import 'package:talkbie/ui/views/room_members/room_members_view.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';
const gid = 'abcabcabcabcabcabcabcabc', other = 'defdefdefdefdefdefdefdef', apartId = 'aaaabbbbccccddddeeeeffff';
String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);

Map<String, Object?> group(String id, {String status = 'member', bool owner = true, List<Map<String, Object?>> questions = const []}) => {
      'id': id, 'name': 'Away Days', 'description': 'Coach trips', 'rules': 'Be on time', 'kind': 'group', 'join': 'request',
      'gradient': 'linear-gradient(135deg, #3e63dd, #8e4ec6)', 'photo': null, 'members': 3, 'status': status, 'canRead': true,
      'canPost': status == 'member', 'isAdmin': owner, 'isOwner': owner, 'owned': true, 'media': {'view': 'members', 'save': true},
      'vis': 'public', 'preview': true, 'forward': true, 'questions': questions, 'answered': true, 'bannedWords': ['spoiler'],
    };

const questions = [
  {'id': 'q1', 'text': 'Which block?', 'kind': 'choice', 'options': ['A', 'B'], 'required': true, 'badge': 'everyone'},
  {'id': 'q2', 'text': 'Who invited you?', 'kind': 'text', 'options': <String>[], 'required': false, 'badge': 'none'},
];

/// what an invite link leads to
Map<String, Object?> invited({String kind = 'group', bool joined = false, bool e2ee = false, String description = 'Coach trips to every away game', String rules = 'Be on time'}) =>
    {'id': other, 'name': 'Away Days', 'description': description, 'rules': rules, 'kind': kind, 'photo': null, 'gradient': 'linear-gradient(135deg, #3e63dd, #8e4ec6)', 'members': 24, 'e2ee': e2ee, 'joined': joined};

Future<FakeServer> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  final hello = fixture('hello_member.json')..['groups'] = [group(gid), group(other, status: 'none', owner: false, questions: questions), group(apartId, owner: false)];
  s.live.emit(hello);
  s.server.on('/chat-api/groups', (_) => {'ok': true, 'groups': hello['groups'], 'gMsgs': <String, Object?>{}, 'profiles': <String, Object?>{}});
  s.server.on('/chat-api/room-info', (_) => {'ok': true, 'id': gid, 'name': 'Away Days', 'description': 'Coach trips', 'rules': 'Be on time', 'kind': 'group', 'join': 'request', 'createdAt': '2026-12-01T00:00:00Z',
        'members': [{'uid': ben, 'role': 'member'}, {'uid': ana, 'role': 'owner'}], 'profiles': <String, Object?>{}});
  s.server.on('/chat-api/room-members', (_) => {'ok': true, 'owner': ana, 'profiles': <String, Object?>{}, 'questions': questions, 'list': [
        {'uid': ana, 'status': 'member', 'admin': true, 'owner': true},
        {'uid': ben, 'status': 'member', 'admin': false, 'owner': false},
        {'uid': '6b1e9be452f3730f6bbe9c00', 'status': 'requested', 'admin': false, 'owner': false, 'answers': {'q1': 'A'}},
      ]});
  s.server.on('/chat-api/room-invite', (_) => {'ok': true, 'token': 'tok123'});
  s.server.on('/chat-api/join-look', (_) => {'ok': true, 'room': invited()});
  return s.server;
}

void main() {
  test('group info, members and invite link: kept on the phone, shown at once next time, even offline (no error)', () async {
    final server = await member();
    // first open: from the server, kept on the phone
    final info1 = GroupInfoViewModel(groupId: gid);
    await info1.load();
    final members1 = RoomMembersViewModel(groupId: gid);
    await members1.load();
    final link1 = InviteLinkViewModel(groupId: gid);
    await link1.load();
    expect((info1.members.length, members1.members.length, link1.token), (2, 2, 'tok123'));
    await pumpEventQueue();
    // later, offline: the kept answers, and no error shown
    server.fail('/chat-api/room-info', 0, 'offline');
    server.fail('/chat-api/room-members', 0, 'offline');
    server.fail('/chat-api/room-invite', 0, 'offline');
    locator<PageNoteService>().last = null;
    final info2 = GroupInfoViewModel(groupId: gid);
    await info2.load();
    final members2 = RoomMembersViewModel(groupId: gid);
    await members2.load();
    final link2 = InviteLinkViewModel(groupId: gid);
    await link2.load();
    expect(info2.members.map((r) => r.uid), info1.members.map((r) => r.uid));
    expect(members2.members.map((r) => r.uid), members1.members.map((r) => r.uid));
    expect(members2.requests, hasLength(1));
    expect((link2.loaded, link2.token), (true, 'tok123'));
    expect(info2.failed, isFalse);
    expect(locator<PageNoteService>().last, isNull, reason: 'offline with a kept copy: nothing to complain about');
  });

  test('create: checks name and questions, then sends every field', () async {
    final server = await member();
    server.on('/chat-api/room-create', (_) => {'ok': true, 'id': 'newroom123newroom123new1'});
    final m = RoomFormViewModel()..field('name').text = 'A';
    m.addQuestion();
    await m.save();
    expect(m.errors['name'], t('rooms.err.name'));
    expect(m.errors.keys.where((k) => k.endsWith('.text')), isNotEmpty);
    m.field('name').text = 'Kigoma Stars Watch Party';
    final q = m.questions.single;
    m.field('${q.key}.text').text = 'Which block?';
    m.field('${q.key}.options').text = 'A\nB\nB';
    await m.save();
    expect(m.errors['${q.key}.options'], isNotNull, reason: 'choices must be different');
    m.field('${q.key}.options').text = 'A\nB';
    m.field('words').text = 'spoiler, cheat\nscam';
    m.set(() => m.join = ApiGroupJoin.invite);
    await m.save();
    final body = server.calls.lastWhere((c) => c.$1 == '/chat-api/room-create').$2;
    expect(body['name'], 'Kigoma Stars Watch Party');
    expect(body['join'], 'invite');
    expect(body['bannedWords'], ['spoiler', 'cheat', 'scam']);
    expect((body['questions'] as List).single, {'text': 'Which block?', 'kind': 'choice', 'options': ['A', 'B'], 'required': true, 'badge': 'none'});
  });

  test('a group that keeps members apart: members open only themselves and the team; admins open everyone', () async {
    await member();
    final apart = ConversationViewModel(roomId: OcRoomIds.group(apartId)); // a plain member there, contact not set = off
    expect(apart.room?.group, isNotNull);
    expect(apart.canOpenAuthor(ben), isFalse);
    expect(apart.canOpenAuthor(ana), isTrue, reason: 'myself');
    expect(ConversationViewModel(roomId: OcRoomIds.group(gid)).canOpenAuthor(ben), isTrue, reason: 'I am its admin');
  });

  test('group info: members kept apart → the note, and the count of all members', () async {
    final server = await member();
    server.on('/chat-api/room-info', (_) => {'ok': true, 'id': other, 'name': 'Away Days', 'description': '', 'rules': '', 'kind': 'group', 'join': 'request', 'createdAt': '2026-12-01T00:00:00Z',
          'members': [{'uid': ana, 'role': 'owner'}], 'profiles': <String, Object?>{}, 'count': 12, 'contact': false});
    final info = GroupInfoViewModel(groupId: other);
    await info.load();
    expect(info.membersHidden, isTrue);
    expect(info.members, hasLength(1));
  });

  test('my lists hold only my groups; the others are under Find groups, found by name', () async {
    await member();
    final list = ChatListViewModel();
    expect(list.groupRows.map((r) => r.room.group!.id), isNot(contains(other)), reason: 'not joined: not on my list');
    expect(list.groupRows.map((r) => r.room.group!.id), contains(gid));
    final find = FindGroupsViewModel(channels: false);
    expect(find.found.map((g) => g.id), [other]);
    find.query.text = 'away';
    expect(find.found, hasLength(1));
    find.query.text = 'nothing like it';
    expect(find.found, isEmpty);
    expect(FindGroupsViewModel(channels: true).hasAny, isFalse);
  });

  test('members can message each other: off unless the creator turns it on; not sent for a channel', () async {
    final server = await member();
    server.on('/chat-api/room-create', (_) => {'ok': true, 'id': 'newroom123newroom123new1'});
    final m = RoomFormViewModel()..field('name').text = 'Kigoma Stars Watch Party';
    expect(m.contact, isFalse);
    await m.save();
    expect(server.calls.lastWhere((c) => c.$1 == '/chat-api/room-create').$2['contact'], isFalse);
    final on = RoomFormViewModel()..field('name').text = 'Kigoma Stars Friends';
    on.set(() => on.contact = true);
    await on.save();
    expect(server.calls.lastWhere((c) => c.$1 == '/chat-api/room-create').$2['contact'], isTrue);
    final channel = RoomFormViewModel(channel: true)..field('name').text = 'Kigoma Stars News';
    await channel.save();
    expect(server.calls.lastWhere((c) => c.$1 == '/chat-api/room-create').$2.containsKey('contact'), isFalse);
  });

  test('create an encrypted group: only by request / invite and not public; preview off; sent as e2ee', () async {
    final server = await member();
    server.on('/chat-api/room-create', (_) => {'ok': true, 'id': 'newroom123newroom123new1'});
    final m = RoomFormViewModel()..field('name').text = 'Inner Circle';
    expect(m.e2eeAllowed, isFalse, reason: 'open and public by default');
    m.set(() => m.e2ee = true);
    expect(m.e2ee, isFalse);
    m.set(() {
      m.join = ApiGroupJoin.invite;
      m.visibility = ApiGroupVis.members;
    });
    m.set(() => m.e2ee = true);
    expect(m.e2ee, isTrue);
    expect(m.preview, isFalse);
    // made public again: encryption is turned off
    m.set(() => m.visibility = ApiGroupVis.public);
    expect(m.e2ee, isFalse);
    m.set(() => m.visibility = ApiGroupVis.hidden);
    m.set(() => m.e2ee = true);
    await m.save();
    final body = server.calls.lastWhere((c) => c.$1 == '/chat-api/room-create').$2;
    expect(body['e2ee'], isTrue);
    expect(body['preview'], isFalse);
    expect(body['join'], 'invite');
  });

  test('settings: start from the room; save sends all fields and the new colours', () async {
    final server = await member();
    server.on('/chat-api/room-update', (_) => {'ok': true});
    server.on('/chat-api/room-color', (_) => {'ok': true});
    final m = RoomFormViewModel(groupId: gid);
    expect(m.value('name'), 'Away Days');
    expect(m.value('words'), 'spoiler');
    m.set(() => m.gradient = 'linear-gradient(135deg, #12a594, #0091ff)');
    await m.save();
    final body = server.calls.firstWhere((c) => c.$1 == '/chat-api/room-update').$2;
    expect(body.keys, containsAll(['id', 'name', 'description', 'rules', 'kind', 'join', 'visibility', 'preview', 'forward', 'questions', 'bannedWords']));
    expect(server.paths, contains('/chat-api/room-color'));
  });

  test('join questions: the required one must be answered; answers are sent with the join', () async {
    final server = await member();
    server.on('/chat-api/group-join', (_) => {'ok': true, 'status': 'requested'});
    final m = JoinQuestionsViewModel(groupId: other);
    await m.send();
    expect(m.errors['q1'], t('rooms.err.q.required'));
    m.pick('q1', 'B');
    m.field('q2').text = 'Kofi';
    await m.send();
    expect(server.calls.lastWhere((c) => c.$1 == '/chat-api/group-join').$2, {'id': other, 'answers': {'q1': 'B', 'q2': 'Kofi'}});
    expect(m.badgeNote(m.questions.first), t('app.badgeEveryone'));
  });

  test('an admin who has not answered the questions can still write (the server says canPost)', () async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
    await locator<ConfigService>().load();
    await locator<SessionService>().restore();
    locator<ChatService>().attach();
    final hello = fixture('hello_member.json')..['groups'] = [group(gid, questions: questions)..['answered'] = false];
    s.live.emit(hello);
    expect(locator<ChatService>().gate('g:$gid'), isNull);
    expect(locator<ChatService>().realName(ana), 'Ana Test');
  });

  test('delete needs the room name typed', () async {
    await member();
    final m = RemoveRoomViewModel(groupId: gid)..pick(ApiRoomRemoveInputMode.delete);
    expect(m.nameMatches, isFalse);
    m.field('name').text = 'Away Days';
    expect(m.nameMatches, isTrue);
  });

  testWidgets('every group screen builds in every style, light and night', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await member();
    });
    final screens = <Widget>[
      const GroupInfoView(groupId: gid),
      const GroupInfoView(groupId: other),
      const JoinQuestionsView(groupId: other),
      const RoomFormView(),
      const RoomFormView(groupId: gid),
      const RoomMembersView(groupId: gid),
      const InvitePeopleView(groupId: gid),
      const InviteLinkView(groupId: gid),
      const JoinLinkView(token: 'tok123'),
      const RemoveRoomView(groupId: gid),
    ];
    for (final palette in [ocDefaultPalette, ocPalettes[ocDefaultPalette]!.nightId!]) {
      for (final style in OcStyle.values) {
        for (final s in screens) {
          await tester.pumpWidget(MediaQuery(
            data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
            child: MaterialApp(theme: OcTheme.build(ocPalettes[palette]!, style), home: s),
          ));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '${s.runtimeType} $palette ${style.id}');
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
