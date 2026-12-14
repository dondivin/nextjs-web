// End to end: the people screens against a dev API with fresh test accounts (`pnpm seed:test` first):
//   flutter test integration_test/people_test.dart -d <simulator> --dart-define=OC_API_BASE=http://localhost:3001
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/main.dart' as app;
import 'package:oddsclub/models/chat_room.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';
import 'package:oddsclub/ui/views/person/person_view.dart';
import 'package:oddsclub/ui/views/search/search_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import 'helpers.dart';

void main() {
  // let the app's own pointer cancels through (a menu opening under a held finger cancels it, as on a phone)
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().shouldPropagateDevicePointerEvents = true;

  testWidgets('person card, chat request, requests screen, block and unblock', (tester) async {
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

    // start clean: no relation between Cleo and Ana
    final cleo = await OtherMember.signIn('cleo@oddsclub.test');
    final ana = await cleo.idOf('Ana Test');
    for (final a in ['block', 'unblock']) {
      await cleo.call('chat-respond', {'uid': ana, 'action': a}).catchError((_) => <String, Object?>{});
    }
    // Cleo takes requests (ask first) for this test
    await cleo.call('pm-policy', {'policy': 'request'});
    await settle(tester, const Duration(seconds: 2));

    // B2 → D1: find Cleo, open her card
    await tester.tap(find.bySemanticsLabel(t('chat.searchRooms')));
    await until(tester, find.byType(SearchView));
    await tester.enterText(find.byType(TextField), 'Cleo');
    await until(tester, find.byWidgetPredicate((w) => w is OcChatRow && w.title == 'Cleo Test'));
    await tester.tap(find.byWidgetPredicate((w) => w is OcChatRow && w.title == 'Cleo Test'));
    await until(tester, find.byType(PersonView));
    await until(tester, find.text(t('pm.send')));
    await shot(tester, 'D1-ask-first');

    // D2: the request with a note
    await tapText(tester, t('pm.send'));
    await until(tester, find.text(t('pm.noteLabel')));
    await tester.enterText(find.byType(TextField).last, 'Same coach on Saturday?');
    await tester.pump();
    await shot(tester, 'D2-send-request');
    await tapText(tester, t('pm.send'));
    await until(tester, find.text(t('app.requestSent')));
    final cleoId = chat.profiles.entries.firstWhere((e) => e.value.name == 'Cleo Test').key;
    expect(chat.relationOf(cleoId), OcRelation.sent);
    await noToast(tester);
    await shot(tester, 'D1-request-sent');

    // withdraw it from the card
    await tapText(tester, t('pm.cancel'));
    await until(tester, find.text(t('pm.send')));

    // Cleo asks Ana: D3 Received → Accept
    await cleo.call('chat-request', {'to': ana, 'note': 'Hi Ana, room on the coach?'});
    await until(tester, find.text(t('app.wantsToChat')));
    await shot(tester, 'D1-wants-to-chat');
    await noToast(tester);   // ("Request cancelled" sits over the header)
    await tester.tap(find.bySemanticsLabel(t('app.back')).last);
    await gone(tester, find.byType(PersonView));
    await tester.tap(find.bySemanticsLabel(t('app.back')).last);
    await gone(tester, find.byType(SearchView));
    await tester.pumpAndSettle();
    await noToast(tester);
    await tester.tap(find.bySemanticsLabel(t('auth.accountAria')));
    await until(tester, find.text(t('people.requests')));
    await tapText(tester, t('people.requests'));
    await until(tester, find.text('“Hi Ana, room on the coach?”'));
    await shot(tester, 'D3-received');
    await tapText(tester, t('pm.accept'));
    await until(tester, find.text(t('app.noReceived')));
    expect(chat.relationOf(cleoId), OcRelation.chatting);
    await tapText(tester, '${t('app.sent')} 0');
    await shot(tester, 'D3-sent-empty');
    await noToast(tester);
    await tester.tap(find.bySemanticsLabel(t('app.back')).last);
    await tester.pumpAndSettle();
    // (the requests screen opens from Account: back once more to the list)
    await tester.tap(find.bySemanticsLabel(t('app.back')).last);
    await tester.pumpAndSettle();

    // Ben's card from the chat header → Block (confirm) → D3b → Unblock
    await tester.tap(find.byWidgetPredicate((w) => w is OcChatRow && w.title == 'Ben Test'));
    await until(tester, find.byType(OcComposer));
    await noToast(tester);
    await tester.tap(find.byKey(const Key('conversation-header')));   // (reply quotes in the chat show the name too)
    await until(tester, find.byType(PersonView));
    await until(tester, find.text(t('app.youChat')));
    await shot(tester, 'D1-chatting');
    await tapText(tester, t('app.blockName', {'name': 'Ben Test'}));
    await until(tester, find.text(t('pm.blockConfirm', {'name': 'Ben Test'})));
    await tapText(tester, t('pm.block'));
    await until(tester, find.text(t('app.blocked')));
    await noToast(tester);
    await shot(tester, 'D1-blocked');
    await tapText(tester, t('pm.unblock'));
    await until(tester, find.text(t('pm.send')).evaluate().isNotEmpty ? find.text(t('pm.send')) : find.text(t('app.asksFirst')));
    await shot(tester, 'D1-after-unblock');

    // put Ana ↔ Ben back as the seed had it (Ben asks, Ana accepts) and leave Cleo clean
    final ben = await OtherMember.signIn('ben@oddsclub.test');
    await ben.call('chat-request', {'to': ana}).catchError((_) => <String, Object?>{});
    await settle(tester, const Duration(seconds: 2));
    final benId = chat.profiles.entries.firstWhere((e) => e.value.name == 'Ben Test').key;
    await chat.respond(benId, ApiChatRespondInputAction.accept).catchError((_) {});
    for (final a in ['block', 'unblock']) {
      await cleo.call('chat-respond', {'uid': ana, 'action': a}).catchError((_) => <String, Object?>{});
    }
  });
}
