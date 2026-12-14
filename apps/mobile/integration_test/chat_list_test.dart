// End to end: the chat list against a dev API with fresh test accounts (`pnpm seed:test` first):
//   flutter test integration_test/chat_list_test.dart -d <simulator> --dart-define=OC_API_BASE=http://localhost:3001
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/main.dart' as app;
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';
import 'package:oddsclub/ui/views/search/search_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import 'helpers.dart';

void main() {
  // let the app's own pointer cancels through (a menu opening under a held finger cancels it, as on a phone)
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().shouldPropagateDevicePointerEvents = true;

  testWidgets('chat list, requests, live messages, search, row actions', (tester) async {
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
    // B1: the rooms from hello
    await until(tester, find.text('Ben Test'));
    await until(tester, find.text(t('chat.lounge')));
    await noToast(tester);
    await shot(tester, 'B1-list');

    // B4: Cleo asks Ana for a private chat (first undo a chat left by an earlier run)
    final cleo = await OtherMember.signIn('cleo@oddsclub.test');
    final anaId = await cleo.idOf('Ana Test');
    await forget(cleo, anaId);
    await settle(tester, const Duration(seconds: 2));
    await cleo.call('chat-request', {'to': anaId, 'note': 'Same team on Saturday?'});
    await until(tester, find.text(t('app.requests1')));
    await shot(tester, 'B4-request-card');
    await tapText(tester, t('app.requests1'));
    await until(tester, find.text('“Same team on Saturday?”'));
    await shot(tester, 'D3-requests');
    await tapText(tester, t('pm.accept'));
    // the card opens the requests screen (D3): accepted, back to the list, Cleo's chat is there
    await until(tester, find.text(t('app.noReceived')));
    await noToast(tester);
    await tester.tap(find.bySemanticsLabel(t('app.back')).last);
    await gone(tester, find.text(t('app.noReceived')));
    await until(tester, find.byWidgetPredicate((w) => w is OcChatRow && w.title == 'Cleo Test'));
    expect(locator<ChatService>().requests, isEmpty);
    await noToast(tester);

    // a live message from Ben: his chat goes up with an unread count
    final ben = await OtherMember.signIn('ben@oddsclub.test');
    await ben.call('send', {'text': 'Line-ups are out!', 'pmTo': anaId});
    await until(tester, find.text('Line-ups are out!'));
    await shot(tester, 'B1-new-message');

    // B6: long-press Ben → mark as read
    await hold(tester, find.byWidgetPredicate((w) => w is OcChatRow && w.title == 'Ben Test'));
    await until(tester, find.text(t('app.markRead')));
    await shot(tester, 'B6-row-actions');
    await tapText(tester, t('app.markRead'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(locator<ChatService>().unread(locator<ChatService>().rooms.firstWhere((r) => r.title == 'Ben Test').id), 0);

    // B2: search (people found by the server, chats by name), recent, nothing found
    await tester.tap(find.bySemanticsLabel(t('chat.searchRooms')));
    await until(tester, find.text(t('app.search.hint')));
    await shot(tester, 'B2h-search-start');
    await tester.enterText(find.byType(TextField), 'te');
    await until(tester, find.text(t('people.title')));
    await tester.pump(const Duration(milliseconds: 800));
    await shot(tester, 'B2-results');
    await tester.enterText(find.byType(TextField), 'zzkr');
    await until(tester, find.text(t('app.search.none', {'q': 'zzkr'})));
    await shot(tester, 'B2n-nothing');
    await tapText(tester, t('app.search.clear'));
    await tester.tap(find.bySemanticsLabel(t('app.back')).first);
    await gone(tester, find.byType(SearchView));
    await tester.pumpAndSettle();

    // the Matches tab: empty on a dev server without football data, or the match cards of the board
    await tapText(tester, t('chat.filter.matches'));
    await until(tester, find.byWidgetPredicate((w) => w is OcMatchCard || (w is Text && w.data == t('chat.filter.none'))));
    await shot(tester, 'B1n-matches');

    await forget(cleo, anaId);   // clean for the next run
  });
}

/// end any private chat between [who] and [other] (block, then unblock: no relation left)
Future<void> forget(OtherMember who, String other) async {
  for (final a in ['block', 'unblock']) {
    await who.call('chat-respond', {'uid': other, 'action': a}).catchError((_) => <String, Object?>{});
  }
}
