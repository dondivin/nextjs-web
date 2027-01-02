// A photo, a video or a GIF with nothing written under it carries its time itself, as in WhatsApp (31 December 2026): there was
// an empty strip under it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/ui/common/theme/oc_bubble_style.dart';
import 'package:talkbie/ui/common/theme/oc_chat_look.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_surfaces.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

void main() {
  for (final style in OcStyle.values) {
    testWidgets('$style: over the picture without words, under it with words', (t) async {
      Widget app(String words) => MaterialApp(
            theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, style),
            home: Scaffold(body: Column(children: [OcBubble(mine: true, text: words, time: '12:23', tick: OcTick.read, wide: true, picture: true, media: const SizedBox(key: Key('pic'), width: 240, height: 300))])),
          );
      await t.pumpWidget(app(''));
      final pic = t.getRect(find.byKey(const Key('pic'))), time = t.getRect(find.text('12:23'));
      expect(pic.contains(time.topLeft) && pic.contains(time.bottomRight), isTrue);
      expect(find.text('12:23'), findsOneWidget);
      expect(t.getRect(find.byType(OcBubble)).bottom - pic.bottom, lessThan(16));
      await t.pumpWidget(app('Look'));
      expect(t.getRect(find.text('12:23')).top, greaterThan(t.getRect(find.byKey(const Key('pic'))).bottom));
      expect(t.takeException(), isNull);
    });
  }

  // (2 January 2027: a map or a photo up to the edge cut the tail off from the bubble)
  for (final shape in OcBubbleShape.values) {
    testWidgets('${shape.name}: the bubble shows around a picture, and a wider bubble is filled', (t) async {
      const pic = Key('pic'), frame = OcBubbleStyle.frame;
      Future<(Rect, Rect)> put({required bool mine, String? author, String? text}) async {
        await t.pumpWidget(MaterialApp(
          theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.flat, look: OcChatLook(bubble: shape)),
          home: Scaffold(body: Column(children: [OcBubble(mine: mine, author: author, text: text, time: '12:23', wide: true, picture: true, media: const SizedBox(key: pic, width: 200, height: 150))])),
        ));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        final stripe = OcBubbleStyle(shape: shape, mine: mine).padding, box = t.getRect(find.byType(OcSurface));
        return (stripe.deflateRect(box), t.getRect(find.byKey(pic)));
      }

      for (final mine in [true, false]) {
        final (box, at) = await put(mine: mine);
        expect([at.left - box.left, at.top - box.top, box.right - at.right, box.bottom - at.bottom], everyElement(closeTo(frame, .01)));
        final (wider, filled) = await put(mine: mine, author: 'Somebody with quite a long name');
        expect(wider.width, greaterThan(box.width));
        expect([filled.left - wider.left, wider.right - filled.right], everyElement(closeTo(frame, .01)));
        // (words under it have their own room)
        final (said, over) = await put(mine: mine, text: 'Look');
        expect([over.left - said.left, over.top - said.top], everyElement(closeTo(frame, .01)));
      }
      final style = OcBubbleStyle(shape: shape, mine: true), edge = Radius.circular(OcBubbleStyle.edge(shape));
      expect(style.picture(above: true, below: true), BorderRadius.all(edge));
      expect(style.picture().bottomLeft.x, lessThanOrEqualTo(edge.x > style.corners.bottomLeft.x ? edge.x : style.corners.bottomLeft.x));
    });
  }
}
