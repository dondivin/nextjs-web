import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/photo_edit.dart';
import 'package:talkbie/services/api/generated/api_client.g.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/services/menu_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/views/photo_crop/photo_crop_view.dart';
import 'package:talkbie/ui/views/photo_editor/photo_editor_viewmodel.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

Future<({FakeServer server, FakeNavigation nav})> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  var n = 0;
  s.server.on('/chat-api/image', (_) => {'id': '6b1e9c1c968bc6553d7417${(n++).toString().padLeft(2, '0')}'});
  s.server.on('/chat-api/stickers', (_) => {'stickers': [{'id': 'st1', 'url': '/stickers/mine.webp'}]});
  s.server.on('/chat-api/sticker', (_) => {'sticker': {'id': 'st2', 'url': '/stickers/new.webp'}});
  s.server.on('/chat-api/sticker-remove', (_) => {'ok': true});
  return (server: s.server, nav: s.nav);
}

/// a real 40×20 PNG (the editor decodes it)
Future<OcPickedPhoto> png() async {
  final rec = ui.PictureRecorder();
  Canvas(rec).drawRect(const Rect.fromLTWH(0, 0, 40, 20), Paint()..color = const Color(0xFF2B6A45));
  final img = await rec.endRecording().toImage(40, 20);
  final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  return OcPickedPhoto(upload: OcUpload(bytes: bytes, filename: 'p.png', contentType: 'image/png'), width: 40, height: 20);
}

void main() {
  test('C7 untouched: the original goes; a text, a line and a crop make it edited; undo; my own stickers', () async {
    final x = await member();
    final photo = await png();
    final m = PhotoEditorViewModel(photo: photo, caption: 'Row F');
    await m.load();
    expect(m.image!.width, 40);
    expect(m.board.size, const Size(40, 20));
    expect(m.board.edited, isFalse);

    final text = OcTextLayer(text: 'Row F!', color: ocEditColors.first.$1), line = OcStroke(color: ocEditColors[2].$1, width: .01)..points.add(const Offset(.1, .1));
    m.board
      ..add(text)
      ..draw(line);
    expect(m.board.edited, isTrue);
    m.board.undo();
    expect(m.board.strokes, isEmpty);
    expect(m.board.items, [text]);
    m.board.undo();
    expect(m.board.canUndo, isFalse);
    expect(m.board.edited, isFalse);

    x.nav.results[Routes.photoCropView] = const OcCrop(rect: Rect.fromLTWH(0, 0, .5, 1), turns: 1);
    await m.openCrop(const Rect.fromLTWH(0, 60, 390, 600));
    expect(m.board.crop.turns, 1);
    expect(m.board.edited, isTrue);

    await m.loadStickers();
    expect(m.mine.single.id, 'st1');
    (locator<MediaService>() as FakeMedia).nextPhoto = photo;
    await m.makeSticker();
    expect(m.mine.first.id, 'st2');
    (locator<MenuService>() as FakeMenus).next = 'remove';
    m.stickers.first.onHold!();
    await Future<void>.delayed(Duration.zero);
    expect(m.mine.map((s) => s.id), ['st1']);
    m.dispose();
  });

  test('a crop or a turn takes what is on the picture along: it stays on the same spot of it', () {
    const picture = Size(400, 200), room = Rect.fromLTWH(0, 60, 390, 600), spot = Offset(.25, .5);
    final whole = OcEditPlace.within(room, picture: picture, crop: const OcCrop());
    expect(whole.shown.size, const Size(390, 195));
    expect(whole.toScreen(spot), offsetMoreOrLessEquals(Offset(390 * .25, whole.shown.center.dy), epsilon: .01));
    // the left half is kept: the spot is in its middle
    final half = OcEditPlace.within(room, picture: picture, crop: const OcCrop(rect: Rect.fromLTWH(0, 0, .5, 1)));
    expect(half.shown.width, closeTo(half.shown.height, .01));
    expect(half.toScreen(spot), offsetMoreOrLessEquals(half.shown.center, epsilon: .01));
    // a quarter turn to the right: the left end is at the top
    final turned = OcEditPlace.within(room, picture: picture, crop: const OcCrop(turns: 1));
    expect(turned.shown.width / turned.shown.height, closeTo(.5, .001));
    expect(turned.toScreen(spot), offsetMoreOrLessEquals(Offset(turned.shown.center.dx, turned.shown.top + turned.shown.height * .25), epsilon: .01));
    for (final p in [whole, half, turned]) {
      expect(p.toPicture(p.toScreen(spot)), offsetMoreOrLessEquals(spot, epsilon: .0001));
      expect(p.toScreen(p.fresh.at), offsetMoreOrLessEquals(p.shown.center, epsilon: .01), reason: 'something new comes in the middle of what is seen');
      expect(p.turned + p.fresh.turn, closeTo(0, .0001), reason: 'and upright');
    }
  });

  test('C7 Send untouched: the same photo and the caption come back', () async {
    final x = await member();
    final photo = await png();
    final m = PhotoEditorViewModel(photo: photo, caption: ' Row F ');
    await m.load();
    await m.send();
    expect(x.nav.log.last, startsWith('back'));
    final r = x.nav.args.last;
    expect(r, isA<OcEditedPhoto>());
    expect((r! as OcEditedPhoto).photo, same(photo));
    expect((r as OcEditedPhoto).caption, 'Row F');
  });

  test('C6 several photos from the library: an album (one batch, the caption on the first); one opens the editor', () async {
    final x = await member();
    final media = locator<MediaService>() as FakeMedia;
    final a = await png(), b = await png();
    media.nextPhotos = [a, b];
    (locator<MenuService>() as FakeMenus).next = 'library';
    final m = ConversationViewModel(roomId: 'lounge');
    m.text.text = 'From the gate';
    await m.attach();
    final sends = x.server.calls.where((c) => c.$1 == '/chat-api/image').toList();
    expect(sends, hasLength(2));
    expect(sends.first.$2['batch'], isNotNull);
    expect(sends.first.$2['batch'], sends.last.$2['batch']);
    expect(sends.first.$2['text'], 'From the gate');
    expect(sends.last.$2.containsKey('text'), isFalse);

    media.nextPhotos = [a];
    (locator<MenuService>() as FakeMenus).next = 'library';
    x.nav.results[Routes.photoEditorView] = (photo: a, caption: 'Edited', once: false);
    await m.attach();
    expect(x.nav.log.where((l) => l.contains('photo-editor')), isNotEmpty);
    expect(x.server.calls.last.$2['text'], 'Edited');
    m.dispose();
  });

  testWidgets('the photo editor and the crop page alone build, light and undecodable photos too', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late ui.Image image;
    await tester.runAsync(() async {
      await member();
      image = (await MediaService.imageOf(await png()))!;
      expect(await MediaService.imageOf(const OcPickedPhoto(upload: OcUpload(bytes: [1, 2, 3], filename: 'p.heic', contentType: 'image/heic'), width: 3, height: 4)), isNull);
    });
    final theme = OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first);
    await tester.pumpWidget(MaterialApp(theme: theme, home: PhotoCropView(image: image, crop: const OcCrop())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('16:9'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.rotate_right_rounded));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
