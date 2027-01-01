// The motion every page has (OcSections) and what turns into something else (OcChange, OcMark, OcPulse, OcButton):
// it moves when it should, only then, and never when the phone asks for less motion.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

// (one theme: a new one would fade in, and count as motion)
final _theme = OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first);
Widget app(Widget child, {bool still = false}) => MediaQuery(
      data: MediaQueryData(size: const Size(390, 844), disableAnimations: still),
      child: MaterialApp(theme: _theme, home: Scaffold(body: child)),
    );
Widget list(List<Widget> children) => OcSections(children: children, builder: (_, pieces) => ListView(children: pieces));

double seen(WidgetTester tester, Finder f) => tester.widget<FadeTransition>(find.ancestor(of: f, matching: find.byType(FadeTransition)).first).opacity.value;

void main() {

  testWidgets('a page opens piece by piece, then stands still', (tester) async {
    await tester.pumpWidget(app(list(const [Text('one'), Card(child: Text('two')), Text('three')])));
    expect([for (final x in ['one', 'two', 'three']) seen(tester, find.text(x))], [0, 0, 0]);
    await tester.pump(const Duration(milliseconds: 120));
    final a = seen(tester, find.text('one')), b = seen(tester, find.text('two')), c = seen(tester, find.text('three'));
    expect(a > b && b >= c, isTrue, reason: '$a $b $c');
    await tester.pumpAndSettle();
    expect([for (final x in ['one', 'two', 'three']) seen(tester, find.text(x))], [1, 1, 1]);
  });

  testWidgets('what comes later moves; what was there does not, and a field keeps its text and the keyboard', (tester) async {
    final text = TextEditingController();
    final focus = FocusNode();
    Widget page(List<Widget> more, String name) => app(list([Text(name), ...more, TextField(controller: text, focusNode: focus)]));
    await tester.pumpWidget(page(const [], 'Ana'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'half');
    expect(focus.hasFocus, isTrue);
    await tester.pumpWidget(page(const [], 'Ben'));
    expect(seen(tester, find.text('Ben')), 1, reason: 'new words in a row are not a new row');
    await tester.pumpWidget(page(const [Card(child: Text('loaded'))], 'Ben'));
    expect([seen(tester, find.text('loaded')), seen(tester, find.text('Ben')), seen(tester, find.byType(TextField))], [0, 1, 1]);
    await tester.pumpAndSettle();
    expect([seen(tester, find.text('loaded')), text.text, focus.hasFocus], [1, 'half', true]);
    focus.dispose();
    text.dispose();
  });

  testWidgets('scrolled into view: just there', (tester) async {
    await tester.pumpWidget(app(list([for (var i = 0; i < 40; i++) SizedBox(height: 100, child: Text('row $i'))])));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pump();
    expect(seen(tester, find.text('row 21')), 1);
  });

  testWidgets('less motion: everything is there in the first frame, and nothing runs', (tester) async {
    await tester.pumpWidget(app(still: true, Column(children: [Expanded(child: list(const [Text('one'), Card(child: Text('two'))])), const OcMark(true), const OcPulse(child: Text('here'))])));
    expect([seen(tester, find.text('one')), seen(tester, find.text('two')), tester.hasRunningAnimations], [1, 1, false]);
    await tester.pumpWidget(app(still: true, Column(children: [Expanded(child: list(const [Text('one'), Card(child: Text('two')), Icon(Icons.add)])), const OcMark(false), const OcPulse(child: Text('here'))])));
    await tester.pump();
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a mark turns into its tick; what leaves is not read out', (tester) async {
    final reader = tester.ensureSemantics();
    Widget w(int n) => app(Column(children: [OcMark(n > 0), OcChange(value: n, child: Text('n $n'))]));
    await tester.pumpWidget(w(0));
    await tester.pumpAndSettle();
    await tester.pumpWidget(w(1));
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect([find.semantics.byLabel('n 0').evaluate().length, find.semantics.byLabel('n 1').evaluate().length], [0, 1]);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsNothing);
    reader.dispose();
  });

  testWidgets('the rings go only while something is going on', (tester) async {
    await tester.pumpWidget(app(const OcPulse(child: Text('looking'))));
    await tester.pump(const Duration(seconds: 3));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(app(const OcPulse(live: false, child: Text('looking'))));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  // The rule (29 December 2026): every page has motion. A page gets it from OcPage; one that draws its own frame has to
  // use a shared motion piece. A new page that has neither fails here.
  test('every page has motion', () {
    final moves = RegExp(r'\b(OcPage|OcLangPage|OcMapPage|OcRoomFormPage|OcSections|OcArrive|OcSwap|OcPlop|OcPop|OcChange|AnimatedSwitcher|AnimatedOpacity|AnimatedContainer|TweenAnimationBuilder|AnimationController)\b');
    final still = <String>[];
    var pages = 0;
    for (final d in Directory('lib/ui/views').listSync().whereType<Directory>()) {
      final code = [for (final f in d.listSync(recursive: true).whereType<File>()) if (f.path.endsWith('.dart')) f.readAsStringSync()].join('\n');
      if (d.path.endsWith('/foundations')) continue;   // (the developers' gallery, not in the app people get)
      if (d.path.endsWith('/startup')) continue;   // (the logo and the name, still: owner, 2026-12-31, splash_test.dart)
      if (!code.contains('StackedView<') && !code.contains('ViewModelBuilder<')) continue;
      pages++;
      if (!moves.hasMatch(code)) still.add(d.path);
    }
    expect(File('lib/ui/widgets/common/oc_lang_list.dart').readAsStringSync(), contains('OcPage('));   // (what OcLangPage moves with)
    expect(File('lib/ui/widgets/common/oc_map.dart').readAsStringSync(), contains('OcSections('));   // (and OcMapPage)
    expect(File('lib/ui/widgets/common/oc_room_form_page.dart').readAsStringSync(), contains('OcPage('));   // (and OcRoomFormPage)
    expect(pages, greaterThan(40));
    expect(still, isEmpty);
  });
}
