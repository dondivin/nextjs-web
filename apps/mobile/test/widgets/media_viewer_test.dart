import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/services/transfer_service.dart';
import 'package:oddsclub/ui/common/oc_gallery.dart';
import 'package:oddsclub/ui/common/oc_media_spots.dart';
import 'package:oddsclub/ui/common/theme/oc_tokens.dart';
import 'package:oddsclub/ui/views/media_viewer/media_viewer_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';
import '../helpers/straight_edges.dart';

/// a 1 x 1 picture
const _dot = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

class _Shots extends OcGallery {
  _Shots(this.all, {this.pages = 0});
  List<OcShot> all;

  /// how many times older ones can still come
  int pages;
  final shown = <String>[], brought = <String>[];
  Completer<String?>? bringing;
  OcMoving? mark;
  ScrollController? behind;

  @override
  final OcMediaSpots spots = OcMediaSpots();
  @override
  List<OcShot> get shots => all;
  @override
  bool get more => pages > 0;
  @override
  Future<void> older() async {
    if (pages-- <= 0) return;
    all = [...all, for (var i = 0; i < 3; i++) _photo('older$pages-$i')];
    notifyListeners();
  }

  @override
  void show(String id) {
    shown.add(id);
    // (the page behind goes to it)
    final at = all.indexWhere((s) => s.id == id);
    behind?.jumpTo((at * 210.0).clamp(0, behind!.position.maxScrollExtent));
  }

  @override
  Future<String?> bring(OcShot s) {
    brought.add(s.id);
    return (bringing = Completer()).future;
  }

  @override
  OcMoving? moving(OcShot s) => s.video ? mark : null;
  @override
  String get closeLabel => 'Close';
  @override
  String get playLabel => 'Play';
  @override
  String get failedLabel => 'Tap to try again';

  void changed() => notifyListeners();
}

OcShot _photo(String id) => OcShot(id: id, thumb: _dot, sharp: true, url: 'file:///none.jpg', width: 400, height: 300, title: id);

