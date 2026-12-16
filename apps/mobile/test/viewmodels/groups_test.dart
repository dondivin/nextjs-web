import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/group_info/group_info_view.dart';
import 'package:oddsclub/ui/views/invite_link/invite_link_view.dart';
import 'package:oddsclub/ui/views/invite_people/invite_people_view.dart';
import 'package:oddsclub/ui/views/join_link/join_link_view.dart';
import 'package:oddsclub/ui/views/join_questions/join_questions_view.dart';
import 'package:oddsclub/ui/views/join_questions/join_questions_viewmodel.dart';
import 'package:oddsclub/ui/views/remove_room/remove_room_view.dart';
import 'package:oddsclub/ui/views/remove_room/remove_room_viewmodel.dart';
import 'package:oddsclub/ui/views/room_form/room_form_view.dart';
import 'package:oddsclub/ui/views/room_form/room_form_viewmodel.dart';
import 'package:oddsclub/ui/views/room_members/room_members_view.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';
const gid = 'abcabcabcabcabcabcabcabc', other = 'defdefdefdefdefdefdefdef';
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

Future<FakeServer> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  final hello = fixture('hello_member.json')..['groups'] = [group(gid), group(other, status: 'none', owner: false, questions: questions)];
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
  return s.server;
}

void main() {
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
