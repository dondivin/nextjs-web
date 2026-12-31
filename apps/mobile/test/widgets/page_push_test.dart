// The next page pushes this one out (owner, 31 December 2026: "it just looks like sliding but it fades"): the app's real
// routes, measured frame by frame.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/services/theme_service.dart';
import 'package:talkbie/ui/common/oc_transitions.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/common/theme/oc_tokens.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';

import '../helpers/oc_test_services.dart';

const wide = 390.0;

Widget page(String name) => ColoredBox(key: Key(name), color: Colors.white, child: Center(child: Text(name)));

void main() {
  final nav = GlobalKey<NavigatorState>();
  setUp(() async => setUpServices());

  Future<void> start(WidgetTester t, TargetPlatform os, {bool still = false, TextDirection dir = TextDirection.ltr}) async {
    debugDefaultTargetPlatformOverride = os;
    t.view.physicalSize = const Size(wide, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      navigatorKey: nav,
      theme: locator<ThemeService>().theme,
      builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: still), child: Directionality(textDirection: dir, child: w!)),
      // (as the chat list comes: a page with its own way in)
      onGenerateRoute: (s) => PageRouteBuilder<void>(pageBuilder: (_, _, _) => page('chats'), transitionsBuilder: ocFade),
    ));
    await t.pumpAndSettle();
  }

  double? left(WidgetTester t, String name) {
    final f = find.byKey(Key(name));
    return f.evaluate().isEmpty ? null : t.getTopLeft(f).dx;
  }

  void solid(WidgetTester t, String name) {
    for (final e in find.ancestor(of: find.byKey(Key(name)), matching: find.byType(FadeTransition)).evaluate()) {
      expect((e.widget as FadeTransition).opacity.value, 1, reason: '$name fades');
    }
    expect(find.ancestor(of: find.byKey(Key(name)), matching: find.byType(ScaleTransition)), findsNothing);
  }

  /// every frame until it is over: [right] is exactly one screen beside [under]; how far it was, each time
  Future<List<double>> together(WidgetTester t, String under, String right, {double side = 1}) async {
    final seen = <double>[];
    await t.pump();
    for (var i = 0; i < 60; i++) {
      final a = left(t, under), b = left(t, right);
      if (a != null && b != null) {
        expect(b - a, closeTo(wide * side, .01), reason: 'frame $i: $under at $a, $right at $b');
        solid(t, under);
        solid(t, right);
        seen.add(b);
      }
      if (!t.hasRunningAnimations) break;
      await t.pump(const Duration(milliseconds: 16));
    }
    return seen;
  }

  void onBoth(String what, Future<void> Function(WidgetTester t, TargetPlatform os) body) {
    for (final os in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets('$what (${os.name})', (t) async {
        try {
          await body(t, os);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }
  }

  onBoth('a page pushes out the one before it, over the chats and over another page, and back', (t, os) async {
    await start(t, os);
    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => page('one')));
    final there = await together(t, 'chats', 'one');
    expect(there.length, greaterThan(15));
    // (it goes one way, and doesn't jump: never more than a fifth of the screen in one frame)
    for (var i = 1; i < there.length; i++) {
      expect(there[i - 1] - there[i], inInclusiveRange(0, wide / 5), reason: 'frame $i');
    }
    await t.pumpAndSettle();
    expect(left(t, 'one'), 0);

    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => page('two')));
    expect((await together(t, 'one', 'two')).length, greaterThan(15));
    await t.pumpAndSettle();
    nav.currentState!.pop();
    expect((await together(t, 'one', 'two')).length, greaterThan(12));
    await t.pumpAndSettle();
    expect(left(t, 'one'), 0);
    nav.currentState!.pop();
    expect((await together(t, 'chats', 'one')).length, greaterThan(12));
    await t.pumpAndSettle();
    expect(left(t, 'chats'), 0);
  });

  onBoth('a page that takes the place of another pushes it out too', (t, os) async {
    await start(t, os);
    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => page('one')));
    await t.pumpAndSettle();
    nav.currentState!.pushReplacement(MaterialPageRoute<void>(builder: (_) => page('two')));
    expect((await together(t, 'one', 'two')).length, greaterThan(15));
    await t.pumpAndSettle();
    nav.currentState!.pop();
    expect((await together(t, 'chats', 'two')).length, greaterThan(12));
  });

  onBoth('back while it still comes in: from where it is, together', (t, os) async {
    await start(t, os);
    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => page('one')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final at = left(t, 'one')!;
    nav.currentState!.pop();
    await t.pump();
    expect(left(t, 'one'), closeTo(at, wide / 5));
    await together(t, 'chats', 'one');
    await t.pumpAndSettle();
    expect(left(t, 'chats'), 0);
  });

  onBoth('right to left languages: from the other side; less motion: at once', (t, os) async {
    await start(t, os, dir: TextDirection.rtl);
    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => page('one')));
    expect((await together(t, 'chats', 'one', side: -1)).length, greaterThan(15));
    await t.pumpAndSettle();
    await t.pumpWidget(const SizedBox());

    await start(t, os, still: true);
    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => page('one')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(left(t, 'one'), 0);
    await t.pumpAndSettle();
    nav.currentState!.pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(left(t, 'chats'), 0);
    await t.pumpAndSettle();
  });

  testWidgets('iPhone: the pages follow the finger from the edge, together', (t) async {
    try {
      await start(t, TargetPlatform.iOS);
      nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => page('one')));
      await t.pumpAndSettle();
      final g = await t.startGesture(const Offset(5, 400));
      await g.moveBy(const Offset(30, 0));
      await t.pump();
      final from = left(t, 'one')!;
      await g.moveBy(const Offset(150, 0));
      await t.pump();
      expect(left(t, 'one')! - from, closeTo(150, 1));
      expect(left(t, 'one')! - left(t, 'chats')!, closeTo(wide, .01));
      await g.moveBy(const Offset(100, 0));
      await g.up();
      await together(t, 'chats', 'one');
      await t.pumpAndSettle();
      expect(left(t, 'chats'), 0);
      expect(left(t, 'one'), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  onBoth('a page from below (a call) leaves the one under it where it is', (t, os) async {
    await start(t, os);
    nav.currentState!.push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => page('call'), transitionsBuilder: ocSlideUp));
    await t.pump();
    await t.pump(const Duration(milliseconds: 80));
    expect(left(t, 'chats'), 0);
    await t.pumpAndSettle();
  });

  test('every ordinary page of the app comes this way, on every phone and in every theme', () {
    for (final p in ocPalettes.values) {
      final theme = OcTheme.build(p, OcStyle.flat);
      for (final os in TargetPlatform.values) {
        expect(theme.pageTransitionsTheme.builders[os], isA<OcPushTransitions>());
      }
    }
    // the others, each with a reason of its own: the first pages, what lies over the screen, the editors
    final own = RegExp(r'CustomRoute\(page: (\w+)').allMatches(File('lib/app/app.dart').readAsStringSync()).map((m) => m[1]).toSet();
    expect(own, {
      'ChatUnavailableView', 'WelcomeView', 'ChatListView', 'UpdateRequiredView', 'PhotoEditorView', 'SendPreviewView', 'PhotoCropView', 'MediaViewerView', //
      'StoryViewerView', 'StoryPostView', 'GroupCallView', 'CallView', 'OnceViewerView',
    });
    expect(OcMotion.page.inMilliseconds, lessThanOrEqualTo(450));
  });

  test('no page of the app jumps in or out: each has its movement', () {
    final own = File('lib/app/app.dart').readAsLinesSync().where((l) => l.contains('CustomRoute(page:')).toList();
    expect(own.length, greaterThan(8));
    for (final l in own) {
      expect(l, contains('transitionsBuilder: '), reason: l);
      for (final m in RegExp(r'urationInMilliseconds: (\d+)').allMatches(l)) {
        expect(int.parse(m[1]!), greaterThan(150), reason: l);
      }
    }
  });
}
