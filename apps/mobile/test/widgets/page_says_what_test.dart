// A page says who or what it is about, and what its button does (owner, 2026-12-31: "you are joining what???").
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/contact_pick/contact_pick_view.dart';
import 'package:talkbie/ui/views/conversation/conversation_view.dart';
import 'package:talkbie/ui/views/find_groups/find_groups_view.dart';
import 'package:talkbie/ui/views/group_info/group_info_view.dart';
import 'package:talkbie/ui/views/invite_link/invite_link_view.dart';
import 'package:talkbie/ui/views/invite_people/invite_people_view.dart';
import 'package:talkbie/ui/views/join_link/join_link_view.dart';
import 'package:talkbie/ui/views/join_questions/join_questions_view.dart';
import 'package:talkbie/ui/views/person/person_view.dart';
import 'package:talkbie/ui/views/photo_editor/photo_editor_view.dart';
import 'package:talkbie/ui/views/place_send/place_send_view.dart';
import 'package:talkbie/ui/views/poll_new/poll_new_view.dart';
import 'package:talkbie/ui/views/remove_room/remove_room_view.dart';
import 'package:talkbie/ui/views/channel_form/channel_form_view.dart';
import 'package:talkbie/ui/views/group_form/group_form_view.dart';
import 'package:talkbie/ui/views/room_members/room_members_view.dart';
import 'package:talkbie/ui/views/room_space/room_space_view.dart';
import 'package:talkbie/ui/views/security_code/security_code_view.dart';
import 'package:talkbie/ui/views/timer/timer_view.dart';
import 'package:talkbie/ui/views/translate_lang/translate_lang_view.dart';
import 'package:talkbie/ui/views/wallpaper/wallpaper_view.dart';

import '../helpers/oc_test_services.dart' show FakeServer;
import '../viewmodels/photo_editor_test.dart' show png;
import '../viewmodels/groups_test.dart' show ben, gid, invited, member, other, t;

const room = 'g:$gid', group = 'Away Days';

/// every page about one chat, group or person, and the name it must show
final named = <String, (String, Widget)>{
  'ContactPickView': (group, const ContactPickView(room: room)),
  'ConversationView': (group, const ConversationView(roomId: room)),
  'GroupInfoView': (group, const GroupInfoView(groupId: gid)),
  'InviteLinkView': (group, const InviteLinkView(groupId: gid)),
  'InvitePeopleView': (group, const InvitePeopleView(groupId: gid)),
  'JoinLinkView': (group, const JoinLinkView(token: 'tok12345')),
  'JoinQuestionsView': (group, const JoinQuestionsView(groupId: other)),
  'PersonView': ('Ben Test', const PersonView(uid: ben)),
  'PlaceSendView': (group, const PlaceSendView(room: room)),
  'PollNewView': (group, const PollNewView(room: room)),
  'RemoveRoomView': (group, const RemoveRoomView(groupId: gid)),
  'GroupFormView': (group, const GroupFormView(groupId: gid)),
  'ChannelFormView': (group, const ChannelFormView(groupId: gid)),
  'RoomMembersView': (group, const RoomMembersView(groupId: gid)),
  'RoomSpaceView': (group, const RoomSpaceView(room: room)),
  'SecurityCodeView': ('Ben Test', const SecurityCodeView(uid: ben)),
  'TimerView': (group, const TimerView(room: room)),
  'TranslateLangView': (group, const TranslateLangView(room: room)),
  'WallpaperView': (group, const WallpaperView(room: room)),
};

/// pages about one message: they show the message itself
const byMessage = {'MessageInfoView', 'ReportView'};

/// `room` is a place on the screen there, not a chat
const notAChat = {'PhotoCropView'};

Future<void> show(WidgetTester tester, Widget page) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(MediaQuery(
    data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
    child: MaterialApp(key: UniqueKey(), navigatorKey: StackedService.navigatorKey, theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.fromId(ocDefaultStyle)), home: page),
  ));
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<FakeServer> start(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return (await tester.runAsync(member))!;
}

Future<void> end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 90));
}

