import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/ui/widgets/common/oc_text_field.dart';

void main() {
  Widget app(String? error) => MaterialApp(home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: OcTextField(label: 'Code', help: 'Six digits', error: error))));

  testWidgets('an error grows open under the field, and the help line comes back when it is gone', (t) async {
    await t.pumpWidget(app(null));
    expect(find.text('Six digits'), findsOneWidget);
    await t.pumpWidget(app('Wrong code. 4 tries left.'));
    await t.pump(const Duration(milliseconds: 60));
    expect(find.text('Wrong code. 4 tries left.'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('Six digits'), findsNothing);
    expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    await t.pumpWidget(app(null));
    await t.pumpAndSettle();
    expect(find.text('Wrong code. 4 tries left.'), findsNothing);
    expect(find.text('Six digits'), findsOneWidget);
  });

  testWidgets('a new error shakes the field, then it is still again', (t) async {
    await t.pumpWidget(app(null));
    final still = t.getTopLeft(find.byType(TextField));
    await t.pumpWidget(app('Wrong code.'));
    await t.pump(const Duration(milliseconds: 40));
    await t.pump(const Duration(milliseconds: 40));
    expect(t.getTopLeft(find.byType(TextField)).dx, isNot(closeTo(still.dx, .01)), reason: 'moving');
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.byType(TextField)).dx, closeTo(still.dx, .01), reason: 'back in place');
  });

  testWidgets('with reduce motion there is no shake', (t) async {
    Widget quiet(String? e) => MaterialApp(home: MediaQuery(data: const MediaQueryData(disableAnimations: true), child: Scaffold(body: OcTextField(label: 'Code', error: e))));
    await t.pumpWidget(quiet(null));
    final still = t.getTopLeft(find.byType(TextField));
    await t.pumpWidget(quiet('Wrong code.'));
    await t.pump(const Duration(milliseconds: 60));
    expect(t.getTopLeft(find.byType(TextField)).dx, closeTo(still.dx, .01));
  });
}
