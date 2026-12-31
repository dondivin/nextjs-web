// What is kept of a video, chosen on a strip with two handles like WhatsApp's and Telegram's (31 December 2026).
import 'dart:io';
import 'dart:ui' show SemanticsAction, SemanticsActionEvent;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/models/video_cut.dart';
import 'package:talkbie/services/api/oc_watch.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/services/oc_videos.dart';
import 'package:talkbie/services/theme_service.dart';
import 'package:talkbie/ui/views/send_preview/send_preview_view.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

void main() {
  group('the part that is kept', () {
    test('a handle moves its end; a second is always left', () {
      const c = OcVideoCut(from: 0, to: 6);
      expect(c.startAt(2.5, whole: 6, most: 60), const OcVideoCut(from: 2.5, to: 6));
      expect(c.startAt(9, whole: 6, most: 60), const OcVideoCut(from: 5, to: 6));
      expect(c.startAt(-3, whole: 6, most: 60), c);
      expect(c.endAt(0, whole: 6, most: 60), const OcVideoCut(from: 0, to: 1));
      expect(c.endAt(99, whole: 6, most: 60), c);
    });

    test('more than may go: the other end comes along', () {
      final c = OcVideoCut.first(150, 60);
      expect(c, const OcVideoCut(from: 0, to: 60));
      expect(c.endAt(100, whole: 150, most: 60), const OcVideoCut(from: 40, to: 100));
      expect(const OcVideoCut(from: 40, to: 100).startAt(10, whole: 150, most: 60), const OcVideoCut(from: 10, to: 70));
    });

    test('a video shorter than a second stays whole', () {
      final c = OcVideoCut.first(.6, 60);
      expect(c.startAt(.4, whole: .6, most: 60), c);
      expect(c.endAt(.1, whole: .6, most: 60), c);
      expect(c.keepsAll(.6), isTrue);
      expect(c.withMute(true).keepsAll(.6), isFalse);
    });
  });

  group('the phone', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final phone = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() => phone.setMockMethodCallHandler(OcVideos.channel, null));

    test('is told the part and the sound, and says where it put it', () async {
      Object? told;
      phone.setMockMethodCallHandler(OcVideos.channel, (c) async {
        told = c.arguments;
        return {'path': '/cut.mp4', 'small': true};
      });
      expect(await OcVideos.cut('/x.mov', const OcVideoCut(from: 1.5, to: 4, mute: true)), (path: '/cut.mp4', small: true));
      expect(told, {'path': '/x.mov', 'from': 1.5, 'to': 4.0, 'mute': true});
    });

    test('that cannot cut it: the whole video is never sent instead', () async {
      phone.setMockMethodCallHandler(OcVideos.channel, (c) async => null);
      await setUpServices();
      await expectLater(MediaService().videoFrom('/x.mov', cut: const OcVideoCut(from: 1, to: 2)), throwsA(isA<OcMediaLimit>().having((e) => e.key, 'key', 'app.videoCutFailed')));
    });

    test('stopped: it is told so', () async {
      final calls = <String>[], watch = OcWatch();
      phone.setMockMethodCallHandler(OcVideos.channel, (c) async {
        calls.add(c.method);
        if (c.method == 'cut') await watch.stopped.then((_) => Future<void>.delayed(const Duration(milliseconds: 5)));
        return null;
      });
      final going = OcVideos.cut('/x.mov', const OcVideoCut(from: 1, to: 2), watch: watch);
      watch.stop();
      await going;
      expect(calls, ['cut', 'stop']);
    });
  });

  test('the copy the picker made is deleted, a file of the person never', () async {
    await setUpServices();
    final temp = await Directory.systemTemp.createTemp('pick'), copy = File('${temp.path}/image_picker_1.mov')..writeAsStringSync('x');
    final own = File('build/own_video_test.mov')..createSync(recursive: true);
    await MediaService().forget(copy.path);
    await MediaService().forget(own.path);
    expect(copy.existsSync(), isFalse);
    expect(own.existsSync(), isTrue);
    own.deleteSync();
    temp.deleteSync();
  });

  group('the strip', () {
    final strip = find.byKey(const Key('trim-strip'));
    late OcVideoTrimmer v;
    late List<OcVideoCut> cuts;
    Future<void> open(WidgetTester t, double seconds, {int most = 60}) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.runAsync(() async {
        await setUpServices();
        await locator<ConfigService>().load();
      });
      cuts = [];
      v = OcVideoTrimmer('/x.mov', seconds: seconds, most: most, onCut: cuts.add);
      addTearDown(v.dispose);
      await t.pumpWidget(MaterialApp(theme: locator<ThemeService>().theme, home: Scaffold(backgroundColor: Colors.black, body: Padding(padding: const EdgeInsets.all(12), child: Align(alignment: Alignment.topCenter, child: OcVideoTrim(v))))));
      await t.pumpAndSettle();
    }

    String length(WidgetTester t) => t.widget<Text>(find.byKey(const Key('trim-length'))).data!;
    Offset start(WidgetTester t) => t.getCenter(find.byKey(const Key('trim-start')));
    Offset end(WidgetTester t) => t.getCenter(find.byKey(const Key('trim-end')));

    testWidgets('a handle follows the finger from its first point, the length says so, and what is kept is told once', (t) async {
      await open(t, 10);
      expect(length(t), '0:10');
      expect(find.text('0:10'), findsOneWidget);
      final wide = end(t).dx - start(t).dx - 16, from = start(t);
      final g = await t.startGesture(from);
      await g.moveBy(Offset(wide * .1, 0));
      await t.pump();
      expect(start(t).dx, closeTo(from.dx + wide * .1, .5), reason: 'no wait for a longer drag');
      await g.moveBy(Offset(wide * .2, 0));
      await t.pump();
      expect(v.cut.from, closeTo(3, .02));
      expect(length(t), '0:07');
      expect(cuts, isEmpty, reason: 'the finger is still there');
      await g.up();
      await t.pumpAndSettle();
      expect(cuts, [v.cut]);
      await t.dragFrom(end(t), Offset(-wide * .5, 0));
      await t.pumpAndSettle();
      expect(v.cut.to, closeTo(5, .1));
      expect(v.cut.from, closeTo(3, .02));
      // (a flick: down, and up somewhere else)
      await t.startGesture(start(t), pointer: 77);
      await t.pump();
      final to = start(t) - Offset(wide * .3, 0);
      t.binding.handlePointerEvent(PointerUpEvent(pointer: 77, position: to));
      await t.pumpAndSettle();
      expect(v.cut.from, closeTo(0, .02));
      expect(t.takeException(), isNull);
    });

    testWidgets('the handles are easy to hit and never swap', (t) async {
      await open(t, 10);
      expect(t.getSize(find.byKey(const Key('trim-start'))).width, greaterThanOrEqualTo(44));
      expect(t.getSize(find.byKey(const Key('trim-start'))).height, greaterThanOrEqualTo(44));
      await t.dragFrom(start(t), const Offset(400, 0));
      await t.pumpAndSettle();
      expect(v.cut.from, 9);
      expect(v.cut.to, 10);
      // (close together: each is still the one held)
      await t.dragFrom(end(t), const Offset(-50, 0));
      await t.pumpAndSettle();
      expect((v.cut.from, v.cut.to), (9, 10));
      await t.dragFrom(start(t), const Offset(-400, 0));
      await t.pumpAndSettle();
      expect(v.cut.from, 0);
    });

    testWidgets('a tap between them goes there, and keeps what is kept', (t) async {
      await open(t, 10);
      final g = await t.startGesture(t.getCenter(strip));
      expect(v.at, closeTo(5, .1));
      await g.up();
      await t.pumpAndSettle();
      expect(cuts, isEmpty);
      expect((v.cut.from, v.cut.to), (0, 10));
    });

    testWidgets('a long video: as much as may go is kept, and the strip moves under the finger to any part of it', (t) async {
      await open(t, 600);
      expect(length(t), '1:00');
      final at = start(t);
      await t.dragFrom(t.getCenter(strip), const Offset(-100, 0));
      await t.pumpAndSettle();
      expect(start(t).dx, closeTo(at.dx, .5), reason: 'the handles stay, the pictures move');
      expect(v.cut.seconds, closeTo(60, .01));
      expect(v.cut.from, greaterThan(20));
      for (var i = 0; i < 20; i++) {
        await t.dragFrom(t.getCenter(strip), const Offset(-140, 0));
        await t.pump();
      }
      await t.dragFrom(end(t), const Offset(300, 0));
      await t.pumpAndSettle();
      expect(v.cut.to, 600, reason: 'its very end can be reached');
      expect(v.cut.from, 540);
      expect(t.takeException(), isNull);
    });

    testWidgets('gone while something is drawn, it comes back as it was', (t) async {
      await open(t, 600);
      await t.dragFrom(t.getCenter(strip), const Offset(-100, 0));
      await t.pumpAndSettle();
      final before = (start(t), end(t));
      Widget page(Widget child) => MaterialApp(theme: locator<ThemeService>().theme, home: Scaffold(body: Padding(padding: const EdgeInsets.all(12), child: Align(alignment: Alignment.topCenter, child: child))));
      await t.pumpWidget(page(const SizedBox()));
      await t.pumpWidget(page(OcVideoTrim(v)));
      await t.pumpAndSettle();
      expect((start(t), end(t)), before);
      expect(t.getRect(strip).right, greaterThanOrEqualTo(end(t).dx + 7));
    });

    testWidgets('the sound is turned off and on, and it is said', (t) async {
      await open(t, 10);
      expect(find.bySemanticsLabel('Turn the sound off'), findsOneWidget);
      await t.tap(find.byKey(const Key('trim-sound')));
      await t.pumpAndSettle();
      expect(v.cut.mute, isTrue);
      expect(find.bySemanticsLabel('Turn the sound on'), findsOneWidget);
      expect(cuts, [v.cut]);
    });

    testWidgets('a screen reader moves the handles by a second', (t) async {
      final said = t.ensureSemantics();
      await open(t, 10);
      final s = t.getSemantics(find.byKey(const Key('trim-start')));
      expect((s.label, s.value, s.increasedValue), ('Start of the video', '0:00', '0:01'));
      t.binding.performSemanticsAction(SemanticsActionEvent(type: SemanticsAction.increase, viewId: t.view.viewId, nodeId: s.id));
      await t.pumpAndSettle();
      expect(v.cut.from, 1);
      said.dispose();
    });
  });

  testWidgets('the page of a chat gives back the part that was kept; all of it: nothing to cut', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await setUpServices();
      await locator<ConfigService>().load();
    });
    final key = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(theme: locator<ThemeService>().theme, navigatorKey: key, home: const Scaffold()));
    Object? got;
    void open() => key.currentState!.push(MaterialPageRoute<Object?>(builder: (_) => SendPreviewView(video: '/x.mov', look: OcVideoLook(thumb: Uint8List(0), width: 9, height: 16, seconds: 8), to: 'Ben Test'))).then((r) => got = r);
    open();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('editor-send')));
    await t.pumpAndSettle();
    expect((got! as OcToSend).cut, isNull);
    open();
    await t.pumpAndSettle();
    await t.dragFrom(t.getCenter(find.byKey(const Key('trim-end'))), const Offset(-120, 0));
    await t.tap(find.byKey(const Key('editor-send')));
    await t.pumpAndSettle();
    final cut = (got! as OcToSend).cut!;
    expect(cut.from, 0);
    expect(cut.to, inInclusiveRange(3, 6));
  });
}
