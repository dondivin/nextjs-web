// The wallpaper behind the chats: one for all, one for a chat, my own photo, the team's; what is kept, what is deleted.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/api_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/start_service.dart';
import 'package:talkbie/services/theme_service.dart';
import 'package:talkbie/services/wallpaper_service.dart';
import 'package:talkbie/ui/common/theme/oc_chat_look.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/conversation/conversation_view.dart';
import 'package:talkbie/ui/views/wallpaper/wall_picker.dart';
import 'package:talkbie/ui/views/wallpaper/wallpaper_view.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2', pm = 'pm:$ben';
final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

Future<({FakeServer server, FakeNavigation nav, FakeLive live})> signedIn() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  for (final p in ['receipt', 'presence']) {
    s.server.on('/chat-api/$p', (_) => {'ok': true});
  }
  (locator<MediaService>() as FakeMedia).nextPhoto = await MediaService.photoOf(png, 1, 1);
  return s;
}

WallpaperService get walls => locator<WallpaperService>();
Future<List<String>> files() async {
  final d = await WallpaperService.folder();
  return [if (d.existsSync()) for (final f in d.listSync()) f.uri.pathSegments.last]..sort();
}

const pitch = OcWall.pattern(OcWallpaper.pitch), red = OcWall.colour(0xFF3D1F2C);

void main() {
  test('what was kept by an older version still reads; a bad one is plain', () {
    expect(OcChatLook.fromJson({'w': 'dots'}).wall, const OcWall.pattern(OcWallpaper.dots));
    for (final w in [pitch, red, const OcWall.picture('w1', team: 'x', tile: true, dim: .4)]) {
      expect(OcWall.fromJson(jsonDecode(jsonEncode(w.toJson()))), w);
    }
    for (final bad in [null, 3, 'gone', {'f': '../../secret'}, <String, Object?>{}]) {
      expect(OcWall.fromJson(bad), OcWall.plain);
    }
    expect(const OcWall.picture('a').darker(3).dim, OcWall.maxDim);
  });

  test('one for all, one for a chat; the chat goes back to the others; kept after a restart', () async {
    await signedIn();
    await walls.set(pitch);
    expect([walls.of(pm), walls.of('lounge')], [pitch, pitch]);
    await walls.set(red, room: pm);
    expect([walls.of(pm), walls.of('lounge'), locator<ThemeService>().look.wall], [red, pitch, pitch]);
    final again = WallpaperService();
    await again.init();
    await again.load();
    expect([again.of(pm), again.of('lounge')], [red, pitch]);
    await walls.unset(pm);
    expect([walls.hasOwn(pm), walls.of(pm)], [false, pitch]);
  });

  test('my photo is copied; what nothing uses is deleted; a slider that moves writes nothing', () async {
    await signedIn();
    final a = (await walls.pickPhoto())!;
    await walls.set(a, room: pm);
    expect(await files(), [a.file]);
    expect(walls.picture(a), isA<FileImage>());
    await walls.set(a.darker(.5), room: pm, keep: false);
    expect(walls.of(pm).dim, .5);
    final kept = WallpaperService();
    await kept.load();
    expect(kept.of(pm).dim, 0);
    // a new photo, while the first is still there, then in its place
    final b = (await walls.pickPhoto())!;
    expect(await files(), [a.file, b.file]);
    await walls.set(red, room: 'lounge');
    expect(await files(), [a.file, b.file], reason: 'the new one is on its way: not deleted');
    await walls.set(b, room: pm);
    expect(await files(), [b.file]);
    // the same one behind all chats: the chat may let go of it
    await walls.set(b);
    await walls.unset(pm);
    expect(await files(), [b.file]);
  });

  test('signed out: the chats\' own ones and my photo are gone, a pattern for all stays', () async {
    final s = await signedIn();
    s.server.on('/chat-api/logout', (_) => {'ok': true});
    final a = (await walls.pickPhoto())!;
    await walls.set(a);
    await walls.set(a, room: pm);
    await locator<StartService>().signedOut();
    expect([walls.all, walls.of(pm), await files()], [OcWall.plain, OcWall.plain, <String>[]]);
    await walls.set(pitch);
    await locator<StartService>().signedOut();
    expect(walls.all, pitch);
  });

  test('one of the team\'s: copied, with its darkness (the server says it in percent)', () async {
    await signedIn();
    locator<ApiService>().download = (url, {watch}) async => Uint8List.fromList(png);
    final w = await walls.take(const ApiWallpaper(id: 'w9', name: 'Stadium', url: '/x.webp', mode: ApiWallpaperMode.cover, dim: 20));
    await walls.set(w);
    expect([w.team, w.dim, w.tile, await files()], ['w9', .2, false, [w.file]]);
  });

  test('a photo that can\'t be read, or none picked: nothing changes', () async {
    await signedIn();
    await walls.set(pitch, room: pm);
    final m = WallPickerModel(pm);
    (locator<MediaService>() as FakeMedia).nextPhoto = null;
    await m.choosePhoto();
    expect([m.wall, m.busyWith], [pitch, null]);
    locator<ApiService>().download = (url, {watch}) async => throw const SocketException('offline');
    await m.takeTeam(const ApiWallpaper(id: 'w9', name: 'Stadium', url: '/x.webp', mode: ApiWallpaperMode.cover, dim: 20));
    expect([m.wall, m.busyWith], [pitch, null]);
  });

  testWidgets('the page of one chat: pick, darken only a picture, like the others again', (tester) async {
    await tester.runAsync(signedIn);
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: locator<ThemeService>().theme, home: const WallpaperView(room: pm)));
    await tester.pumpAndSettle();
    Future<void> tap(String key) async {
      await tester.runAsync(() async {
        await tester.tap(find.byKey(Key(key)));
        await Future<void>.delayed(const Duration(milliseconds: 60));
        // (a picture is being kept: until it is, however busy the computer)
        for (var i = 0; i < 500; i++) {
          await tester.pump();
          if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
    }

    await tap('wall-colour-8');
    expect([walls.of(pm), walls.all], [red, OcWall.plain]);
    expect(find.byType(Slider), findsNothing);
    await tap('wall-photo');
    expect(walls.of(pm).file, isNotNull);
    expect(find.byType(Slider), findsOneWidget);
    await tap('wall-same');
    expect(walls.hasOwn(pm), isFalse);
    expect(find.byType(Slider), findsNothing);
  });

  testWidgets('the chat shows its own, and changes when another is picked', (tester) async {
    await tester.runAsync(signedIn);
    await tester.pumpWidget(MaterialApp(theme: locator<ThemeService>().theme, home: const ConversationView(roomId: pm)));
    await tester.pump(const Duration(seconds: 1));
    OcWallpaperView view() => tester.widget<OcWallpaperView>(find.byType(OcWallpaperView));
    OcWall paper() => tester.element(find.byType(OcBubble).first).ocLook.paper;
    expect([paper(), view().wall], [OcWall.plain, null]);
    final list = tester.state(find.byType(Scrollable).first);
    await tester.runAsync(() => walls.set(red, room: pm));
    await tester.pump(const Duration(seconds: 1));
    expect(paper(), red);
    expect(OcOnWall.of(tester.element(find.byType(OcBubble).first)), isTrue);
    expect(identical(tester.state(find.byType(Scrollable).first), list), isTrue, reason: 'the chat keeps its place');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
