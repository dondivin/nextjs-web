// What opens on a press opens and closes softly, both ways: the long-press menu of a chat, and the parts of a page that fold.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/services/menu_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_view.dart';
import 'package:talkbie/ui/views/group_form/group_form_view.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../tool/render_store_test.dart' show loadFonts;
import '../viewmodels/groups_test.dart' show member, t;

void main() {
  Future<void> open(WidgetTester tester, Widget page, {bool still = false}) async {
    tester.view.physicalSize = const Size(390, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await loadFonts();
      await member();
      // (the real menu, not the one that only writes down what was asked)
      locator.unregister<MenuService>();
      locator.registerSingleton(MenuService());
    });
    await tester.pumpWidget(RepaintBoundary(
      key: const ValueKey('shot'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        navigatorKey: StackedService.navigatorKey,
        theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, Platform.environment['GLASS'] == null ? OcStyle.fromId(ocDefaultStyle) : OcStyle.glass),
        builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: still), child: child!),
        home: page,
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  // (to look at it: SHOTS=/some/folder [GLASS=1])
  Future<void> shot(WidgetTester tester, String name) async {
    final out = Platform.environment['SHOTS'];
    if (out == null) return;
    await tester.runAsync(() async {
      final img = await tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot'))).toImage(pixelRatio: 1);
      File('$out/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  /// every 30 ms what [of] says, from the press until nothing moves
  Future<List<double>> film(WidgetTester tester, double Function() of, String name, {int frames = 16}) async {
    await tester.pump();
    final all = <double>[of()];
    for (var i = 1; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 30));
      all.add(of());
      if (i == 2 || i == 4 || i == 6 || i == 8) await shot(tester, '$name-${i * 30}');
    }
    return all;
  }

  /// it starts softly and lands softly, and no step is a jump
  void soft(List<double> f, String what) {
    final way = (f.last - f.first).abs();
    expect(way, greaterThan(0), reason: '$what: it moves ($f)');
    final steps = [for (var i = 1; i < f.length; i++) (f[i] - f[i - 1]).abs() / way];
    expect(steps.reduce((a, b) => a > b ? a : b), lessThan(.34), reason: '$what: a jump ($steps)');
    expect(steps.first, lessThan(.12), reason: '$what: a hard start ($steps)');
    expect(steps.where((s) => s > .01).length, greaterThanOrEqualTo(5), reason: '$what: seen on its way ($steps)');
  }

  double dark(WidgetTester tester) {
    final b = find.byKey(const Key('oc-menu-behind'));
    return b.evaluate().isEmpty ? 0 : ((tester.widget(b) as BackdropFilter).child! as ColoredBox).color.a;
  }

  testWidgets('a long press on a chat: its row lifts out of its place, the screen behind blurs little by little, and back', (tester) async {
    await open(tester, const ChatListView());
    final row = find.byType(OcChatRow).at(2);
    final place = tester.getRect(row);
    await tester.longPress(row);
    // (the lifted row: over the one that stays)
    final rows = find.byType(OcChatRow).evaluate().length;
    double y() => find.byType(OcChatRow).evaluate().length == rows ? place.top : tester.getTopLeft(find.byType(OcChatRow).last).dy;
    final opening = <double>[], move = <double>[];
    opening.addAll(await film(tester, () {
      move.add(y());
      return dark(tester);
    }, 'menu-in'));
    soft(opening, 'the blur coming');
    expect((move.first - place.top).abs(), lessThan(12), reason: 'it starts in its own place, not in the middle of the screen');
    await tester.pumpAndSettle();
    await shot(tester, 'menu-there');
    await tester.tapAt(const Offset(8, 770));
    soft(await film(tester, () => dark(tester), 'menu-out'), 'the blur going');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('oc-menu-behind')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 90));
  });

  testWidgets('the settings of a new group open and close softly', (tester) async {
    await open(tester, const GroupFormView());
    final fold = find.byKey(const ValueKey('room.settings'), skipOffstage: false);
    await tester.ensureVisible(fold);
    await tester.pumpAndSettle();
    final room = find.byKey(const ValueKey('room.folded'), skipOffstage: false);
    double h() => tester.getSize(room).height;
    expect(h(), 0);
    await tester.tap(fold);
    final f = await film(tester, h, 'fold-in', frames: 13);   // (up to just before its end: the rest of it is under the screen)
    soft(f, 'opening');
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(fold).dy, inInclusiveRange(56, 130), reason: 'the page went up with it: what opened is seen');
    final whole = h();
    expect(whole, greaterThan(1000));
    await tester.tap(fold);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(h(), lessThanOrEqualTo(780), reason: 'closing starts at the foot of the screen: what is under it is not waited for');
    soft(await film(tester, h, 'fold-out', frames: 10), 'closing');
    await tester.pumpAndSettle();
    expect(h(), 0);
  });

  for (final still in [false, true]) {
    testWidgets(still ? 'with reduce motion a question is there, and gone, at once' : 'a question comes and goes softly', (tester) async {
      await open(tester, const GroupFormView(), still: still);
      final fold = find.byKey(const ValueKey('room.settings'), skipOffstage: false);
      await tester.ensureVisible(fold);
      await tester.pumpAndSettle();
      await tester.tap(fold);
      await tester.pumpAndSettle();
      final add = find.text(t('app.qAdd'), skipOffstage: false);
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      final remove = find.text(t('app.qRemove'), skipOffstage: false);
      expect(remove, findsOneWidget);
      await tester.ensureVisible(remove);
      await tester.pumpAndSettle();
      await tester.tap(remove);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(remove, still ? findsNothing : findsOneWidget, reason: 'it is seen leaving');
      await tester.pumpAndSettle();
      expect(remove, findsNothing);
    });
  }
}
