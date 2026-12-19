import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';

void main() {
  testWidgets('the message menu opens again after a reaction (live message, server echo)', (tester) async {
    late FakeServer server;
    late FakeLive live;
    await tester.runAsync(() async {
      final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
      server = s.server;
      live = s.live;
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
    });
    // created in the test's own (fake) time, so its change notices run on pump
    locator<ChatService>().attach();
    live.emit(fixture('hello_member.json'));
    server.on('/chat-api/react', (_) => {'ok': true});
    server.on('/chat-api/receipt', (_) => {'ok': true});
    server.on('/chat-api/presence', (_) => {'ok': true});
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.pumpWidget(const MaterialApp(home: ConversationView(roomId: 'pm:$ben')));
    await settle();
    final now = DateTime.now().millisecondsSinceEpoch;
    final m = {'id': 'live1', 'by': ben, 'text': 'Yes! Row F', 'ts': now, 'room': 'pm:${ana}_$ben', 'reply': null, 'reactions': <String, Object?>{}};
    live.emit({'type': 'msg', 'm': m});
    await settle();
    final t = locator<ConfigService>().t;
    // held like a finger: the menu opens while it is still down, then it lifts
    Future<void> hold() async {
      final g = await tester.startGesture(tester.getTopLeft(find.text('Yes! Row F')) + const Offset(8, 6));
      await tester.pump(const Duration(milliseconds: 900));
      await g.up();
      await settle();
    }

    await hold();
    expect(find.text(t('chat.reply')), findsOneWidget, reason: 'first');
    await tester.tap(find.byKey(const Key('react-fire')));
    await settle();
    live.emit({'type': 'msg', 'm': {...m, 'reactions': {'fire': {ana: true}}, 'lr': {'by': ana, 'k': 'fire', 'at': now + 1000}}});
    await settle();
    await hold();
    expect(find.text(t('chat.reply')), findsOneWidget, reason: 'second');
    // eight reactions, the heart first; the football one is gone
    for (final k in ['love', 'like', 'laugh', 'wow', 'sad', 'pray', 'fire', 'clap']) {
      expect(find.byKey(Key('react-$k')), findsOneWidget, reason: k);
    }
    expect(find.byKey(const Key('react-goal')), findsNothing);
    await tester.tap(find.byKey(const Key('react-love')));
    await settle();
    expect(server.calls.where((c) => c.$1 == '/chat-api/react').last.$2['key'], 'love');
    live.emit({'type': 'msg', 'm': {...m, 'reactions': {'goal': {ben: true}}}});
    await settle();
    expect(find.text('⚽'), findsOneWidget, reason: 'an old football reaction still shows under the message');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