void main() {
  test('no page about a chat, a group or a person is left out here', () {
    final found = <String>{};
    for (final f in Directory('lib/ui/views').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('_view.dart'))) {
      for (final m in RegExp(r'const (\w+View)\(\{([^}]*)\}\)').allMatches(f.readAsStringSync())) {
        if (RegExp(r'this\.(room|roomId|groupId|uid|token)\b').hasMatch(m[2]!)) found.add(m[1]!);
      }
    }
    expect(found.difference(notAChat), {...named.keys, ...byMessage}, reason: 'a new page about someone or something: say which one in it (OcPage.about), and add it to `named`');
  });

  testWidgets('each of them says which one', (tester) async {
    await start(tester);
    final silent = <String>[];
    for (final MapEntry(key: page, value: (name, view)) in named.entries) {
      await show(tester, view);
      if (find.textContaining(name).evaluate().isEmpty) silent.add(page);
    }
    expect(silent, isEmpty);
    await end(tester);
  });

  testWidgets('an invite: which group, how big, what it is about, what Join does', (tester) async {
    final server = await start(tester);
    await show(tester, const JoinLinkView(token: 'tok12345'));
    for (final x in [t('app.joinByLink'), group, 'Group · 24 members', 'Coach trips to every away game', 'Be on time', t('app.invited.group'), t('groups.join')]) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    expect(server.paths.where((x) => x.endsWith('/join-link')), isEmpty, reason: 'looking joins nothing');

    server.on('/chat-api/join-look', (_) => {'ok': true, 'room': invited(kind: 'channel', e2ee: true, description: '', rules: '')});
    await show(tester, const JoinLinkView(token: 'tok12345'));
    expect(find.text('Channel · 24 followers'), findsOneWidget);
    expect(find.text(t('app.joinByLink.channel')), findsOneWidget);
    expect(find.text(t('app.invited.follow')), findsOneWidget);
    expect(find.text(t('groups.join.channel')), findsOneWidget);
    expect(find.text(t('e2ee.encryptedGroup')), findsOneWidget);
    expect(find.text(t('groups.rulesTitle')), findsNothing);

    server.on('/chat-api/join-look', (_) => {'ok': true, 'room': invited(joined: true)});
    await show(tester, const JoinLinkView(token: 'tok12345'));
    expect(find.text(t('app.invited.inGroup')), findsOneWidget);
    expect(find.text(t('groups.join')), findsNothing);
    await tester.tap(find.text(t('pm.openChat')));
    await tester.pump();
    expect((locator<NavigationService>() as dynamic).log.last, contains(Routes.conversationView));
    expect(server.paths.where((x) => x.endsWith('/join-link')), isEmpty);
    await end(tester);
  });

  testWidgets('an invite that leads nowhere, without internet, and on a server that can’t say yet', (tester) async {
    final server = await start(tester);
    server.on('/chat-api/join-look', (_) => {'ok': true, 'room': null});
    await show(tester, const JoinLinkView(token: 'tok12345'));
    expect(find.text(t('app.linkBroken')), findsOneWidget);
    expect(find.text(t('groups.join')), findsNothing);

    server.on('/chat-api/join-look', (_) => throw const OcError(status: 0, message: 'No internet', path: '/chat-api/join-look'));
    await show(tester, const JoinLinkView(token: 'tok12345'));
    expect(find.text('No internet'), findsOneWidget);
    expect(find.text(t('groups.join')), findsNothing, reason: 'nobody joins something without a name because the internet was away');
    server.on('/chat-api/join-look', (_) => {'ok': true, 'room': invited()});
    await tester.tap(find.byKey(const Key('invite-retry')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(group), findsOneWidget);

    server.fail('/chat-api/join-look', 404, 'Not found');
    await show(tester, const JoinLinkView(token: 'tok12345'));
    expect(find.text(t('app.invited.noName')), findsOneWidget);
    expect(find.text(t('app.linkBroken')), findsNothing, reason: 'a good link on an older server is not a broken one');
    expect(find.text(t('groups.join')), findsOneWidget);
    await end(tester);
  });

  testWidgets('a photo about to be sent says to whom', (tester) async {
    await start(tester);
    final photo = (await tester.runAsync(png))!;
    await show(tester, PhotoEditorView(photo: photo, to: group));
    expect(find.text(t('app.sendTo', {'name': group})), findsOneWidget);
    await end(tester);
  });

  testWidgets('the security code says what to do with it; an empty list says what comes there', (tester) async {
    await start(tester);
    await show(tester, const SecurityCodeView(uid: ben));
    expect(find.byKey(const Key('code-what')), findsOneWidget);
    await show(tester, const FindGroupsView());
    expect(find.text(t('groups.noGroupsHow.channel')), findsOneWidget);
    expect(locator<ConfigService>().t('groups.noGroupsHow.channel'), isNot('groups.noGroupsHow.channel'));
    await end(tester);
  });
}
