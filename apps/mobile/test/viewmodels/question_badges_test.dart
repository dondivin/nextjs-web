// What someone answered to a group's question shows next to their name, where the group asked for it (owner, 2027-01-02).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/conversation/conversation_view.dart';
import 'package:talkbie/ui/views/group_info/group_info_view.dart';
import 'package:talkbie/ui/views/person/person_view.dart';
import 'package:talkbie/ui/views/room_members/room_members_view.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';
import '../tool/render_store_test.dart' show loadFonts;

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2', cleo = '6b1e9be452f3730f6bbe9c11';
const gid = 'abcabcabcabcabcabcabcabc', room = 'g:$gid';
const questions = [
  {'id': 'q1', 'text': 'Which block?', 'kind': 'choice', 'options': ['Block A', 'Block B'], 'required': true, 'badge': 'everyone'},
  {'id': 'q2', 'text': 'Who invited you?', 'kind': 'text', 'options': <String>[], 'required': false, 'badge': 'none'},
];

Map<String, Object?> group(Map<String, List<String>>? badges, {bool admin = true}) => {
      'id': gid, 'name': 'Hillside Neighbours', 'description': '', 'rules': '', 'kind': 'group', 'join': 'request', 'gradient': 'linear-gradient(135deg, #3e63dd, #8e4ec6)', 'photo': null,
      'members': 3, 'status': 'member', 'canRead': true, 'canPost': true, 'isAdmin': admin, 'isOwner': admin, 'owned': true, 'media': {'view': 'members', 'save': true},
      'vis': 'public', 'preview': true, 'forward': true, 'contact': true, 'questions': questions, 'answered': true, 'badges': ?badges,
    };

Map<String, Object?> msg(int n, String by, String text) => {'id': '6b1e9c1c968bc6553d7420${n.toString().padLeft(2, '0')}', 'by': by, 'text': text, 'ts': 1797168156000 + n * 20000, 'room': room, 'reply': null, 'reactions': <String, Object?>{}};

late FakeServer server;
Future<void> signedIn(Map<String, List<String>>? badges) async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  server = s.server;
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  final profiles = {
    ana: {'name': 'Ana Test', 'color': '#2F6FE0', 'gradient': 'linear-gradient(135deg, #2F6FE0, #7CC242)'},
    ben: {'name': 'Ben Test', 'color': '#E0592F', 'gradient': 'linear-gradient(135deg, #E0592F, #F2B33D)'},
    cleo: {'name': 'Cleopatra Nshimirimana-Habonimana', 'color': '#2F6FE0', 'gradient': 'linear-gradient(135deg, #2F6FE0, #7CC242)'},
  };
  s.live.emit(fixture('hello_member.json')
    ..['groups'] = [group(badges)]
    ..['gMsgs'] = {gid: [msg(1, ben, 'Is the gate open tonight?'), msg(2, ben, 'I come back late'), msg(3, cleo, 'Yes, until ten'), msg(4, ana, 'Thanks')]}
    ..['profiles'] = profiles);
  server.on('/chat-api/room-info', (_) => {'ok': true, 'id': gid, 'name': 'Hillside Neighbours', 'description': '', 'rules': '', 'kind': 'group', 'join': 'request', 'createdAt': '2026-12-01T00:00:00Z', 'contact': true,
        'members': [{'uid': ben, 'role': 'member'}, {'uid': cleo, 'role': 'member'}, {'uid': ana, 'role': 'owner'}], 'profiles': profiles});
  server.on('/chat-api/room-members', (_) => {'ok': true, 'owner': ana, 'profiles': profiles, 'questions': questions, 'list': [
        {'uid': ana, 'status': 'member', 'admin': true, 'owner': true},
        {'uid': ben, 'status': 'member', 'admin': true, 'owner': false, 'answers': {'q1': 'Block A', 'q2': 'Cousin Kofi'}},
        {'uid': cleo, 'status': 'member', 'admin': false, 'owner': false},
      ]});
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

