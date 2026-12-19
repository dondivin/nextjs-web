import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/widgets/common/oc_bubble.dart';
import 'package:oddsclub/ui/widgets/common/oc_message_menu.dart';
import 'package:oddsclub/ui/widgets/common/oc_message_parts.dart';

void main() {
  const bubble = SizedBox(key: Key('bubble'), width: 160, height: 40);

  Future<void> open(WidgetTester t, {Rect? from}) async {
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () => showOcMessageMenu(c, message: bubble, mine: true, from: from, actions: const [OcMenuAction(id: 'reply', label: 'Reply')]),
          child: const Text('open'),
        ),
      ),
    ));
    await t.tap(find.text('open'));
  }

  testWidgets('the message starts where it was in the list and ends in the menu', (t) async {
    const from = Rect.fromLTWH(30, 500, 160, 40);
    await open(t, from: from);
    await t.pump();
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    final start = t.getTopLeft(find.byKey(const Key('bubble')));
    await t.pumpAndSettle();
    final end = t.getTopLeft(find.byKey(const Key('bubble')));
    expect((start - end).distance, greaterThan(20), reason: 'a few frames in, it is still on its way');
    expect((start - from.topLeft).distance, lessThan((end - from.topLeft).distance), reason: 'and nearer to where it came from than where it ends');
    expect(find.text('Reply'), findsOneWidget);
  });

  testWidgets('closing puts the message back where it came from, and a tap on an action returns its id', (t) async {
    String? picked;
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () async => picked = await showOcMessageMenu(c, message: bubble, mine: false, from: const Rect.fromLTWH(20, 100, 160, 40), actions: const [OcMenuAction(id: 'reply', label: 'Reply')]),
          child: const Text('open'),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Reply'));
    await t.pumpAndSettle();
    expect(picked, 'reply');
    expect(find.text('Reply'), findsNothing);
  });

  testWidgets('without a place (from null) the menu opens as before', (t) async {
    await open(t);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('bubble')), findsOneWidget);
    expect(find.text('Reply'), findsOneWidget);
  });

  testWidgets('a tap outside the menu, beside it or on the message closes it; a tap on a card edge does not', (t) async {
    for (final where in ['corner', 'beside', 'message']) {
      await open(t, from: const Rect.fromLTWH(30, 300, 160, 40));
      await t.pumpAndSettle();
      expect(find.text('Reply'), findsOneWidget);
      final bubbleAt = t.getCenter(find.byKey(const Key('bubble')));
      final spot = switch (where) {
        'corner' => const Offset(6, 6),
        'beside' => Offset(6, bubbleAt.dy),
        _ => bubbleAt,
      };
      await t.tapAt(spot);
      await t.pumpAndSettle();
      expect(find.text('Reply'), findsNothing, reason: 'a tap on the $where closes it');
    }
    await open(t);
    await t.pumpAndSettle();
    // (the card's own padding, just above the action)
    await t.tapAt(t.getTopLeft(find.text('Reply')) - const Offset(0, 14));
    await t.pumpAndSettle();
    expect(find.text('Reply'), findsOneWidget);
  });

  testWidgets('the answer comes only once the message is back in its place', (t) async {
    String? picked;
    var done = false;
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () async {
            picked = await showOcMessageMenu(c, message: bubble, mine: true, from: const Rect.fromLTWH(30, 500, 160, 40), actions: const [OcMenuAction(id: 'reply', label: 'Reply')]);
            done = true;
          },
          child: const Text('open'),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Reply'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(done, isFalse, reason: 'still on its way back: the list must not show it twice');
    await t.pumpAndSettle();
    expect(done, isTrue);
    expect(picked, 'reply');
  });

  testWidgets('a quoted message spans the whole bubble', (t) async {
    await t.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
      child: MaterialApp(
        theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.flat),
        home: const Scaffold(
          body: OcBubble(
            mine: false,
            author: 'Brillant',
            quote: OcReplyQuote(key: Key('quote'), name: 'Brillant', text: 'Hi'),
            text: 'Thanks for the tip yesterday, it was a really good one',
            time: '02:37',
          ),
        ),
      ),
    ));
    final quote = t.getSize(find.byKey(const Key('quote'))).width;
    final text = t.getSize(find.text('Thanks for the tip yesterday, it was a really good one')).width;
    expect(quote, greaterThan(text), reason: 'the quote is as wide as the bubble, not just its own short text');
  });
}
