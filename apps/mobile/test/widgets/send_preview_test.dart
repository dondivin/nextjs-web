// A video or a document is seen before it goes (31 December 2026): it used to be sent by the tap that chose it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/models/video_cut.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/services/theme_service.dart';
import 'package:talkbie/services/api/generated/api_client.g.dart';
import 'package:talkbie/ui/views/send_preview/send_preview_view.dart';

import '../helpers/oc_test_services.dart';

void main() {
  testWidgets('a document: its name and size, a caption, Send gives it back; closing gives nothing', (t) async {
    await t.runAsync(() async {
      await setUpServices();
      await locator<ConfigService>().load();
    });
    final key = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(theme: locator<ThemeService>().theme, navigatorKey: key, home: const Scaffold()));
    final doc = OcPickedDoc(upload: OcUpload(bytes: List.filled(2048, 1), filename: 'plan.pdf', contentType: 'application/pdf'), name: 'plan.pdf', mime: 'application/pdf');
    Object? got = 'nothing yet';
    void open() => key.currentState!.push(MaterialPageRoute<Object?>(builder: (_) => SendPreviewView(document: doc, caption: 'The plan', to: 'Ben Test'))).then((r) => got = r);

    open();
    await t.pumpAndSettle();
    expect(find.text('plan.pdf'), findsOneWidget);
    expect(find.textContaining('PDF · '), findsOneWidget);
    expect(find.text('Ben Test'), findsOneWidget);
    expect(find.text('The plan'), findsOneWidget, reason: 'what I had typed is its caption');
    await t.tap(find.byKey(const Key('preview-close')));
    await t.pumpAndSettle();
    expect(got, isNull);

    open();
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('editor-caption')), 'For Friday ');
    await t.tap(find.byKey(const Key('editor-send')));
    await t.pumpAndSettle();
    expect((got! as OcToSend).caption, 'For Friday');
    expect(t.takeException(), isNull);
  });
}