void main() {
  test('its route takes as long as the flight (app.dart can only hold numbers)', () {
    final route = File('lib/app/app.dart').readAsLinesSync().singleWhere((l) => l.contains('MediaViewerView,'));
    expect(route, contains('durationInMilliseconds: ${OcMotion.flyOut.inMilliseconds}, reverseDurationInMilliseconds: ${OcMotion.flyBack.inMilliseconds}'));
    expect(route, contains('opaque: false'));
  });

  test('no plain spinner on a file in a chat: its ring says how far it is', () {
    for (final f in ['widgets/common/oc_message_parts.dart', 'views/media_viewer/media_viewer_view.dart', 'views/conversation/conversation_view.dart']) {
      expect(File('lib/ui/$f').readAsStringSync(), isNot(contains('CircularProgressIndicator')), reason: f);
    }
  });

  /// a list of pictures 200 x 150, each opening the viewer as a chat does
  Future<void> page(WidgetTester t, _Shots g) async {
    final c = g.behind = ScrollController();
    addTearDown(c.dispose);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ListenableBuilder(
            listenable: g,
            builder: (_, _) => ListView(
              controller: c,
              children: [
                for (final s in g.all)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 60),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: GestureDetector(
                        key: Key('in-${s.id}'),
                        onTap: () => Navigator.of(context).push(PageRouteBuilder<void>(
                          opaque: false,
                          transitionDuration: OcMotion.flyOut,
                          reverseTransitionDuration: OcMotion.flyBack,
                          pageBuilder: (_, _, _) => MediaViewerView(gallery: g, start: s.id),
                        )),
                        child: OcMediaSpot(spots: g.spots, id: s.id, corners: BorderRadius.circular(18), child: const SizedBox(width: 200, height: 150, child: ColoredBox(color: Colors.green))),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ));
  }

  final flight = find.byKey(const Key('viewer-flight')), viewer = find.byType(MediaViewerView);
  Finder bubble(String id) => find.byKey(Key('in-$id'), skipOffstage: false);
  double seen(WidgetTester t, String id) => t.widget<Opacity>(find.descendant(of: bubble(id), matching: find.byType(Opacity, skipOffstage: false), skipOffstage: false).first).opacity;

  Future<void> older(WidgetTester t) async {
    expectStraight(t, find.byKey(const Key('viewer-page')));
    await t.fling(find.byKey(const Key('viewer-page')), const Offset(400, 0), 1500);   // (older ones are on the left)
    await t.pumpAndSettle();
  }

  testWidgets('it grows out of its bubble, which is empty meanwhile, and flies back into it', (t) async {
    final g = _Shots([_photo('a'), _photo('b'), _photo('c')]);
    await page(t, g);
    final from = t.getRect(bubble('b'));
    await t.tap(bubble('b'));
    await t.pump();
    await t.pump();
    expect(t.getRect(flight), rectMoreOrLessEquals(from, epsilon: 2));
    expect(seen(t, 'b'), 0);
    await t.pump(OcMotion.flyOut ~/ 3);
    expect(t.getRect(flight).width, greaterThan(from.width + 20));
    await t.pumpAndSettle();
    expect(flight, findsNothing);
    expect(find.text('b'), findsOneWidget);

    await t.tap(find.byTooltip('Close'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1));
    // (it starts from the whole screen)
    expect(t.getRect(flight).width, closeTo(800, 8));
    await t.pump(OcMotion.flyBack - const Duration(milliseconds: 3));
    expect(t.getRect(flight), rectMoreOrLessEquals(from, epsilon: 2));
    expect(seen(t, 'b'), 0);
    await t.pumpAndSettle();
    expect(viewer, findsNothing);
    expect(seen(t, 'b'), 1);
  });

  testWidgets('sliding goes through all of them, older ones come, and it closes on the one on screen, not on the first', (t) async {
    final g = _Shots([_photo('a'), _photo('b'), _photo('c')], pages: 2);
    await page(t, g);
    await t.tap(bubble('a'));
    await t.pumpAndSettle();
    expect(g.all.length, 6);   // (the end was near)
    expect(g.shown, isEmpty);   // (the page behind is there already)
    for (final id in ['b', 'c', 'older1-0', 'older1-1']) {
      await older(t);
      expect(g.shown.last, id);
      expect(find.text(id), findsOneWidget);
    }
    expect(g.all.length, 9);
    final to = t.getRect(bubble('older1-1'));
    expect(seen(t, 'older1-1'), 0);
    expect(seen(t, 'older1-0'), 1);
    await t.binding.handlePopRoute();
    await t.pump();
    await t.pump(OcMotion.flyBack - const Duration(milliseconds: 2));
    expect(t.getRect(flight), rectMoreOrLessEquals(to, epsilon: 2));
    await t.pumpAndSettle();
    expect(viewer, findsNothing);
    expect(seen(t, 'older1-1'), 1);
    // and back towards the newest
    await t.tap(bubble('older1-1'));
    await t.pumpAndSettle();
    await t.fling(find.byKey(const Key('viewer-page')), const Offset(-400, 0), 1500);
    await t.pumpAndSettle();
    expect(g.shown.last, 'older1-0');
  });

  testWidgets('a new one, and one deleted: the one on screen stays; it goes away when it is the one deleted', (t) async {
    final g = _Shots([_photo('a'), _photo('b'), _photo('c')]);
    await page(t, g);
    await t.tap(bubble('b'));
    await t.pumpAndSettle();
    g.all = [_photo('new'), ...g.all];
    g.changed();
    await t.pumpAndSettle();
    expect(find.text('b'), findsOneWidget);
    expect(g.shown, isEmpty);
    await older(t);
    expect(find.text('c'), findsOneWidget);
    g.all = g.all.where((s) => s.id != 'c').toList();
    g.changed();
    await t.pumpAndSettle();
    expect(viewer, findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a small drag slides back, a long one closes from where the finger left it', (t) async {
    final g = _Shots([_photo('a'), _photo('b')]);
    await page(t, g);
    await t.tap(bubble('a'));
    await t.pumpAndSettle();
    final finger = await t.startGesture(const Offset(400, 300));
    await finger.moveBy(const Offset(0, 30));
    await finger.moveBy(const Offset(0, 40));
    await t.pump(const Duration(milliseconds: 200));
    await finger.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 20));
    expect(viewer, findsOneWidget);
    await t.pumpAndSettle();
    expect(viewer, findsOneWidget);
    expect(t.widgetList<Transform>(find.descendant(of: viewer, matching: find.byType(Transform))).every((x) => x.transform.getTranslation().y == 0 || x.transform.getMaxScaleOnAxis() == 1), true);

    final long = await t.startGesture(const Offset(400, 300));
    await long.moveBy(const Offset(0, 40));
    await long.moveBy(const Offset(50, 160));
    await t.pump(const Duration(milliseconds: 200));
    await long.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 1));
    final at = t.getRect(flight);
    expect(at.center.dy, greaterThan(400));
    expect(at.width, lessThan(780));
    await t.pumpAndSettle();
    expect(viewer, findsNothing);
  });

  testWidgets('double tap zooms in where the finger is and out again; zoomed, a drag neither closes nor changes it', (t) async {
    final g = _Shots([_photo('a'), _photo('b')]);
    await page(t, g);
    await t.tap(bubble('a'));
    await t.pumpAndSettle();
    final c = t.widget<InteractiveViewer>(find.byType(InteractiveViewer)).transformationController!;
    Future<void> twice() async {
      const at = Offset(460, 340);
      await t.tapAt(at);
      await t.pump(const Duration(milliseconds: 40));
      await t.tapAt(at);
      await t.pumpAndSettle();
    }

    await twice();
    expect(c.value.getMaxScaleOnAxis(), closeTo(2.5, .01));
    await t.drag(find.byType(InteractiveViewer), const Offset(0, 260));
    await t.pumpAndSettle();
    await t.drag(find.byType(InteractiveViewer), const Offset(300, 0));
    await t.pumpAndSettle();
    expect(viewer, findsOneWidget);
    expect(g.shown, isEmpty);
    await twice();
    expect(c.value.getMaxScaleOnAxis(), closeTo(1, .01));
  });

  testWidgets('no place to go back to: it fades away', (t) async {
    final g = _Shots([_photo('a'), _photo('b')]);
    await page(t, g);
    await t.tap(bubble('a'));
    await t.pumpAndSettle();
    g.all = [_photo('a')];   // (only the gallery still has it)
    await t.pumpWidget(const SizedBox());
    expect(t.takeException(), isNull);
  });

  testWidgets('a video: a ring while it is brought, the reason and another try when it fails', (t) async {
    const v = OcShot(id: 'v', video: true, thumb: _dot, width: 400, height: 300, length: '0:12 · 3.4 MB', title: 'v');
    final g = _Shots([_photo('a'), v]);
    final on = ValueNotifier<OcTransfer?>(null);
    addTearDown(on.dispose);
    g.mark = OcMoving(on: on, text: (now) => now == null ? 'waiting' : '${now.done} of ${now.total}');
    await page(t, g);
    await t.tap(bubble('a'));
    await t.pumpAndSettle();
    await older(t);
    // (one slid to doesn't start by itself)
    expect(g.brought, isEmpty);
    expect(find.text('0:12 · 3.4 MB'), findsOneWidget);
    await t.tap(find.byKey(const Key('viewer-play')));
    await t.pump();
    expect(g.brought, ['v']);
    on.value = const OcTransfer(OcStep.moving, done: 1, total: 4);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('1 of 4'), findsOneWidget);
    expect(find.byType(OcRing), findsOneWidget);
    on.value = null;
    g.bringing!.completeError(const FormatException('no'));
    await t.pumpAndSettle();
    expect(find.text('Tap to try again'), findsOneWidget);
    await t.tap(find.byKey(const Key('viewer-again')));
    await t.pump();
    expect(g.brought, ['v', 'v']);
    // stopped: back to its play button
    g.bringing!.complete(null);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('viewer-play')), findsOneWidget);
  });
}
