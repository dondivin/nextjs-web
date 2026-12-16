import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/ui/views/picture_viewer/picture_viewer_view.dart';

void main() {
  Future<TransformationController> open(WidgetTester t) async {
    await t.pumpWidget(const MaterialApp(home: PictureViewerView(url: 'file:///none.jpg', heroTag: 'm1')));
    await t.pump();
    return t.widget<InteractiveViewer>(find.byType(InteractiveViewer)).transformationController!;
  }

  testWidgets('double tap zooms in where the finger is, and double tap again zooms out', (t) async {
    final c = await open(t);
    expect(c.value.getMaxScaleOnAxis(), 1);
    final at = t.getCenter(find.byType(InteractiveViewer)) + const Offset(60, 40);
    await t.tapAt(at);
    await t.pump(const Duration(milliseconds: 40));
    await t.tapAt(at);
    await t.pumpAndSettle();
    expect(c.value.getMaxScaleOnAxis(), closeTo(2.5, .01));
    await t.tapAt(at);
    await t.pump(const Duration(milliseconds: 40));
    await t.tapAt(at);
    await t.pumpAndSettle();
    expect(c.value.getMaxScaleOnAxis(), closeTo(1, .01));
  });

  Future<void> openOnTop(WidgetTester t) async {
    await t.pumpWidget(MaterialApp(
      home: Builder(builder: (c) => TextButton(onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => const PictureViewerView(url: 'file:///none.jpg'))), child: const Text('open'))),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
  }

  testWidgets('not zoomed: a long drag down closes the viewer', (t) async {
    await openOnTop(t);
    await t.drag(find.byType(InteractiveViewer), const Offset(0, 260));
    await t.pumpAndSettle();
    expect(find.byType(PictureViewerView), findsNothing);
  });

  testWidgets('zoomed: a drag down does not close it', (t) async {
    await openOnTop(t);
    final at = t.getCenter(find.byType(InteractiveViewer));
    await t.tapAt(at);
    await t.pump(const Duration(milliseconds: 40));
    await t.tapAt(at);
    await t.pumpAndSettle();
    await t.drag(find.byType(InteractiveViewer), const Offset(0, 260));
    await t.pumpAndSettle();
    expect(find.byType(PictureViewerView), findsOneWidget);
  });
}
