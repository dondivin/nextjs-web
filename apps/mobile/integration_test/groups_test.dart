// End to end: groups against a dev API with fresh test accounts (`pnpm seed:test` first; SITE_URL set for links):
//   flutter test integration_test/groups_test.dart -d <simulator> --dart-define=OC_API_BASE=http://localhost:3001
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/main.dart' as app;
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';
import 'package:oddsclub/ui/views/group_info/group_info_view.dart';
import 'package:oddsclub/ui/views/room_form/room_form_view.dart';
import 'package:oddsclub/ui/views/room_members/room_members_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().shouldPropagateDevicePointerEvents = true;

  testWidgets('create a group, settings, invite link, a request with answers, co-admin, delete', (tester) async {
    OcType.useGoogleFonts = false;
    await app.main();
    await until(tester, find.byWidgetPredicate((w) => w is Text && (w.data == t('app.haveAccount') || w.data == t('app.dock.chats'))));
    await settle(tester);
    if (!locator<SessionService>().signedIn) {
      await tapText(tester, t('app.haveAccount'));
      await until(tester, find.text(t('app.signInTitle')));
      await type(tester, 0, 'ana@oddsclub.test');
      await type(tester, 1, 'oddsclub-test-1');
      await tapText(tester, t('auth.submitSignIn'));
    }
    await until(tester, find.byWidgetPredicate((w) => w is OcChatRow && w.title == 'Ben Test'));
    await noToast(tester);
    final chat = locator<ChatService>();
    final name = 'Watch Party ${DateTime.now().millisecondsSinceEpoch % 100000}';

    // E3: create (ask to join, one required choice question)
    await tester.tap(find.bySemanticsLabel(t('rooms.newAria')));
    await until(tester, find.byType(RoomFormView));
    Finder input(String key) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(TextField));
    await tester.enterText(input('room.name'), name);
    await tester.enterText(input('room.description'), 'Every Stars game, together.');
    await tester.pump();
    await tapText(tester, t('rooms.join.request'));
    await tapText(tester, t('app.qAdd'));
    await tester.scrollUntilVisible(find.text(t('app.qRemove')), 250, scrollable: mainScroll());
    await tester.enterText(input('q0.text'), 'Which block?');
    await tester.enterText(input('q0.options'), 'A\nB');
    await tester.pump();
    await shot(tester, 'E3-create');
    await tester.tap(find.text(t('rooms.create')).last);
    await until(tester, find.byType(OcComposer));   // the owner writes at once (no questions for admins)
    final g = chat.groups.firstWhere((x) => x.name == name);
    await noToast(tester);
    await shot(tester, 'C1g-new-group');

    // E1: info from the header
    await tester.tap(find.byKey(const Key('conversation-header')));
    await until(tester, find.byType(GroupInfoView));
    await settle(tester, const Duration(seconds: 2));
    await shot(tester, 'E1-group-info');

    // E7: invite link (made, shown on the website's address)
    await tapText(tester, t('rooms.inviteLink'));
    await until(tester, find.text(t('rooms.inviteLinkCreate')));
    await tapText(tester, t('rooms.inviteLinkCreate'));
    await until(tester, find.textContaining('/chat/join-'));
    await shot(tester, 'E7-invite-link');
    await noToast(tester);
    await tester.tap(find.bySemanticsLabel(t('app.back')).last);
    await until(tester, find.byType(GroupInfoView));
    await tester.pumpAndSettle();

    // Ben asks to join with his answer (API)
    final ben = await OtherMember.signIn('ben@oddsclub.test');
    await ben.call('group-join', {'id': g.id, 'answers': {g.questions.single.id: 'B'}});

    // E5: the request with its answer → Accept → Ben co-admin
    await tapText(tester, t('gi.manage'));
    await until(tester, find.byType(RoomMembersView));
    await settle(tester, const Duration(seconds: 1));
    await tapText(tester, '${t('app.requestsTab')} 1');
    await until(tester, find.text('B'));
    await shot(tester, 'E5-requests');
    await tapText(tester, t('rooms.accept'));
    await until(tester, find.text('${t('app.requestsTab')} 0'));
    await tapText(tester, '${t('rooms.members')} 2');
    await tester.tap(find.byWidgetPredicate((w) => w is OcListRow && w.title == 'Ben Test'));
    await until(tester, find.text(t('rooms.makeAdmin')));
    await tapText(tester, t('rooms.makeAdmin'));
    await until(tester, find.text(t('rooms.coadmin')));
    await shot(tester, 'E5-members');
    await tester.tap(find.bySemanticsLabel(t('app.back')).last);
    await until(tester, find.byType(GroupInfoView));
    await tester.pumpAndSettle();

    // E4 → E9: delete with the name typed
    await tester.scrollUntilVisible(find.text(t('app.settingsTitle')), -250, scrollable: mainScroll());
    await tapText(tester, t('app.settingsTitle'));
    await until(tester, find.byType(RoomFormView));
    await tester.scrollUntilVisible(find.text(t('app.dangerZone')), 400, scrollable: mainScroll(), maxScrolls: 60);
    await shot(tester, 'E4-settings-end');
    await tapText(tester, t('app.dangerZone'));
    await until(tester, find.text(t('app.archiveHint')));
    await tapText(tester, t('rooms.delete'));
    await tester.enterText(find.byType(TextField).last, name);
    await tester.pump();
    await shot(tester, 'E9-delete');
    await tester.tap(find.text(t('rooms.delete')).last);
    await until(tester, find.text(t('rooms.deleteConfirm', {'name': name})));
    await tester.tap(find.text(t('rooms.delete')).last);
    await until(tester, find.text(t('app.dock.chats')));
    await settle(tester, const Duration(seconds: 2));
    expect(chat.groups.any((x) => x.id == g.id), isFalse);
  });
}
