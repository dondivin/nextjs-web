import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/services/toast_service.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/api/generated/api_client.g.dart';
import 'package:oddsclub/services/api/oc_watch.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/models/photo_edit.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/media_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/photo_crop/photo_crop_view.dart';
import 'package:oddsclub/ui/views/photo_editor/photo_editor_view.dart';
import 'package:oddsclub/ui/views/photo_editor/photo_editor_viewmodel.dart';
import 'package:oddsclub/ui/views/story_post/story_post_view.dart';
import 'package:oddsclub/ui/views/story_post/story_post_viewmodel.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import 'package:stacked_services/stacked_services.dart';

import '../helpers/straight_edges.dart';
import '../helpers/oc_test_services.dart';
import 'photo_editor_test.dart' show member, png;

Widget _app(Widget home, {bool less = false}) => MediaQuery(
      data: MediaQueryData(size: const Size(390, 844), disableAnimations: less),
      child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: home),
    );

Future<Uint8List> _bytes(WidgetTester t, Finder f) async {
  late Uint8List out;
  await t.runAsync(() async {
    final img = await t.renderObject<RenderRepaintBoundary>(f).toImage();
    out = (await img.toByteData())!.buffer.asUint8List();
  });
  return out;
}

class _Videos extends FakeMedia {
  _Videos(this.frame);
  final Uint8List frame;
  final look = Completer<void>(), done = Completer<OcPickedVideo>();
  void Function(double)? part;
  OcWatch? watch;

  @override
  Future<String?> pickVideoFile({bool camera = false}) async => '/x.mov';

  @override
  Future<OcVideoLook> lookOf(String path, {int most = 60, OcMediaLimit tooLong = const OcMediaLimit('x')}) async {
    await look.future;
    return OcVideoLook(thumb: frame, width: 90, height: 160, seconds: 9);
  }

  @override
  Future<OcPickedVideo> videoFrom(String path, {OcWatch? watch, void Function(double part)? onPart}) {
    part = onPart;
    this.watch = watch;
    return done.future;
  }
}

