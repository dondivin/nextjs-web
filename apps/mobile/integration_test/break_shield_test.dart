// End to end: I7 Take a break and J3 Spoiler shield against a dev API with fresh test accounts (`pnpm seed:test`):
//   flutter test integration_test/break_shield_test.dart -d <simulator> --dart-define=OC_API_BASE=http://localhost:3001
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/main.dart' as app;
import 'package:oddsclub/services/break_service.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/live_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';
import 'package:oddsclub/ui/views/account/account_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/take_break/take_break_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().shouldPropagateDevicePointerEvents = true;

  testWidgets('spoiler shield in the lounge; take a break and end it', (tester) async {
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
    if (locator<BreakService>().on) await locator<BreakService>().stop();   // (left by an earlier run)
    await until(tester, find.text(t('chat.lounge')));
    await noToast(tester);
    final ben = await OtherMember.signIn('ben@oddsclub.test');
    final stamp = DateTime.now().millisecondsSinceEpoch % 100000;

    // J3: the lounge with the shield on; Ben's score is blurred until tapped
    await tapText(tester, t('chat.lounge'));
    await until(tester, find.byType(ConversationView));
    await until(tester, find.byKey(const Key('spoiler-shield')));
    if (locator<ChatService>().shielded('lounge')) await locator<ChatService>().setShield('lounge', false);
    await tester.tap(find.byKey(const Key('spoiler-shield')));
    await until(tester, find.text(t('app.shieldNotice')));
    expect(find.text(t('app.shieldOn')), findsOneWidget);
    await ben.call('send', {'text': 'Silva makes it 2-1 #$stamp', 'room': 'lounge'});
    await ben.call('send', {'text': 'Who is watching? #$stamp', 'room': 'lounge'});
    await until(tester, find.text('Who is watching? #$stamp'));
    expect(find.text('Silva makes it 2-1 #$stamp'), findsNothing);
    expect(find.byType(OcSpoilerPill), findsWidgets);
    await settle(tester, const Duration(seconds: 1));
    await shot(tester, 'J3-spoiler-shield');
    // the newest pill is the lowest on screen (earlier runs leave older scores above)
    final pills = find.byType(OcSpoilerPill).evaluate().toList()..sort((a, b) => tester.getCenter(find.byWidget(a.widget)).dy.compareTo(tester.getCenter(find.byWidget(b.widget)).dy));
    await tester.tap(find.byWidget(pills.last.widget));
    await until(tester, find.text('Silva makes it 2-1 #$stamp'));
    await tester.tap(find.byKey(const Key('spoiler-shield')));
    await gone(tester, find.text(t('app.shieldNotice')));
    await tester.tap(find.bySemanticsLabel(t('app.back')).first);
    await gone(tester, find.byType(ConversationView));
    await noToast(tester);

    // I7: from the account, an hour's break
    await tester.tap(find.bySemanticsLabel(t('auth.accountAria')));
    await until(tester, find.byType(AccountView));
    await tapText(tester, t('app.takeBreak'));
    await until(tester, find.byType(TakeBreakView));
    await tapText(tester, t('app.break.hour'));
    await settle(tester, const Duration(milliseconds: 600));
    await shot(tester, 'I7-take-a-break');
    await tester.tap(find.byKey(const Key('break-start')));
    await until(tester, find.text(t('app.breakOn')));
    expect(locator<LiveService>().state, OcLiveState.idle);   // the stream is closed: nobody sees me online
    expect(find.text(t('app.paused')), findsWidgets);
    await settle(tester, const Duration(seconds: 1));
    await shot(tester, 'I7-break-on');

    // a message while away waits; rooms don't open
    await ben.call('send', {'text': 'Anyone there? #$stamp', 'room': 'lounge'});
    await tapText(tester, t('chat.lounge'));
    await settle(tester, const Duration(seconds: 1));
    expect(find.byType(ConversationView), findsNothing);
    await noToast(tester);

    // end it: the stream again, the message that waited is there
    await tester.tap(find.byKey(const Key('break-end')));
    await gone(tester, find.text(t('app.breakOn')));
    await until(tester, find.textContaining('Anyone there? #$stamp'));
    expect(locator<LiveService>().state, OcLiveState.live);
    expect(locator<BreakService>().on, isFalse);
  });
}
