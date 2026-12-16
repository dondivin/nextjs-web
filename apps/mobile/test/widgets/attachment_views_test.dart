import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/ui/widgets/common/oc_message_parts.dart';
import 'package:oddsclub/utils/format.dart';

void main() {
  Widget wrap(Widget w) => MaterialApp(home: Scaffold(body: Center(child: w)));

  test('file sizes read like "240 KB" and "1.2 MB"', () {
    expect(OcFormat.size(900), '900 B');
    expect(OcFormat.size(245760), '240 KB');
    expect(OcFormat.size(1258291), '1.2 MB');
    expect(OcFormat.size(64 * 1024 * 1024), '64 MB');
  });

  testWidgets('a video shows its length and size, and a tap opens it', (t) async {
    var opened = 0;
    await t.pumpWidget(wrap(OcVideoView(thumb: null, width: 1080, height: 1920, length: '0:12', size: '3.4 MB', onTap: () => opened++)));
    expect(find.text('0:12 · 3.4 MB'), findsOneWidget);
    await t.tap(find.byIcon(Icons.play_arrow_rounded));
    expect(opened, 1);
  });

  testWidgets('a document shows its name and details, with an icon for its type', (t) async {
    await t.pumpWidget(wrap(const OcDocView(name: 'Match report.pdf', detail: 'PDF · 1.2 MB', mime: 'application/pdf')));
    expect(find.text('Match report.pdf'), findsOneWidget);
    expect(find.text('PDF · 1.2 MB'), findsOneWidget);
    expect(find.byIcon(Icons.picture_as_pdf_outlined), findsOneWidget);
    expect(OcDocView.iconOf('application/vnd.ms-excel'), Icons.table_chart_outlined);
    expect(OcDocView.iconOf('text/plain'), Icons.description_outlined);
  });
}
