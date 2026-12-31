// A photo, a video or a GIF with nothing written under it carries its time itself, as in WhatsApp (31 December 2026): there was
// an empty strip under it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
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
}
