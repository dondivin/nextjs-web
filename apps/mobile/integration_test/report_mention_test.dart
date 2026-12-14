// End to end: J4 report a message with a reason, then hide its author here; I8 the "@" picker. Against a dev API with
// fresh test accounts (`pnpm seed:test`):
//   flutter test integration_test/report_mention_test.dart -d <simulator> --dart-define=OC_API_BASE=http://localhost:3001
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/main.dart' as app;
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/report/report_view.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().shouldPropagateDevicePointerEvents = true;

  testWidgets('report with a reason, hide the author here; mention someone with "@"', (tester) async {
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
    await until(tester, find.text(t('chat.lounge')));
    await noToast(tester);
    final chat = locator<ChatService>();
    final ben = await OtherMember.signIn('ben@oddsclub.test');
    final benId = await (await OtherMember.signIn('cleo@oddsclub.test')).idOf('Ben Test');
    if (chat.hidesAuthor('lounge', benId)) await chat.hideAuthor('lounge', benId, false);   // (left by an earlier run)
    final stamp = DateTime.now().millisecondsSinceEpoch % 100000;

    await tapText(tester, t('chat.lounge'));
    await until(tester, find.byType(ConversationView));
    await ben.call('send', {'text': 'Selling 2 tickets, cash only #$stamp', 'room': 'lounge'});
    await until(tester, find.text('Selling 2 tickets, cash only #$stamp'));
    await settle(tester, const Duration(seconds: 1));

    // J4: Report → a page with the reasons → Spam or scam → Send → Thanks; hide Ben here
    await hold(tester, find.text('Selling 2 tickets, cash only #$stamp').last);
    await until(tester, find.text(t('chat.report')));
    await tapText(tester, t('chat.report'));
    await until(tester, find.byType(ReportView));
    await tapText(tester, t('app.why.spam'));
    await shot(tester, 'J4-report');
    await tester.tap(find.byKey(const Key('report-send')));
    await until(tester, find.text(t('app.reportThanks')));
    await tapText(tester, t('app.hideTheirs'));
    for (var i = 0; i < 25 && !chat.hidesAuthor('lounge', benId); i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(chat.hidesAuthor('lounge', benId), isTrue);
    await shot(tester, 'J4-report-sent');
    await tester.tap(find.byKey(const Key('report-done')));
    await gone(tester, find.byType(ReportView));
    expect(find.text('Selling 2 tickets, cash only #$stamp'), findsNothing);
    await chat.hideAuthor('lounge', benId, false);
    await until(tester, find.text('Selling 2 tickets, cash only #$stamp'));

    // I8: "@Be" offers Ben; picking writes "@Ben Test "
    await tester.enterText(find.byType(TextField).last, 'Ask @Be');
    await until(tester, find.byKey(const Key('mention-picker')));
    await shot(tester, 'I8-mention-picker');
    await tester.tap(find.descendant(of: find.byKey(const Key('mention-picker')), matching: find.text('Ben Test')));
    await tester.pump();
    final field = tester.widget<TextField>(find.byType(TextField).last);
    expect(field.controller!.text, 'Ask @Ben Test ');
    expect(find.byKey(const Key('mention-picker')), findsNothing);
    field.controller!.clear();
  });
}
