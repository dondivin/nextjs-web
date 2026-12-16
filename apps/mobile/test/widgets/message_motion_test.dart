import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/ui/widgets/common/oc_arrive.dart';
import 'package:oddsclub/ui/widgets/common/oc_composer.dart';

void main() {
  testWidgets('the microphone turns into Send when there is text, and back when it is cleared', (t) async {
    final c = TextEditingController();
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: OcComposer(controller: c, hint: 'Message', onSend: () {}, sendLabel: 'Send', onMic: () {})),
    ));
    expect(find.byKey(const Key('composer-mic')), findsOneWidget);
    expect(find.byKey(const Key('composer-send')), findsNothing);
    c.text = 'hi';
    await t.pump(const Duration(milliseconds: 60));
    // (in the middle of the swap both are there: one shrinking away, one growing in)
    expect(find.byKey(const Key('composer-send')), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('composer-mic')), findsNothing);
    expect(find.byKey(const Key('composer-send')), findsOneWidget);
    c.clear();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('composer-mic')), findsOneWidget);
    expect(find.byKey(const Key('composer-send')), findsNothing);
  });

  testWidgets('a new message rises in: faint and low at first, then in its place', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: OcPop(mine: true, child: SizedBox(key: Key('b'), width: 100, height: 40))))));
    await t.pumpAndSettle();
    final settled = t.getTopLeft(find.byKey(const Key('b')));
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: OcPop(mine: false, child: SizedBox(key: Key('b2'), width: 100, height: 40))))));
    await t.pump(const Duration(milliseconds: 30));
    final opacity = t.widget<Opacity>(find.descendant(of: find.byType(OcPop), matching: find.byType(Opacity)).first).opacity;
    expect(opacity, lessThan(1));
    expect(t.getTopLeft(find.byKey(const Key('b2'))).dy, greaterThan(settled.dy));
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.byKey(const Key('b2'))).dy, closeTo(settled.dy, .5));
  });

  testWidgets('with reduce motion a new message is simply there', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: MediaQuery(data: MediaQueryData(disableAnimations: true), child: Scaffold(body: OcPop(mine: true, child: SizedBox(width: 100, height: 40)))),
    ));
    expect(t.widget<Opacity>(find.descendant(of: find.byType(OcPop), matching: find.byType(Opacity)).first).opacity, 1);
  });
}
