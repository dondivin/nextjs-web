import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/ui/widgets/common/oc_composer.dart';
import 'package:oddsclub/ui/widgets/common/oc_message_parts.dart';

void main() {
  Widget wrap(Widget w) => MaterialApp(home: Scaffold(body: Center(child: w)));

  testWidgets('not the one in the player: the length shows, no progress', (t) async {
    await t.pumpWidget(wrap(const OcVoiceView(peaks: [50, 60, 70, 80], length: '0:20', seconds: 20)));
    expect(find.text('0:20'), findsOneWidget);
  });

  testWidgets('the one in the player: the time counts up with the position', (t) async {
    final pos = StreamController<Duration>();
    addTearDown(pos.close);
    await t.pumpWidget(wrap(OcVoiceView(peaks: const [50, 60, 70, 80], length: '0:20', seconds: 20, position: pos.stream, playing: true)));
    expect(find.text('0:00'), findsOneWidget);
    pos.add(const Duration(seconds: 7));
    await t.pump();
    expect(find.text('0:07'), findsOneWidget);
    expect(find.text('0:20'), findsNothing);
  });

  testWidgets('a tap on the waveform goes there; a drag goes where the finger ends', (t) async {
    final to = <double>[];
    await t.pumpWidget(wrap(OcVoiceView(peaks: const [50, 60, 70, 80], length: '0:20', seconds: 20, onSeek: to.add)));
    final wave = find.byKey(const Key('voice-wave'));
    final box = t.getRect(wave);
    await t.tapAt(Offset(box.left + box.width * .5, box.center.dy));
    expect(to.single, closeTo(.5, .02));
    to.clear();
    final g = await t.startGesture(Offset(box.left + box.width * .1, box.center.dy));
    for (var i = 1; i <= 7; i++) {
      await g.moveTo(Offset(box.left + box.width * (.1 + .1 * i), box.center.dy));
      await t.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await t.pump();
    expect(to.single, closeTo(.8, .05));
  });

  testWidgets('the speed button: only while it is in the player; a tap asks for the next speed', (t) async {
    var taps = 0;
    Widget voice({Stream<Duration>? position}) => wrap(OcVoiceView(
        peaks: const [50, 60, 70, 80], length: '0:20', seconds: 20, position: position, playing: position != null,
        speed: position == null ? null : '1.5×', speedLabel: 'Speed', onSpeed: () => taps++));
    await t.pumpWidget(voice());
    expect(find.byKey(const Key('voice-speed')), findsNothing);
    await t.pumpWidget(voice(position: const Stream.empty()));
    expect(find.text('1.5×'), findsOneWidget);
    await t.tap(find.byKey(const Key('voice-speed')));
    expect(taps, 1);
  });

  testWidgets('the recording bar takes the message bar\'s place, and the bar comes back', (t) async {
    final c = TextEditingController();
    Widget bar({Widget? recording}) => wrap(OcComposer(controller: c, hint: 'Message', onSend: () {}, sendLabel: 'Send', onMic: () {}, recording: recording));
    await t.pumpWidget(bar());
    expect(find.byKey(const Key('composer-mic')), findsOneWidget);
    await t.pumpWidget(bar(recording: const SizedBox(key: Key('rec'), height: 46, width: 200)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('rec')), findsOneWidget);
    expect(find.byKey(const Key('composer-mic')), findsNothing);
    await t.pumpWidget(bar());
    await t.pumpAndSettle();
    expect(find.byKey(const Key('rec')), findsNothing);
    expect(find.byKey(const Key('composer-mic')), findsOneWidget);
  });
}
