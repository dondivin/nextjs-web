import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/models/video_cut.dart';
import 'package:talkbie/services/page_note_service.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/api/generated/api_client.g.dart';
import 'package:talkbie/services/api/oc_watch.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/models/photo_edit.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/emoji_service.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/photo_crop/photo_crop_view.dart';
import 'package:talkbie/ui/views/photo_editor/photo_editor_view.dart';
import 'package:talkbie/ui/views/photo_editor/photo_editor_viewmodel.dart';
import 'package:talkbie/ui/views/story_post/story_post_view.dart';
import 'package:talkbie/ui/views/story_post/story_post_viewmodel.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import 'package:stacked_services/stacked_services.dart';

import '../helpers/straight_edges.dart';
import '../helpers/oc_test_services.dart';
import 'photo_editor_test.dart' show member, png;

Widget _app(Widget home, {bool less = false, double keys = 0}) => MediaQuery(
      data: MediaQueryData(size: const Size(390, 844), disableAnimations: less, viewInsets: EdgeInsets.only(bottom: keys)),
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
  Future<OcVideoLook> lookOf(String path, {OcVideoCut? cut}) async {
    await look.future;
    return OcVideoLook(thumb: frame, width: 90, height: 160, seconds: 9);
  }

  @override
  Future<OcPickedVideo> videoFrom(String path, {OcVideoCut? cut, OcWatch? watch, void Function(double part)? onPart}) {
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

  late FakeNavigation nav;
  Future<void> open(WidgetTester t, {bool less = false}) async {
    phone(t);
    late OcPickedPhoto photo;
    late ui.Image image;
    await t.runAsync(() async {
      nav = (await member()).nav;
      photo = await png();
      image = (await MediaService.imageOf(photo))!;
    });
    await t.pumpWidget(_app(PhotoEditorView(photo: photo, image: image, canOnce: true), less: less));
    await t.pumpAndSettle();
  }

  final picture = find.byType(OcEditPicture), pad = find.byKey(const Key('editor-pad'));
  Future<OcTextLayer> write(WidgetTester t, String text) async {
    await t.tap(find.byKey(const Key('editor-text')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('editor-layer-text')), text);
    await t.tap(find.byKey(const Key('editor-text-done')));
    await t.pumpAndSettle();
    return t.widget<OcEditPicture>(picture).board.items.last as OcTextLayer;
  }

  testWidgets('the photo keeps its place whatever opens over it: the pen, the stickers, the text', (t) async {
    await open(t);
    expectStraight(t, picture);
    final at = t.getRect(picture);
    for (final (opens, closes) in [('editor-draw', 'editor-draw-done'), ('editor-text', 'editor-text-done')]) {
      await t.tap(find.byKey(Key(opens)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 80));
      expect(t.getRect(picture), at, reason: opens);
      await t.pumpAndSettle();
      expect(t.getRect(picture), at, reason: opens);
      await t.tap(find.byKey(Key(closes)));
      await t.pumpAndSettle();
    }
    await t.tap(find.byKey(const Key('editor-stickers')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sticker-tray')), findsOneWidget);
    expect(t.getRect(picture), at);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the keyboard lifts the caption over the photo; the photo stays, and a tap on it only closes the keyboard', (t) async {
    await open(t);
    final at = t.getRect(picture), bar = t.getRect(find.byKey(const Key('editor-caption')));
    await t.showKeyboard(find.byKey(const Key('editor-caption')));
    await t.pumpWidget(_app(t.widget(find.byType(PhotoEditorView)), keys: 300));
    await t.pumpAndSettle();
    expect(t.getRect(picture), at);
    expect(t.getRect(find.byKey(const Key('editor-caption'))).bottom, closeTo(bar.bottom - 300, 1));
    await t.tapAt(at.center);
    await t.pump();
    expect(t.testTextInput.isVisible, isFalse);
    expect(t.widget<OcEditPicture>(picture).board.edited, isFalse);
  });

  testWidgets('a text is typed on the photo, a tap on it changes it, emptied it goes', (t) async {
    await open(t);
    final l = await write(t, 'Row F!');
    expect(find.descendant(of: picture, matching: find.text('Row F!')), findsOneWidget);
    expect(FakeDialogs.of().shown, isEmpty, reason: 'no box to type in');
    await t.tapAt(t.getCenter(find.text('Row F!')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('colour-app.edit.color3')));
    await t.enterText(find.byKey(const Key('editor-layer-text')), 'Row G!');
    await t.tap(find.byKey(const Key('editor-text-done')));
    await t.pumpAndSettle();
    expect(find.text('Row G!'), findsOneWidget);
    expect(l.color, ocEditColors[2].$1);
    await t.tapAt(t.getCenter(find.text('Row G!')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('editor-layer-text')), ' ');
    await t.tap(find.byKey(const Key('editor-text-done')));
    await t.pumpAndSettle();
    expect(t.widget<OcEditPicture>(picture).board.items, isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('the size of the words: the slider beside them, up is bigger, and they are that big on the photo', (t) async {
    await open(t);
    await write(t, 'Row F!');
    final small = t.getRect(find.text('Row F!')).width;
    await t.tapAt(t.getCenter(find.text('Row F!')));
    await t.pumpAndSettle();
    final slider = find.byKey(const Key('editor-text-size')), field = find.byKey(const Key('editor-layer-text'));
    final before = t.getRect(field).width;
    await t.dragFrom(t.getCenter(slider), const Offset(0, -40));
    await t.pumpAndSettle();
    expect(t.getRect(field).width, greaterThan(before * 1.3));
    expect(t.testTextInput.isVisible, isTrue, reason: 'still typing');
    await t.tapAt(t.getTopLeft(slider) + const Offset(20, 20));
    await t.pumpAndSettle();
    expect(field, findsOneWidget, reason: 'a touch beside the knob is not "done"');
    final typed = t.getRect(field).width;
    await t.tap(find.byKey(const Key('editor-text-done')));
    await t.pumpAndSettle();
    expect(t.getRect(find.text('Row F!')).width, closeTo(typed, typed * .1));
    expect(t.getRect(find.text('Row F!')).width, greaterThan(small * 1.3));
  });

  testWidgets('one finger moves a text; two fingers beside it, even far from it, make it bigger, smaller and turn it', (t) async {
    await open(t);
    final l = await write(t, 'Row F!');
    final seen = find.text('Row F!');
    double wide() => t.getRect(seen).width;
    // moved: it stays under the finger
    final from = t.getCenter(seen);
    var one = await t.startGesture(from);
    await one.moveBy(const Offset(0, 10));
    for (var i = 0; i < 4; i++) {
      await one.moveBy(const Offset(10, 5));
    }
    await t.pump();
    expect(t.getCenter(seen) - from, offsetMoreOrLessEquals(const Offset(40, 20), epsilon: 1));
    await one.up();
    await t.pumpAndSettle();

    // two fingers, none of them on it
    final small = wide(), pic = t.getRect(pad);
    one = await t.startGesture(Offset(100, pic.top + 150), pointer: 11);
    final two = await t.startGesture(Offset(200, pic.top + 150), pointer: 12);
    await two.moveBy(const Offset(6, 0));
    for (var i = 0; i < 10; i++) {
      await two.moveBy(const Offset(10.6, 0));
    }
    await t.pump();
    expect(wide(), closeTo(small * 2, small * .05), reason: 'twice as far apart, twice as big');
    expect(l.turn, 0, reason: 'fingers never move quite straight: it only turns when it is meant');
    for (var i = 0; i < 10; i++) {
      await two.moveBy(const Offset(-10.6, 0));
    }
    await t.pump();
    expect(wide(), closeTo(small, small * .05));
    for (var i = 0; i < 20; i++) {
      await two.moveBy(const Offset(-3, 5));
    }
    await t.pump();
    expect(l.turn, greaterThan(.4));
    // one finger leaves: no jump
    final before = l.at;
    await two.up();
    await one.moveBy(const Offset(1, 0));
    await t.pump();
    expect((l.at - before).distance, lessThan(.02));
    await one.up();
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('dropped on the bin it goes; an emoji of the tray comes in the middle', (t) async {
    await open(t);
    await t.runAsync(() => locator<EmojiService>().load());
    await t.tap(find.byKey(const Key('editor-stickers')));
    await t.pump();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('emoji-😀')));
    await t.pumpAndSettle();
    final emoji = find.descendant(of: picture, matching: find.text('😀'));
    expect(t.getCenter(emoji), offsetMoreOrLessEquals(t.getCenter(picture), epsilon: 1));
    final g = await t.startGesture(t.getCenter(emoji));
    await g.moveBy(const Offset(0, 10));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('editor-bin')), findsOneWidget);
    expect(find.byKey(const Key('editor-caption')), findsNothing, reason: 'the bars leave while something is held');
    await g.moveTo(t.getCenter(find.byKey(const Key('editor-bin'))));
    await t.pumpAndSettle();
    await g.up();
    await t.pumpAndSettle();
    expect(emoji, findsNothing);
    expect(find.byKey(const Key('editor-bin')), findsNothing);
    expect(find.byKey(const Key('editor-caption')), findsOneWidget);
  });

  testWidgets('the pen: the bar fades while a finger draws and comes back; Undo takes the line away', (t) async {
    await open(t);
    await t.tap(find.byKey(const Key('editor-draw')));
    await t.pumpAndSettle();
    double bar() => t.widget<AnimatedOpacity>(find.byKey(const Key('editor-pens'))).opacity;
    expect(bar(), 1);
    final g = await t.startGesture(t.getCenter(pad));
    await g.moveBy(const Offset(30, 0));
    await g.moveBy(const Offset(30, 0));
    await t.pump();
    expect(bar(), 0);
    await g.up();
    await t.pumpAndSettle();
    expect(bar(), 1);
    final board = t.widget<OcEditPicture>(picture).board;
    expect(board.strokes.single.points, hasLength(3));
    await t.tap(find.byKey(const Key('editor-undo')));
    await t.pumpAndSettle();
    expect(board.strokes, isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('✕ with something on the photo asks first; without, it just closes', (t) async {
    await open(t);
    await t.tap(find.byKey(const Key('editor-close')));
    await t.pump();
    expect(FakeDialogs.of().shown, isEmpty);
    expect(nav.log.last, startsWith('back'));
    await t.pumpWidget(const SizedBox());

    await open(t);
    await write(t, 'Row F!');
    await t.tap(find.byKey(const Key('editor-close')));
    await t.pump();
    expect(FakeDialogs.of().shown, hasLength(1));
    expect(nav.log.where((l) => l.startsWith('back')), isEmpty, reason: 'not answered: it stays');
  });

  testWidgets('what is saved is the finished picture, even in the middle of a movement', (t) async {
    phone(t);
    late ui.Image image;
    await t.runAsync(() async => image = (await MediaService.imageOf(await png()))!);
    const size = Size(40, 20), key = ValueKey('saved'), cropped = OcCrop(rect: Rect.fromLTWH(0, 0, .5, 1));
    final board = OcEditBoard(size: size)..add(OcTextLayer(text: 'Gone', color: const Color(0xFF1DB37A), at: const Offset(.2, .3)));
    final text = OcTextLayer(text: 'Row F!', color: const Color(0xFFFFFFFF), at: const Offset(.25, .5));
    Widget canvas(OcEditBoard b) => _app(Center(child: RepaintBoundary(key: key, child: SizedBox(width: 200, height: 200, child: OcEditPicture(board: b, base: RawImage(image: image, fit: BoxFit.fill))))));

    await t.pumpWidget(canvas(board));
    await t.pumpAndSettle();
    board
      ..undo()
      ..setCrop(cropped)
      ..add(text);
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    final moving = await _bytes(t, find.byKey(key));
    // Send: one frame later it is all in its last place
    board
      ..still = true
      ..changed();
    await t.pump();
    final saved = await _bytes(t, find.byKey(key));

    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(canvas(OcEditBoard(size: size)
      ..setCrop(cropped)
      ..add(text)));
    await t.pumpAndSettle();
    final finished = await _bytes(t, find.byKey(key));
    expect(moving, isNot(finished));
    expect(saved, finished);
    await t.pumpWidget(const SizedBox());
    image.dispose();
  });

  testWidgets('Send gives the edited photo back, in its own shape', (t) async {
    await open(t);
    await write(t, 'Row F!');
    await t.tap(find.byKey(const Key('editor-send')));
    for (var i = 0; i < 40 && nav.args.lastOrNull is! OcEditedPhoto; i++) {
      await t.pump(const Duration(milliseconds: 16));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    }
    final r = nav.args.last;
    expect(r, isA<OcEditedPhoto>());
    expect((r! as OcEditedPhoto).photo.width / (r as OcEditedPhoto).photo.height, closeTo(2, .02));
  });

  testWidgets('the crop page: the photo glides there from its place in the editor with what is on it, and back', (t) async {
    phone(t);
    late ui.Image image;
    await t.runAsync(() async {
      await member();
      image = (await MediaService.imageOf(await png()))!;
    });
    final board = OcEditBoard(size: const Size(40, 20))..add(OcTextLayer(text: 'Row F!', color: const Color(0xFFFFFFFF)));
    const room = Rect.fromLTWH(0, 60, 390, 700);
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const SizedBox()));
    board.setAway(true);
    OcCrop? result;
    nav.currentState!
        .push<OcCrop>(PageRouteBuilder(
          opaque: false,
          transitionDuration: const Duration(milliseconds: 320),
          reverseTransitionDuration: const Duration(milliseconds: 280),
          pageBuilder: (_, _, _) => PhotoCropView(image: image, crop: board.crop, board: board, room: room),
        ))
        .then((r) => result = r);
    await t.pump();
    await t.pump();
    final there = OcEditPlace.fit(2, room);
    Rect frame() => t.getRect(find.byKey(const Key('crop-frame')));
    expect(frame().width, closeTo(there.width, 1), reason: 'the first picture of the page is the last one of the editor');
    expect(frame().center, offsetMoreOrLessEquals(there.center, epsilon: 1));
    await t.pump(const Duration(milliseconds: 160));
    final half = frame().width;
    await t.pumpAndSettle();
    expect(frame().width, lessThan(half));
    expect(find.text('Row F!'), findsOneWidget);
    expect(t.renderObject<RenderParagraph>(find.text('Row F!')).text.style!.decoration, isNot(TextDecoration.underline), reason: 'it stands on a page, like in the editor');
    await t.tap(find.text(locator<ConfigService>().t('app.edit.square')));
    await t.pumpAndSettle();
    expect(board.away, isTrue);
    await t.tap(find.byKey(const Key('crop-done')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 279));
    // almost gone: the square part covers where the editor will show it
    final square = OcEditPlace.fit(1, room);
    expect(frame().height, closeTo(square.height, 2));
    await t.pumpAndSettle();
    expect(result!.rect.width, closeTo(.5, .01));
    expect(board.away, isFalse, reason: 'the editor shows it again');
    await t.pumpWidget(const SizedBox());
    image.dispose();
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
    expect(find.byKey(const Key('editor-draw')), findsOneWidget);
    expect(find.byKey(const Key('story-going')), findsNothing);
    media.part!(.4);
    // a sticker on it, before the smaller video is there
    await t.tap(find.byKey(const Key('editor-stickers')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('emoji-😀')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('story-caption')), 'Kick-off');
    await t.pump();
    await t.tap(find.byKey(const Key('story-share')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Preparing 40%'), findsOneWidget);
    expect(find.byKey(const Key('editor-draw')), findsNothing);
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
    expect(locator<PageNoteService>().last, locator<ConfigService>().t('stories.err.videoBig'));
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
    for (var i = 0; i < 100 && find.byKey(const Key('story-caption')).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('story-caption')), 'Row F');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump();
    await t.tap(find.byKey(const Key('editor-draw')));
    await t.pump(const Duration(milliseconds: 60));
    expect(find.byKey(const Key('story-caption')), findsOneWidget, reason: 'on its way out');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('story-caption')), findsNothing);
    await t.drag(find.byKey(const Key('editor-pad')), const Offset(60, 20));
    await t.pump();
    await t.tap(find.byKey(const Key('editor-undo')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('editor-draw-done')));
    await t.pumpAndSettle();
    expect(find.text('Row F'), findsOneWidget);
    // a sticker dropped on the bin
    await t.tap(find.byKey(const Key('editor-stickers')));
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