Future<void> close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('in the chat: once, next to the name of who answered; a new answer changes it', (tester) async {
    phone(tester);
    await tester.runAsync(() => signedIn({ben: ['Block A']}));
    await show(tester, const ConversationView(roomId: room));
    expect(find.widgetWithText(OcTag, 'Block A'), findsOneWidget, reason: 'the first of their messages in a row');
    expect(find.byType(OcTag), findsOneWidget, reason: 'nobody else answered');
    expect(find.bySemanticsLabel(RegExp('Ben Test, Block A, ')), findsOneWidget);
    server.on('/chat-api/groups', (_) => {'ok': true, 'groups': [group({ben: ['Block B'], cleo: ['Block A']})], 'gMsgs': <String, Object?>{}, 'profiles': <String, Object?>{}});
    await tester.runAsync(() => locator<ChatService>().refreshGroups());
    await tester.pump();   // (the chat says it changed…)
    await tester.pump(const Duration(seconds: 1));   // (…and the page draws it)
    expect(find.widgetWithText(OcTag, 'Block B'), findsOneWidget);
    expect(find.widgetWithText(OcTag, 'Block A'), findsOneWidget);
    await close(tester);
  });

  testWidgets('in the group’s list, and on a person opened from the group only', (tester) async {
    phone(tester);
    await tester.runAsync(() => signedIn({ben: ['Block A'], ana: ['Block B']}));
    await show(tester, const GroupInfoView(groupId: gid));
    await tester.scrollUntilVisible(find.text('Ben Test'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.widgetWithText(OcTag, 'Block A'), findsOneWidget);
    expect(find.widgetWithText(OcTag, 'Block B'), findsOneWidget, reason: 'mine too');
    await show(tester, const PersonView(uid: ben, room: room));
    expect(find.text('Block A'), findsOneWidget);
    await show(tester, const PersonView(uid: ben));
    expect(find.text('Block A'), findsNothing);
    await close(tester);
  });

  testWidgets('the admins’ list says every answer, also those that are no badge', (tester) async {
    phone(tester);
    await tester.runAsync(() => signedIn(null));
    await show(tester, const RoomMembersView(groupId: gid));
    expect(find.text('${locator<ConfigService>().t('rooms.coadmin')} · Block A · Cousin Kofi'), findsOneWidget);
    await show(tester, const ConversationView(roomId: room));
    expect(find.byType(OcTag), findsNothing);
    await close(tester);
  });

  testWidgets('many long answers fit, at every size of text and in every style', (tester) async {
    phone(tester);
    final out = Platform.environment['SHOTS'];
    if (out != null) await tester.runAsync(loadFonts);
    await tester.runAsync(() => signedIn({ben: ['Block A'], cleo: ['Third floor, the blue door left', 'Block B', 'Night shift', 'Owner', 'Since 2019']}));
    final night = ocPalettes[ocDefaultPalette]!.nightId!;
    for (final (name, page) in <(String, Widget)>[
      ('chat', const ConversationView(roomId: room)), ('group', const GroupInfoView(groupId: gid)), ('person', const PersonView(uid: cleo, room: room)), ('members', const RoomMembersView(groupId: gid)),
    ]) {
      for (final (look, palette, text) in [('day', ocDefaultPalette, 1.0), ('night', night, 1.0), ('big', ocDefaultPalette, 2.0)]) {
        for (final style in out != null ? [OcStyle.values.first] : name == 'chat' ? OcStyle.values : [OcStyle.values.first]) {
          await show(tester, page, text: text, palette: palette, style: style);
          expect(tester.takeException(), isNull, reason: '$name $look ${style.id}');
          if (name == 'chat') expect(find.widgetWithText(OcTag, '+2'), findsOneWidget);
          if (name == 'group') {
            await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
            await tester.pump(const Duration(seconds: 1));
          }
          if (out != null) {
            await tester.runAsync(() async {
              final img = await tester.renderObject<RenderRepaintBoundary>(find.byKey(_shot)).toImage(pixelRatio: 1.5);
              File('$out/$name-$look.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
            });
          }
        }
      }
    }
    await close(tester);
  });
}
