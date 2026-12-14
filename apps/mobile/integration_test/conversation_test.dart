// End to end: a conversation against a dev API with fresh test accounts (`pnpm seed:test` first):
//   flutter test integration_test/conversation_test.dart -d <simulator> --dart-define=OC_API_BASE=http://localhost:3001
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/main.dart' as app;
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import 'package:oddsclub/ui/views/forward/forward_view.dart';

import 'helpers.dart';

void main() {
  // let the app's own pointer cancels through (a menu opening under a held finger cancels it, as on a phone)
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().shouldPropagateDevicePointerEvents = true;

  testWidgets('a private chat: send, live reply, react, reply, forward, delete; the lounge', (tester) async {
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

    // C1: open the private chat with Ben
    await tester.tap(find.byWidgetPredicate((w) => w is OcChatRow && w.title == 'Ben Test'));
    await until(tester, find.byType(OcComposer));
    await settle(tester, const Duration(seconds: 2));
    await shot(tester, 'C1p-private-chat');

    // C4: send
    final stamp = DateTime.now().millisecondsSinceEpoch % 100000;
    await tester.enterText(find.byType(TextField), 'Kick-off at 8? #$stamp');
    await tester.pump();
    await tester.tap(find.bySemanticsLabel(t('chat.sendAria')));
    await until(tester, find.text('Kick-off at 8? #$stamp'));
    await settle(tester, const Duration(seconds: 2));
    await shot(tester, 'C1-sent');

    // Ben answers through the API: it arrives live
    final ben = await OtherMember.signIn('ben@oddsclub.test');
    final ana = await ben.idOf('Ana Test');
    await ben.call('send', {'text': 'Yes! Row F #$stamp', 'pmTo': ana});
    await until(tester, find.text('Yes! Row F #$stamp'));

    // C2: long-press Ben's message → 🔥
    await hold(tester, find.text('Yes! Row F #$stamp').last);   // (the list underneath shows it as a preview too)
    await until(tester, find.text('🔥'));
    await shot(tester, 'C2-message-menu');
    await tester.tap(find.text('🔥').last);   // the menu's (earlier reactions in the chat show 🔥 too)
    await until(tester, find.byType(OcReactions));
    await settle(tester, const Duration(seconds: 1));
    await shot(tester, 'C1-reaction');

    // C3: reply to it
    await hold(tester, find.text('Yes! Row F #$stamp').last);   // (the list underneath shows it as a preview too)
    await until(tester, find.text(t('chat.reply')));
    await tapText(tester, t('chat.reply'));
    await until(tester, find.byType(OcReplyBar));
    await tester.enterText(find.byType(TextField), 'See you there #$stamp');
    await tester.pump();
    await shot(tester, 'C3-reply-bar');
    await tester.tap(find.bySemanticsLabel(t('chat.sendAria')));
    await until(tester, find.text('See you there #$stamp'));
    await until(tester, find.byType(OcReplyQuote));
    await settle(tester, const Duration(seconds: 1));
    await shot(tester, 'C1-reply-sent');

    // C10: forward Ben's message to the lounge
    await hold(tester, find.text('Yes! Row F #$stamp').last);
    await until(tester, find.text(t('app.forward')));
    await tapText(tester, t('app.forward'));
    await until(tester, find.byType(ForwardView));   // a full page, not a sheet
    await tapText(tester, t('chat.lounge'));
    await shot(tester, 'C10-forward');
    await tapText(tester, t('fwd.sendN', {'n': 1}));
    await until(tester, find.text(t('fwd.done1', {'name': t('chat.lounge')})));
    await gone(tester, find.byType(ForwardView));

    // delete my first message (confirm)
    await noToast(tester);
    await hold(tester, find.text('Kick-off at 8? #$stamp'));
    await until(tester, find.text(t('chat.delete')));
    await tapText(tester, t('chat.delete'));
    await until(tester, find.text(t('app.deleteConfirm')));
    await tapText(tester, t('chat.delete'));
    await gone(tester, find.text('Kick-off at 8? #$stamp'));

    // the lounge: the forwarded message is there, marked "Forwarded"
    await noToast(tester);   // ("Message deleted" sits over the header)
    await tester.tap(find.bySemanticsLabel(t('app.back')).first);
    await gone(tester, find.byType(OcComposer));
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate((w) => w is OcChatRow && w.title == t('chat.lounge')));
    await until(tester, find.text(t('fwd.label')));
    await settle(tester, const Duration(seconds: 1));
    await shot(tester, 'C1l-lounge-forwarded');
  });
}