void main() {
  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  Future<void> open(WidgetTester t, {bool less = false}) async {
    phone(t);
    late OcPickedPhoto photo;
    await t.runAsync(() async {
      await member();
      photo = await png();
    });
    await t.pumpWidget(_app(PhotoEditorView(photo: photo, canOnce: true), less: less));
    // (until the photo is read, however busy the computer)
    for (var i = 0; i < 100; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump();
      if (i > 0 && find.byType(OcPhotoCanvas).evaluate().isNotEmpty) break;
    }
  }

  testWidgets('the colours slide in over several frames; with less motion they are there at once', (t) async {
    for (final less in [false, true]) {
      await open(t, less: less);
      await t.pumpAndSettle();
      expectStraight(t, find.byType(OcPhotoCanvas));
      final photo = t.getCenter(find.byType(OcPhotoCanvas)).dy;
      await t.tap(find.byKey(const Key('editor-draw')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 60));
      final middle = t.getCenter(find.byType(OcPhotoCanvas)).dy;
      await t.pumpAndSettle();
      final end = t.getCenter(find.byType(OcPhotoCanvas)).dy;
      expect(end, lessThan(photo));
      expect(middle, less ? end : allOf(greaterThan(end), lessThan(photo)));
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the bars fade while a finger draws, and come back', (t) async {
    await open(t);
    await t.tap(find.byKey(const Key('editor-draw')));
    await t.pumpAndSettle();
    double bars() => t.widget<AnimatedOpacity>(find.ancestor(of: find.byKey(const Key('editor-close')), matching: find.byType(AnimatedOpacity)).last).opacity;
    expect(bars(), 1);
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('editor-pad'))));
    await g.moveBy(const Offset(30, 0));
    await g.moveBy(const Offset(30, 0));
    await t.pump();
    expect(bars(), 0);
    await g.up();
    await t.pumpAndSettle();
    expect(bars(), 1);
    // undo: the line fades, then it is gone and so is the button
    await t.tap(find.byKey(const Key('editor-undo')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('editor-undo')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a text pops in and shrinks away; its ✕ can be tapped all over', (t) async {
    await open(t);
    await t.pumpAndSettle();
    FakeDialogs.of().answers.add('Row F!');
    await t.tap(find.byKey(const Key('editor-text')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 40));
    double size() => t.getRect(find.text('Row F!')).width;
    final small = size();
    await t.pumpAndSettle();
    final full = size();
    expect(small, lessThan(full));
    // drawing on and off doesn't make it start again
    await t.tap(find.byKey(const Key('editor-draw')));
    await t.pump();
    expect(size(), full);
    await t.tap(find.byKey(const Key('editor-draw')));
    await t.pumpAndSettle();
    await t.tap(find.text('Row F!'));
    await t.pumpAndSettle();
    await t.tapAt(t.getTopRight(find.byIcon(Icons.close_rounded).last) + const Offset(-3, 3));   // (the ✕'s far corner, outside the text)
    await t.pump();
    await t.pump(const Duration(milliseconds: 90));
    expect(find.text('Row F!'), findsOneWidget, reason: 'still leaving');
    await t.pumpAndSettle();
    expect(find.text('Row F!'), findsNothing);
  });

  testWidgets('what is saved is the finished picture, even in the middle of a movement', (t) async {
    phone(t);
    late ui.Image image;
    await t.runAsync(() async {
      final codec = await ui.instantiateImageCodec(Uint8List.fromList((await png()).upload.bytes));
      image = (await codec.getNextFrame()).image;
    });
    final text = OcTextLayer(text: 'Row F!', color: const Color(0xFFFFFFFF));
    final gone = OcTextLayer(text: 'Gone', color: const Color(0xFF1DB37A), center: const Offset(.3, .3));
    final layers = <OcLayer>[gone];
    const key = ValueKey('saved');
    Widget canvas({bool still = false, OcCrop crop = const OcCrop(), OcPlaced? selected}) =>
        _app(Center(child: RepaintBoundary(key: key, child: OcPhotoCanvas(image: image, crop: crop, layers: layers, selected: selected, onMove: () {}, onRemove: (_) {}, still: still))));
    const cropped = OcCrop(rect: Rect.fromLTWH(0, 0, .5, 1));

    await t.pumpWidget(canvas());
    await t.pumpAndSettle();
    layers
      ..remove(gone)
      ..add(text);
    await t.pumpWidget(canvas(selected: text, crop: cropped));
    await t.pump(const Duration(milliseconds: 50));
    text.color = const Color(0xFF8A1538);
    await t.pumpWidget(canvas(selected: text, crop: cropped));
    await t.pump(const Duration(milliseconds: 50));
    final moving = await _bytes(t, find.byKey(key));
    // Send: one frame later it is all in its last place
    await t.pumpWidget(canvas(still: true, crop: cropped));
    final saved = await _bytes(t, find.byKey(key));

    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(canvas(crop: cropped));
    await t.pumpAndSettle();
    final finished = await _bytes(t, find.byKey(key));
    expect(moving, isNot(finished));
    expect(saved, finished);
    await t.pumpWidget(const SizedBox());
    image.dispose();
  });

  testWidgets('Send in the middle of a movement gives the edited photo back', (t) async {
    await open(t);
    await t.pumpAndSettle();
    FakeDialogs.of().answers.add('Row F!');
    await t.tap(find.byKey(const Key('editor-text')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 30));
    await t.tap(find.byKey(const Key('editor-send')));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 16));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    }
    final r = (locator<NavigationService>() as FakeNavigation).args.last;
    expect(r, isA<OcEditedPhoto>());
    expect((r! as OcEditedPhoto).photo.width / (r as OcEditedPhoto).photo.height, closeTo(2, .02));
  });

  testWidgets('crop: the frame glides to a new shape, the picture turns to its side, and Done gives the last state', (t) async {
    phone(t);
    late ui.Image image;
    await t.runAsync(() async {
      await member();
      final codec = await ui.instantiateImageCodec(Uint8List.fromList((await png()).upload.bytes));
      image = (await codec.getNextFrame()).image;
    });
    OcCrop? result;
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const SizedBox()));
    nav.currentState!.push<OcCrop>(MaterialPageRoute(builder: (_) => PhotoCropView(image: image, crop: const OcCrop()))).then((r) => result = r);
    await t.pumpAndSettle();
    final frame = find.byKey(const Key('crop-frame'));
    final flat = t.getRect(frame);
    expect(flat.width / flat.height, closeTo(2, .01));
    await t.tap(find.byIcon(Icons.rotate_right_rounded));
    await t.pump();
    // the turn starts from what was on screen: the same box
    expect(t.getRect(frame).width, closeTo(flat.width, 1));
    expect(t.getRect(frame).height, closeTo(flat.height, 1));
    await t.pumpAndSettle();
    expect(t.getRect(frame).width / t.getRect(frame).height, closeTo(.5, .01));
    await t.tap(find.text(locator<ConfigService>().t('app.edit.square')));
    await t.pump(const Duration(milliseconds: 30));
    await t.tap(find.byKey(const Key('crop-done')));
    await t.pumpAndSettle();
    expect(result!.turns, 1);
    expect(result!.rect.width / result!.rect.height, closeTo(2, .01), reason: 'a square, not somewhere on the way');
    image.dispose();
  });

  testWidgets('a video for a story: its picture and the tools are there at once, it is made smaller meanwhile; Share first: it says how far', (t) async {
    phone(t);
    late OcPickedPhoto photo;
    late _Videos media;
    late FakeServer server;
    await t.runAsync(() async {
      server = (await member()).server;
      photo = await png();
      locator.unregister<MediaService>();
      locator.registerSingleton<MediaService>(media = _Videos(Uint8List.fromList(photo.upload.bytes)));
      server.on('/chat-api/story-post', (_) => {'id': 'new1', 'expiresAt': 1});
      server.on('/chat-api/stories', (_) => {'people': <Object?>[], 'mine': <Object?>[]});
    });
    await t.pumpWidget(_app(const StoryPostView(start: OcStoryStart.video)));
    await t.pump();
    // picked, its picture not read yet: a way out, not an empty black page
    expect(find.byKey(const Key('story-stop')), findsOneWidget);
    await t.runAsync(() async {
      media.look.complete();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expectStraight(t, find.byKey(const Key('story-frame')));
    expect(find.byKey(const Key('story-draw')), findsOneWidget);
    expect(find.byKey(const Key('story-going')), findsNothing);
    media.part!(.4);
    // a sticker on it, before the smaller video is there
    await t.tap(find.byKey(const Key('story-stickers')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('emoji-😀')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('story-caption')), 'Kick-off');
    await t.pump();
    await t.tap(find.byKey(const Key('story-share')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Preparing 40%'), findsOneWidget);
    expect(find.byKey(const Key('story-draw')), findsNothing);
    expect(server.uploads, isEmpty);
    media.part!(.7);
    await t.pump();
    expect(find.text('Preparing 70%'), findsOneWidget);
    await t.runAsync(() async {
      media.done.complete(OcPickedVideo(upload: photo.upload, thumb: photo.upload, width: 90, height: 160, seconds: 9));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await t.pump();
    expect(server.paths, contains('/chat-api/story-post'));
    expect(server.uploads.last.$2.keys, containsAll(['file', 'overlay']), reason: 'the sticker goes with it');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });

  test('a video for a story: left after Share, it still goes; left before, it stops; one too big closes the editor', () async {
    final s = await member();
    s.server
      ..on('/chat-api/story-post', (_) => {'id': 'new1', 'expiresAt': 1})
      ..on('/chat-api/stories', (_) => {'people': <Object?>[], 'mine': <Object?>[]});
    final nav = locator<NavigationService>() as FakeNavigation;
    const file = OcUpload(bytes: [1, 2, 3], filename: 'v.mp4', contentType: 'video/mp4');
    const ready = OcPickedVideo(upload: file, thumb: file, width: 90, height: 160, seconds: 9);
    Future<(StoryPostViewModel, _Videos)> open({bool read = true}) async {
      locator.unregister<MediaService>();
      final media = _Videos(Uint8List(0));
      locator.registerSingleton<MediaService>(media);
      final m = StoryPostViewModel(OcStoryStart.video)..audience = ApiStoryItemAudience.everyone;
      final picking = m.pick();
      if (read) {
        media.look.complete();
        await picking;
      }
      return (m, media);
    }

    // shared, then left
    final (m, media) = await open();
    expect(m.canShare, isTrue);
    final sharing = m.share();
    m.dispose();
    expect(media.watch!.isStopped, isFalse);
    media.done.complete(ready);
    await sharing;
    expect(s.server.uploads.last.$2['file']!.filename, 'v.mp4');
    expect(nav.log.where((l) => l.startsWith('back')), isEmpty, reason: 'the page it was on is gone: no other one closes');

    // left without sharing
    final (left, media2) = await open();
    left.dispose();
    expect(media2.watch!.isStopped, isTrue);

    // left while its first picture is read: nothing starts
    final (early, media3) = await open(read: false);
    await Future<void>.delayed(Duration.zero);
    early.dispose();
    media3.look.complete();
    await Future<void>.delayed(Duration.zero);
    expect(media3.watch, isNull);

    // it can't be sent
    final before = s.server.uploads.length;
    final (big, media4) = await open();
    final trying = big.share();
    media4.done.completeError(const OcMediaLimit('stories.err.videoBig'));
    await trying;
    expect(s.server.uploads.length, before);
    expect(locator<ToastService>().last, locator<ConfigService>().t('stories.err.videoBig'));
    expect(nav.log.last, startsWith('back'));
    big.dispose();
  });

  testWidgets('the story editor: the bars slide away for the pen, and the caption is still there after', (t) async {
    phone(t);
    late OcPickedPhoto photo;
    await t.runAsync(() async {
      await member();
      photo = await png();
    });
    (locator<MediaService>() as FakeMedia).nextPhoto = photo;
    await t.pumpWidget(_app(const StoryPostView(start: OcStoryStart.photo)));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('story-caption')), 'Row F');
    await t.tap(find.byKey(const Key('story-draw')));
    await t.pump(const Duration(milliseconds: 60));
    expect(find.byKey(const Key('story-caption')), findsOneWidget, reason: 'on its way out');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('story-caption')), findsNothing);
    await t.drag(find.byKey(const Key('story-draw-area')), const Offset(60, 20));
    await t.pump();
    await t.tap(find.byKey(const Key('story-undo')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('story-draw-done')));
    await t.pumpAndSettle();
    expect(find.text('Row F'), findsOneWidget);
    // a sticker dropped on the bin
    await t.tap(find.byKey(const Key('story-stickers')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('emoji-😀')));
    await t.pumpAndSettle();
    final at = t.getCenter(find.text('😀'));
    final g = await t.startGesture(at);
    await g.moveBy(const Offset(0, 40));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(Offset(0, (780 - at.dy - 40) / 10));
      await t.pump(const Duration(milliseconds: 40));
    }
    await g.up();
    await t.pumpAndSettle();
    expect(find.text('😀'), findsNothing);
    expect(find.text('Row F'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
