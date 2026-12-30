import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';
import 'package:oddsclub/services/emoji_service.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';

void main() {
  testWidgets('the row of reactions: all in sight where there is room, else the last can be slid out of the fade; the + always there', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const keys = ['love', 'like', 'laugh', 'wow', 'sad', 'pray', 'fire', 'clap'];
    for (final (w, all) in [(402.0, true), (390.0, true), (360.0, false), (320.0, false)]) {
      tester.view.physicalSize = Size(w, 800);
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(w),
        home: MediaQuery(
          data: MediaQueryData(size: Size(w, 800), disableAnimations: true),
          child: Builder(builder: (context) => TextButton(onPressed: () => showOcMessageMenu(context, message: const Text('Hi'), mine: false, reactions: [for (final k in keys) OcMenuReaction(id: k, emoji: '🔥', label: k)], actions: const [], closeLabel: 'Close', moreLabel: 'More'), child: const Text('open'))),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final plus = tester.getRect(find.byKey(const Key('react-more'))), last = find.byKey(const Key('react-clap'));
      expect(plus.right, lessThanOrEqualTo(w - 16), reason: '$w');
      expect(tester.getRect(last).right <= plus.left + .5, all, reason: '$w');
      await tester.drag(find.byKey(const Key('react-row')), const Offset(-300, 0));
      await tester.pump();
      expect(tester.getRect(last).right, lessThanOrEqualTo(plus.left - (all ? -.5 : 20)), reason: '$w, slid');
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('how far a photo is, is said on one line, however large the text: never over its ring', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: Center(
          child: SizedBox(
            width: 200,
            height: 112,
            child: OcMediaPill(moving: OcMoving(on: OcMoving.never, text: (_) => '2 of 3 · Waiting to send', waiting: true)),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    final photo = tester.getRect(find.byType(OcMediaPill)), words = tester.getRect(find.text('2 of 3 · Waiting to send'));
    expect(words.top, greaterThan(photo.center.dy + 26));
    expect(words.right, lessThanOrEqualTo(photo.right - 8));
  });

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

    // + : any emoji
    await tester.runAsync(() => locator<EmojiService>().load());
    Future<void> pick(String e) async {
      await hold();
      await tester.tap(find.byKey(const Key('react-more')));
      await settle();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await settle();
      expect(find.byKey(const Key('emoji-sheet')), findsOneWidget);
      await tester.tap(find.byKey(Key('emoji-$e')).first);
      await settle();
      expect(find.byKey(const Key('emoji-sheet')), findsNothing);
    }

    Object? key() => server.calls.where((c) => c.$1 == '/chat-api/react').last.$2['key'];
    await pick('🥰');
    expect(key(), '🥰');
    live.emit({'type': 'msg', 'm': {...m, 'reactions': {'🥰': {ana: true}}, 'lr': {'by': ana, 'k': '🥰', 'at': now + 9000}}});
    await settle();
    expect(find.descendant(of: find.byType(OcReactions), matching: find.text('🥰')), findsOneWidget);
    // it is the first one of the row now, to take it back
    await hold();
    await tester.tap(find.byKey(const Key('react-🥰')));
    await settle();
    expect(server.calls.where((c) => c.$1 == '/chat-api/react').last.$2['on'], anyOf('false', false));
    // the same emoji as one of the row: the same reaction
    await pick('😂');
    expect(key(), 'laugh');

    // many kinds: the most used, mine too, and how many more
    live.emit({'type': 'msg', 'm': {...m, 'reactions': {for (final (i, e) in ['😀', '😃', '😄', '😁', '😆', '😅', '🤣', '🙂', '🙃', '😉'].indexed) e: {for (var n = 0; n < 12 - i; n++) 'u$n': true}, '🥳': {ana: true}}}});
    await settle();
    expect(find.text('+4'), findsOneWidget);
    expect(find.text('🥳'), findsOneWidget);
    await tester.tap(find.byKey(const Key('reactions-more')));
    await settle();
    expect(find.text('+4'), findsNothing);
    expect(find.text('😉'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
