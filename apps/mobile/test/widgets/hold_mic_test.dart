import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/ui/widgets/common/oc_composer.dart';

void main() {
  late List<String> log;
  late ValueNotifier<Offset> offset;

  Widget app({Widget? holdBar}) => MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: OcComposer(
          controller: TextEditingController(),
          hint: 'Message',
          onSend: () {},
          sendLabel: 'Send',
          onMic: () => log.add('tap'),
          onMicHoldStart: () => log.add('start'),
          onMicHoldMove: (o) => offset.value = o,
          onMicRelease: (r) => log.add(r.name),
          holdBar: holdBar,
        ),
      ),
    ),
  );

  setUp(() {
    log = [];
    offset = ValueNotifier(Offset.zero);
  });

  testWidgets('a quick press is a tap: the recording starts with its own bar', (t) async {
    await t.pumpWidget(app());
    await t.tap(find.byKey(const Key('composer-mic')));
    await t.pump(const Duration(milliseconds: 400));
    expect(log, ['tap']);
  });

  testWidgets('hold and let go: it starts, then sends', (t) async {
    await t.pumpWidget(app());
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('composer-mic'))));
    await t.pump(const Duration(milliseconds: 300));
    expect(log, ['start']);
    await g.up();
    await t.pump();
    expect(log, ['start', 'send']);
  });

  testWidgets('hold and slide left: it is thrown away', (t) async {
    await t.pumpWidget(app());
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('composer-mic'))));
    await t.pump(const Duration(milliseconds: 300));
    for (var i = 1; i <= 8; i++) {
      await g.moveBy(const Offset(-18, 0));
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(offset.value.dx, lessThan(-90));
    await g.up();
    await t.pump();
    expect(log, ['start', 'cancel']);
  });

  testWidgets('hold and slide up: it locks', (t) async {
    await t.pumpWidget(app());
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('composer-mic'))));
    await t.pump(const Duration(milliseconds: 300));
    for (var i = 1; i <= 8; i++) {
      await g.moveBy(const Offset(0, -14));
      await t.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await t.pump();
    expect(log, ['start', 'lock']);
  });

  testWidgets('the hold bar shows the time and "Slide to cancel", and says what a slide up does', (t) async {
    final o = ValueNotifier(Offset.zero);
    await t.pumpWidget(app(holdBar: OcHoldBar(time: '0:05', offset: o, cancelText: 'Slide to cancel', lockText: 'Release to lock')));
    expect(find.text('0:05'), findsOneWidget);
    expect(find.text('‹ Slide to cancel'), findsOneWidget);
    o.value = const Offset(0, -100);
    await t.pump();
    expect(find.text('Release to lock'), findsOneWidget);
    o.value = const Offset(-120, 0);
    await t.pump();
    expect(find.text('‹ Slide to cancel'), findsOneWidget);
  });

  testWidgets('a recording kept to listen to: play, delete and send are there', (t) async {
    final log2 = <String>[];
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: OcDraftBar(
          peaks: const [40, 60, 80],
          length: '0:09',
          seconds: 9,
          playing: false,
          position: null,
          onPlay: () => log2.add('play'),
          onSeek: (f) => log2.add('seek'),
          onDelete: () => log2.add('delete'),
          onSend: () => log2.add('send'),
        ),
      ),
    ));
    expect(find.text('0:09'), findsOneWidget);
    await t.tap(find.byIcon(Icons.play_arrow_rounded));
    await t.tap(find.byKey(const Key('draft-delete')));
    await t.tap(find.byKey(const Key('draft-send')));
    expect(log2, ['play', 'delete', 'send']);
  });

  testWidgets('a long recording: its sound waves stay inside the bar (they went over the pause button after 15 seconds)', (t) async {
    t.view.physicalSize = const Size(320, 200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: OcRecordingBar(time: '12:07', levels: List.filled(40, .8), onCancel: () {}, onSend: () {}, onReview: () {})),
    ));
    expect(t.takeException(), isNull);
    expect(t.getSize(find.byType(OcRecordingBar)).height, 46);
  });
}
