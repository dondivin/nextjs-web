// End to end: the team screens against a dev API with fresh test accounts (`pnpm seed:test` first; it makes
// team@oddsclub.test when a back-office account exists):
//   flutter test integration_test/team_test.dart -d <simulator> --dart-define=OC_API_BASE=http://localhost:3001
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/main.dart' as app;
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';
import 'package:oddsclub/ui/views/account/account_view.dart';
import 'package:oddsclub/ui/views/team_inbox/team_inbox_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().shouldPropagateDevicePointerEvents = true;

  testWidgets('team: inbox, answer a help chat, reports, mute and unmute', (tester) async {
    OcType.useGoogleFonts = false;
    await app.main();
    await until(tester, find.byWidgetPredicate((w) => w is Text && (w.data == t('app.haveAccount') || w.data == t('app.dock.chats'))));
    await settle(tester);
    if (locator<SessionService>().signedIn) {
      // someone else is signed in from an earlier test: sign out first
      await tester.tap(find.bySemanticsLabel(t('auth.accountAria')));
      await until(tester, find.byType(AccountView));
      await tapText(tester, t('auth.signOut'));
      await until(tester, find.text(t('app.haveAccount')));
    }
    // a member writes to the help chat; Cleo reports Ana's lounge message
    final ana = await OtherMember.signIn('ana@oddsclub.test');
    final cleo = await OtherMember.signIn('cleo@oddsclub.test');
    final stamp = DateTime.now().millisecondsSinceEpoch % 100000;
    final anaId = await cleo.idOf('Ana Test');   // (search never lists yourself)
    await ana.call('send', {'text': 'Help please #$stamp', 'dmTo': anaId});
    final lounge = await ana.call('send', {'text': 'Selling tickets #$stamp', 'room': 'lounge'});
    await cleo.call('report', {'id': lounge['id']});

    // the team signs in on the same screen (teamLogin)
    await tapText(tester, t('app.haveAccount'));
    await until(tester, find.text(t('app.signInTitle')));
    await type(tester, 0, 'team@oddsclub.test');
    await type(tester, 1, 'oddsclub-test-1');
    await tapText(tester, t('auth.submitSignIn'));
    await until(tester, find.bySemanticsLabel(RegExp('^${RegExp.escape(t('app.teamInbox'))}')));
    expect(locator<SessionService>().team, isTrue);
    await noToast(tester);
    await settle(tester, const Duration(seconds: 2));
    await shot(tester, 'B1-team-list');

    // H1 → H2t: the waiting help chat, loaded on open; answer it
    await tester.tap(find.bySemanticsLabel(RegExp('^${RegExp.escape(t('app.teamInbox'))}')));
    await until(tester, find.byType(TeamInboxView));
    await until(tester, find.byWidgetPredicate((w) => w is OcChatRow && w.title == 'Ana Test'));
    await shot(tester, 'H1-team-inbox');
    await tester.tap(find.byWidgetPredicate((w) => w is OcChatRow && w.title == 'Ana Test'));
    await until(tester, find.text('Help please #$stamp'));
    await tester.enterText(find.byType(TextField), 'On it, Ana #$stamp');
    await tester.pump();
    await tester.tap(find.bySemanticsLabel(t('chat.sendAria')));
    await until(tester, find.text('On it, Ana #$stamp'));
    await settle(tester, const Duration(seconds: 2));
    await shot(tester, 'H2t-help-chat');
    expect(locator<ChatService>().waitingThreads.contains(anaId), isFalse);

    // H2: the reported lounge message, then mute and unmute Ana
    await tester.tap(find.bySemanticsLabel(t('app.back')).last);
    await gone(tester, find.byType(OcComposer));
    await tester.tap(find.bySemanticsLabel(t('app.back')).last);
    await gone(tester, find.byType(TeamInboxView));
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate((w) => w is OcChatRow && w.title == t('chat.lounge')));
    await until(tester, find.text(t('app.reportedBy', {'n': 1})));
    await shot(tester, 'H2-reported');
    await hold(tester, find.text('Selling tickets #$stamp').last);
    await until(tester, find.text(t('chat.mute', {'name': 'Ana Test'})));
    await shot(tester, 'H2-moderate-menu');
    await tapText(tester, t('chat.mute', {'name': 'Ana Test'}));
    await until(tester, find.text(t('chat.mutedUser', {'name': 'Ana Test'})));
    expect(locator<ChatService>().isMuted(anaId), isTrue);
    await noToast(tester);
    await hold(tester, find.text('Selling tickets #$stamp').last);
    await until(tester, find.text(t('chat.unmute', {'name': 'Ana Test'})));
    await tapText(tester, t('chat.unmute', {'name': 'Ana Test'}));
    await until(tester, find.text(t('chat.unmutedUser', {'name': 'Ana Test'})));
    await noToast(tester);

    // sign the team out (the other tests sign in as Ana)
    await tester.tap(find.bySemanticsLabel(t('app.back')).last);
    await gone(tester, find.byType(OcComposer));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(t('auth.accountAria')));
    await until(tester, find.byType(AccountView));
    await tapText(tester, t('auth.signOut'));
    await until(tester, find.text(t('app.haveAccount')));
  });
}
