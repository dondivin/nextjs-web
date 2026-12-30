import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/services/emoji_service.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/app/app.router.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/photo_edit.dart';
import 'package:oddsclub/services/api/generated/api_client.g.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/media_service.dart';
import 'package:oddsclub/services/menu_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/photo_crop/photo_crop_view.dart';
import 'package:oddsclub/ui/views/photo_editor/photo_editor_view.dart';
import 'package:oddsclub/ui/views/photo_editor/photo_editor_viewmodel.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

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
  test('C7 untouched: the original goes; text, a sticker, a line and a crop make it edited; undo', () async {
    final x = await member();
    final photo = await png();
    final m = PhotoEditorViewModel(photo: photo, caption: 'Row F');
    await m.load();
    expect(m.image!.width, 40);
    expect(m.edited, isFalse);

    FakeDialogs.of().answers.add('Row F!');
    await m.addText();
    expect((m.layers.single as OcTextLayer).text, 'Row F!');
    m.pickColor(PhotoEditorViewModel.colors[3]);
    expect((m.layers.single as OcTextLayer).color, PhotoEditorViewModel.colors[3]);

    m.setTool(EditTool.sticker);
    await Future<void>.delayed(Duration.zero);
    expect(m.mine.single.id, 'st1');
    m.addSticker(m.mine.single.url);
    expect(m.layers.last, isA<OcStickerLayer>());

    m.setTool(EditTool.draw);
    m.strokeStart(const Offset(.1, .1));
    m.strokeTo(const Offset(.5, .5));
    m.strokeEnd();
    expect((m.layers.last as OcStroke).points, hasLength(2));
    m.undo();
    expect(m.layers.last, isA<OcStickerLayer>());

    x.nav.results[Routes.photoCropView] = const OcCrop(rect: Rect.fromLTWH(0, 0, .5, 1), turns: 1);
    await m.openCrop();
    expect(m.crop.turns, 1);
    expect(m.edited, isTrue);

    // making and removing my own stickers
    (locator<MediaService>() as FakeMedia).nextPhoto = photo;
    await m.makeSticker();
    expect(m.mine.first.id, 'st2');
    (locator<MenuService>() as FakeMenus).next = 'remove';
    await m.stickerMenu(m.mine.first);
    expect(m.mine.map((s) => s.id), ['st1']);
    m.dispose();
  });

  test('C7 Send untouched: the same photo and the caption come back', () async {
    final x = await member();
    final photo = await png();
    final m = PhotoEditorViewModel(photo: photo, caption: ' Row F ');
    await m.load();
    await m.send((_) async => null, () async => const Size(400, 200));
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

  testWidgets('the editor (with its tools) and the crop page build', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late OcPickedPhoto photo;
    late ui.Image image;
    await tester.runAsync(() async {
      await member();
      photo = await png();
      final codec = await ui.instantiateImageCodec(Uint8List.fromList(photo.upload.bytes));
      image = (await codec.getNextFrame()).image;
    });
    final theme = OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first);
    await tester.pumpWidget(MaterialApp(theme: theme, home: PhotoEditorView(photo: photo)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(find.byType(OcPhotoCanvas), findsOneWidget);
    await tester.tap(find.byKey(const Key('editor-draw')));
    await tester.pump();
    expect(find.byType(OcColorDots), findsOneWidget);
    await tester.drag(find.byKey(const Key('editor-pad')), const Offset(60, 20));
    await tester.pump();
    await tester.tap(find.byKey(const Key('editor-stickers')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
    expect(find.byKey(const Key('sticker-tray')), findsOneWidget);
    // an emoji out of all of them, on the photo
    await tester.runAsync(() => locator<EmojiService>().load());
    await tester.tap(find.byKey(const Key('sticker-emoji')));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('emoji-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('emoji-😀')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('emoji-sheet')), findsNothing);
    expect(find.descendant(of: find.byType(OcPhotoCanvas), matching: find.text('😀')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(MaterialApp(theme: theme, home: PhotoCropView(image: image, crop: const OcCrop())));
    await tester.pump();
    await tester.tap(find.text('16:9'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.rotate_right_rounded));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
