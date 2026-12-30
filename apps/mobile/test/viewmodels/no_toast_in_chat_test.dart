// Owner's rule: no toast over a chat, whoever speaks. A confirmation says nothing; a problem is a line over the message box.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/toast_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';
import 'package:stacked_services/stacked_services.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2', pm = 'pm:$ben';

void main() {
  test('the chat never asks for a toast itself', () {
    for (final f in Directory('lib/ui/views/conversation').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      expect(f.readAsStringSync(), isNot(matches(RegExp(r'[tT]oasts?(Service>\(\))?\s*\.show\('))), reason: f.path);
    }
  });

  testWidgets('over a chat: nothing, or a line; on another page: a toast, gone when the chat is back', (tester) async {
    await tester.runAsync(() async {
      final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      locator<ChatService>().attach();
      s.live.emit(fixture('hello_member.json'));
      await settled();
      for (final p in ['receipt', 'presence']) {
        s.server.on('/chat-api/$p', (_) => {'ok': true});
      }
    });
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final key = StackedService.navigatorKey!, toasts = locator<ToastService>();
    await tester.pumpWidget(MaterialApp(navigatorKey: key, theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.flat), home: const ConversationView(roomId: pm)));
    await tester.pump(const Duration(seconds: 1));

    toasts.show('Copied', kind: OcToastKind.ok);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(OcChatNote), findsNothing);
    expect(find.byType(OcToast), findsNothing);
    expect(find.text('Copied'), findsNothing);

    toasts.show('They are in another call');
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(OcToast), findsNothing);
    expect(find.widgetWithText(OcChatNote, 'They are in another call'), findsOneWidget);

    // it goes when I write
    await tester.enterText(find.byType(TextField).first, 'h');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(OcChatNote), findsNothing);

    // or by itself
    toasts.show('Too big', kind: OcToastKind.bad);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(OcChatNote), findsOneWidget);
    await tester.pump(ConversationViewModel.noteStays);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(OcChatNote), findsNothing);

    // a page over the chat has its toasts; back in the chat they are gone
    key.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('Info'))));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    toasts.show('Saved', kind: OcToastKind.ok);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(OcToast), findsOneWidget);
    key.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(OcToast), findsNothing);

    // signed out: said over the next screen, never lost
    toasts.show('Signed out', leaving: true);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(OcToast), findsOneWidget);
    toasts.hide();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
