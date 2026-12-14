// End to end: edit a message, pin / archive chats (B6) and delete an account (J5) against a dev API with fresh test
// accounts (`pnpm seed:test`). The deleted account is a throwaway one made by the test.
//   flutter test integration_test/edit_pin_delete_test.dart -d <simulator> --dart-define=OC_API_BASE=http://localhost:3001
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/main.dart' as app;
import 'package:oddsclub/models/chat_room.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';
import 'package:oddsclub/ui/views/account/account_view.dart';
import 'package:oddsclub/ui/views/archived/archived_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/delete_account/delete_account_view.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().shouldPropagateDevicePointerEvents = true;

  testWidgets('edit a message; pin and archive chats; delete a throwaway account', (tester) async {
    OcType.useGoogleFonts = false;
    await app.main();
    await until(tester, find.byWidgetPredicate((w) => w is Text && (w.data == t('app.haveAccount') || w.data == t('app.dock.chats'))));
    await settle(tester);
    Future<void> signIn(String email) async {
      await tapText(tester, t('app.haveAccount'));
      await until(tester, find.text(t('app.signInTitle')));
      await type(tester, 0, email);
      await type(tester, 1, 'oddsclub-test-1');
      await tapText(tester, t('auth.submitSignIn'));
    }

    if (!locator<SessionService>().signedIn) await signIn('ana@oddsclub.test');
    await until(tester, find.text(t('chat.lounge')));
    await noToast(tester);
    final stamp = DateTime.now().millisecondsSinceEpoch % 100000;
    final chat = locator<ChatService>();
    for (final id in [...chat.pinned]) {
      await chat.setPin(id, false);   // (left by an earlier run)
    }
    for (final id in [...chat.archived]) {
      await chat.setArchive(id, false);
    }

    // edit: send, long-press → Edit, change it, Send saves it; "edited" by the time
    await tapText(tester, t('chat.lounge'));
    await until(tester, find.byType(ConversationView));
    await tester.enterText(find.byType(TextField).last, 'Meet at Row F #$stamp');
    await tester.pump();   // (Send turns on)
    await tester.tap(find.bySemanticsLabel(t('chat.sendAria')).last);
    for (var i = 0; i < 100 && !chat.messages('lounge').any((x) => x.text == 'Meet at Row F #$stamp' && !x.id.startsWith('local-')); i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await settle(tester, const Duration(seconds: 1));
    await hold(tester, find.text('Meet at Row F #$stamp').last);
    await until(tester, find.text(t('app.edit')));
    await tapText(tester, t('app.edit'));
    await until(tester, find.text(t('app.editing')));
    await tester.enterText(find.byType(TextField).last, 'Meet at Row F, gate 3 #$stamp');
    await tester.pump();
    await shot(tester, 'C4e-editing');
    await tester.tap(find.bySemanticsLabel(t('chat.sendAria')).last);
    await gone(tester, find.text(t('app.editing')));
    await until(tester, find.text('Meet at Row F, gate 3 #$stamp'));
    await gone(tester, find.text('Meet at Row F #$stamp'));
    expect(find.textContaining(t('app.edited')), findsWidgets);
    await shot(tester, 'C1-edited');
    await tester.tap(find.bySemanticsLabel(t('app.back')).first);
    await gone(tester, find.byType(ConversationView));
    await noToast(tester);

    // pin Ben's chat: first in the list, with a pin
    await hold(tester, find.text('Ben Test').first);
    await until(tester, find.text(t('app.pin')));
    await shot(tester, 'B6-row-menu');
    await tapText(tester, t('app.pin'));
    // (the pin shows when nothing is unread; Ben's chat may have a badge instead, as in Telegram)
    for (var i = 0; i < 50 && chat.rows(OcRoomFilter.all).first.room.title != 'Ben Test'; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(chat.rows(OcRoomFilter.all).first.room.title, 'Ben Test');

    // archive the lounge: out of the list, into "Archived (1)"; move it back from there
    await hold(tester, find.text(t('chat.lounge')).first);
    await until(tester, find.text(t('app.archive')));
    await tapText(tester, t('app.archive'));
    await until(tester, find.byKey(const Key('archived-row')));
    await noToast(tester);
    await tester.tap(find.byKey(const Key('archived-row')));
    await until(tester, find.byType(ArchivedView));
    await until(tester, find.text(t('chat.lounge')));
    await shot(tester, 'B6-archived');
    await hold(tester, find.text(t('chat.lounge')).last);
    await until(tester, find.text(t('app.unarchive')));
    await tapText(tester, t('app.unarchive'));
    await until(tester, find.text(t('app.archivedEmpty')));
    await tester.tap(find.bySemanticsLabel(t('app.back')).first);
    await gone(tester, find.byType(ArchivedView));
    await chat.setPin(chat.rooms.firstWhere((r) => r.title == 'Ben Test').id, false);

    // J5: a throwaway account signs in and deletes itself
    await noToast(tester);
    await tester.tap(find.bySemanticsLabel(t('auth.accountAria')));
    await until(tester, find.byType(AccountView));
    await tapText(tester, t('auth.signOut'));
    await until(tester, find.text(t('app.haveAccount')));
    final email = 'gone$stamp@oddsclub.test';
    await OtherMember.signUp(email, 'Gone $stamp');
    await signIn(email);
    await until(tester, find.text(t('chat.lounge')));
    await noToast(tester);
    await tester.tap(find.bySemanticsLabel(t('auth.accountAria')));
    await until(tester, find.byType(AccountView));
    await tester.scrollUntilVisible(find.byKey(const Key('account-delete')), 250, scrollable: mainScroll());
    await tester.tap(find.byKey(const Key('account-delete')));
    await until(tester, find.byType(DeleteAccountView));
    await tester.enterText(find.byKey(const Key('delete-confirm')), 'DELETE');
    await tester.pump();
    await shot(tester, 'J5-delete-account');
    await tester.tap(find.byKey(const Key('delete-account')));
    await until(tester, find.text(t('app.haveAccount')));
    expect(locator<SessionService>().signedIn, isFalse);
    // the account is gone: signing in fails
    await expectLater(OtherMember.signIn(email), throwsA(isA<StateError>()));
  });
}
