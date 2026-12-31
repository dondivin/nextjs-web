// The bubble shapes (F6): the website's set and ours, each different, readable in every look.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/ui/common/theme/oc_bubble_style.dart';
import 'package:talkbie/ui/common/theme/oc_chat_look.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/appearance/appearance_view.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

void main() {
  test('every shape of the website is here, and a choice made before is kept', () {
    expect(OcBubbleShape.values.map((b) => b.name), containsAll(['classic', 'curl', 'pill', 'card', 'outline', 'comic', 'leaf']));
    for (final old in ['soft', 'pill', 'square']) {
      expect(OcChatLook.fromJson({'b': old}).shape.name, old);
    }
    // (before there were chat themes everybody had Rounded without choosing it: they get the app's own, with a tail)
    expect(OcChatLook.fromJson({'b': 'rounded'}).shape, OcChatTheme.app.bubble);
    expect(OcChatLook.fromJson({'t': 'app', 'b': 'rounded'}).shape, OcBubbleShape.rounded);
    expect(OcBubbleStyle(shape: OcChatTheme.app.bubble, mine: true).tail, isNotNull);
  });

  test('no two shapes are drawn the same', () {
    final seen = <Object>{};
    for (final b in OcBubbleShape.values) {
      final s = OcBubbleStyle(shape: b, mine: false), p = ocPalettes[ocDefaultPalette]!, look = s.surface(p, OcStyle.flat);
      expect(seen.add((s.corners, s.tail, s.padding, look.color, look.shadows.length, look.insets.length)), isTrue, reason: b.name);
    }
  });

  test('no two shapes look alike on a message of one line', () {
    // (drawn like nothing else: a line around it, a shadow, a stripe, or no bubble at all)
    const ownLook = {OcBubbleShape.card, OcBubbleShape.outline, OcBubbleShape.comic, OcBubbleShape.lines};
    const r = Rect.fromLTWH(12, 0, 110, 39);
    final plain = OcBubbleShape.offered().where((b) => !ownLook.contains(b)).toList();
    Path of(OcBubbleShape b) => OcBubbleStyle(shape: b, mine: true).border().getOuterPath(r);
    for (final (i, a) in plain.indexed) {
      for (final b in plain.skip(i + 1)) {
        final x = of(a), y = of(b);
        var off = 0;
        for (var px = 0; px < 136; px++) {
          for (var py = 0; py < 40; py++) {
            final at = Offset(px + .5, py + .5);
            if (x.contains(at) != y.contains(at)) off++;
          }
        }
        expect(off, greaterThan(60), reason: '${a.name} and ${b.name} differ by $off points only');
      }
    }
    expect(OcBubbleShape.offered(), isNot(contains(OcBubbleShape.soft)));
    expect(OcBubbleShape.offered(has: OcBubbleShape.soft), contains(OcBubbleShape.soft), reason: 'who chose it before still sees it');
  });

  test('the tail: at the top of a run, or at its end; the run stays in line', () {
    OcBubbleStyle s(OcBubbleShape b, {bool first = true, bool last = true}) => OcBubbleStyle(shape: b, mine: true, first: first, last: last);
    expect((s(OcBubbleShape.classic, last: false).tail, s(OcBubbleShape.classic, first: false).tail), (OcBubbleTail.top, null));
    expect((s(OcBubbleShape.curl, last: false).tail, s(OcBubbleShape.curl, first: false).tail), (null, OcBubbleTail.bottom));
    expect(s(OcBubbleShape.curl, last: false).room, s(OcBubbleShape.curl).room);
    const r = Rect.fromLTWH(10, 10, 100, 40);
    expect(s(OcBubbleShape.curl).border().getOuterPath(r).getBounds().right, closeTo(110 + OcBubbleStyle.tailWidth, .5));
    expect(const OcBubbleStyle(shape: OcBubbleShape.classic, mine: false).border().getOuterPath(r).getBounds().left, lessThan(10 - OcBubbleStyle.tailWidth + 1.5));
  });

  test('an outlined message is written in a colour that can be read, in every theme', () {
    for (final p in [...ocPalettes.values, for (final t in OcChatTheme.all) ?t.palette]) {
      for (final mine in [true, false]) {
        final s = OcBubbleStyle(shape: OcBubbleShape.outline, mine: mine), q = s.inside(p);
        final back = Color.alphaBlend(s.surface(p, OcStyle.flat).color!, p.ground);
        expect(_contrast(mine ? q.myText : q.ink, back), greaterThan(4.5), reason: '${p.id} mine=$mine');
        expect(_contrast(mine ? q.myMeta : q.inkSoft, back), greaterThan(3), reason: '${p.id} mine=$mine, the time');
      }
    }
  });

  testWidgets('every shape × style draws text, a quote, a voice message, a failed and a found one', (tester) async {
    for (final b in OcBubbleShape.values) {
      for (final style in OcStyle.values) {
        await tester.pumpWidget(MediaQuery(
          data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
          child: MaterialApp(
            key: ValueKey((b, style)),   // (a new app each time: else the theme before is still on its way out)
            theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, style, look: OcChatLook(bubble: b)),
            home: Scaffold(
              body: ListView(children: [
                const OcBubble(mine: false, author: 'Ben', text: 'Yes', time: '20:15', last: false),
                const OcBubble(mine: true, text: 'Goal!', time: '20:14', saved: true, quote: OcReplyQuote(name: 'Ben', text: 'Yes', mine: true)),
                OcBubble(mine: true, time: '20:14', media: OcVoiceWords(mine: true, text: 'We leave at noon', voice: OcVoiceView(peaks: const [1, 50], length: '0:07', mine: true, onPlay: () {}))),
                const OcBubble(mine: true, text: 'Lost', failed: 'Tap to retry'),
                const OcBubble(mine: false, text: 'Found', focused: true),
              ]),
            ),
          ),
        ));
        await tester.pump();
        expect(tester.element(find.byType(OcBubble).first).ocLook.shape, b);
        expect(tester.takeException(), isNull, reason: '${b.name} / ${style.id}');
      }
    }
  });

  testWidgets('the Bubbles page offers them all by name', (tester) async {
    await tester.runAsync(() async {
      await setUpServices();
      await locator<ConfigService>().load();
    });
    tester.view.physicalSize = const Size(1170, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.flat), home: const AppearanceView(chats: true)));
    await tester.pumpAndSettle();
    expect(find.text(locator<ConfigService>().t('app.own')), findsOneWidget, reason: 'the ones with a tail: they come with the theme');
    for (final b in OcBubbleShape.offered().where((b) => b != OcChatTheme.app.bubble)) {
      // (a font is called Rounded too)
      expect(find.descendant(of: find.byKey(Key('bubble-${b.name}')), matching: find.text(locator<ConfigService>().t('app.bubble.${b.name}'))), findsOneWidget, reason: b.name);
    }
  });
}
