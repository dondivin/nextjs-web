import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/sync_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_items.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2';

Future<FakeServer> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  // an older message, kept on the phone (not in the conversation yet) holds the first "coach"
  final base = DateTime.now().millisecondsSinceEpoch - 3600000;
  await locator<SyncService>().messages.put([
    ApiMessage.fromJson({'id': 'o1', 'by': ben, 'text': 'Which coach are you on?', 'ts': base - 1000, 'room': 'lounge', 'reply': null, 'reactions': <String, Object?>{}}),
  ]);
  var n = 0;
  for (final text in ['Coach leaves at 9 from the back gate', 'Saving the back seats', 'The COACH is here']) {
    s.live.emit({'type': 'msg', 'm': {'id': 'm${n++}', 'by': ben, 'text': text, 'ts': base + n * 1000, 'room': 'lounge', 'reply': null, 'reactions': <String, Object?>{}}});
  }
  await settled();
  return s.server;
}

void main() {
  test('search: on the phone (older stored ones too, no server), any case, newest first; up and down; the list reads from the result', () async {
    final server = await member();
    final m = ConversationViewModel(roomId: 'lounge');
    m.startSearch();
    m.searchText.text = 'coach';
    await m.search('coach');
    expect(server.paths, isNot(contains('/chat-api/history')), reason: 'the phone answers: no wait for the server');
    expect(m.results.map((x) => x.id), ['o1', 'm0', 'm2']);
    expect(m.searchHit!.id, 'm2');
    expect(m.searchCount, '3 of 3');
    await m.searchOlder();
    expect(m.searchHit!.id, 'm0');
    expect(m.readingDown, isTrue);
    final shown = [for (final i in m.items) if (i is OcMessageItem) i.m.id];
    expect(shown.indexOf('m0'), greaterThan(0), reason: 'context above the result');
    expect(shown, contains('m0'));
    expect(m.items.whereType<OcStartItem>(), isEmpty);
    m.searchText.text = 'zzz';
    await m.search('zzz');
    expect(m.results, isEmpty);
    expect(m.readingDown, isFalse);
    m.stopSearch();
    expect(m.searching, isFalse);
    m.dispose();
  });

  testWidgets('the search bar replaces the composer; the word is marked', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(member);
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
      child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const ConversationView(roomId: 'lounge')),
    ));
    await tester.pump();
    await tester.tap(find.byKey(const Key('search-start')));
    await tester.pump();
    expect(find.byType(OcComposer), findsNothing);
    await tester.runAsync(() async {
      await tester.enterText(find.descendant(of: find.byKey(const Key('search-field')), matching: find.byType(TextField)), 'coach');
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(find.text('3 of 3'), findsOneWidget);
    final marked = tester.widgetList<RichText>(find.byType(RichText)).where((r) => r.text.toPlainText() == 'The COACH is here');
    expect(marked, isNotEmpty);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('search-done')));
    await tester.pump();
    expect(find.byType(OcComposer), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
