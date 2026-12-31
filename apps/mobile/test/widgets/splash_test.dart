// The splash is the logo and the name, nothing that loads (owner, 2026-12-31).
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/services/start_service.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/startup/startup_view.dart';

import '../helpers/oc_test_services.dart';
import '../tool/render_store_test.dart' show loadFonts;

class _Waits extends StartService {
  @override
  Future<void> start() => Completer<void>().future;
}

void main() {
  testWidgets('the splash: the logo and the name, no bar, no line, nothing moving', (tester) async {
    await tester.runAsync(setUpServices);
    if (locator.isRegistered<StartService>()) locator.unregister<StartService>();
    locator.registerSingleton<StartService>(_Waits());
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(debugShowCheckedModeBanner: false, theme: OcTheme.build(OcTheme.fallback.palette, OcTheme.fallback.style), home: const StartupView())));
    if (Platform.environment['OUT'] != null) {
      await tester.runAsync(loadFonts);
      await tester.runAsync(() => precacheImage(const AssetImage('assets/brand/talkbie_mark.png'), key.currentContext!));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widgetList<Text>(find.byType(Text)).map((t) => t.data), ['TalkBie']);
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
    if (Platform.environment['OUT'] case final out?) {
      await tester.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
        File(out).writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
    }
  });
}
