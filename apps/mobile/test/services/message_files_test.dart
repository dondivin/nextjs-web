// The files of messages are downloaded to the phone first, as WhatsApp does it, and shown from there: photos, GIFs, videos, voice
// messages and documents (owner, 2 January 2027: "you just load from url … I didn't see the button to download", "all media").
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/models/space.dart';
import 'package:talkbie/services/api/generated/api_client.g.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/api/oc_watch.dart';
import 'package:talkbie/services/api_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/data_service.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/services/message_files_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/space_service.dart';
import 'package:talkbie/services/story_service.dart';
import 'package:talkbie/services/sync_service.dart';
import 'package:talkbie/services/theme_service.dart';
import 'package:talkbie/services/transfer_service.dart';
import 'package:talkbie/ui/common/theme/oc_chat_look.dart';
import 'package:talkbie/ui/views/conversation/conversation_view.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';

/// what was asked of the server; an answer may be held back
final asked = <String>[];
Completer<void>? hold;
Object? broken;

Future<FakeLive> member() async {
  asked.clear();
  hold = null;
  broken = null;
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  locator<ApiService>().download = (url, {watch}) async {
    asked.add(Uri.parse(url).path);
    if (hold case final h?) await Future.any([h.future, ?watch?.stopped]);
    if (watch?.isStopped ?? false) throw const OcStopped();
    if (broken case final b?) throw b;
    return Uint8List.fromList([1, 2, 3, 4]);
  };
  s.live.emit(fixture('hello_member.json'));
  await settled();
  for (final p in ['receipt', 'presence', 'typing']) {
    s.server.on('/chat-api/$p', (_) => {'ok': true});
  }
  return s.live;
}

final kinds = <OcFileKind, Map<String, Object?>>{
  OcFileKind.photo: {'image': {'url': '/a.webp', 'w': 400, 'h': 300, 'size': 1200000}},
  OcFileKind.video: {'video': {'url': '/a.mp4', 'dur': 12, 'w': 400, 'h': 300, 'size': 3400000}},
  OcFileKind.voice: {'voice': {'url': '/a.m4a', 'dur': 4, 'peaks': [10, 50]}},
  OcFileKind.doc: {'doc': {'url': '/a.pdf', 'name': 'Plan.pdf', 'mime': 'application/pdf', 'size': 52000}},
};

Map<String, Object?> wire(String id, Map<String, Object?> file, {String by = ben}) =>
    {'id': id, 'by': by, 'text': '', 'ts': DateTime.now().millisecondsSinceEpoch, 'room': 'lounge', 'reply': null, 'reactions': <String, Object?>{}, ...file};

Future<ApiMessage> arrives(FakeLive live, String id, Map<String, Object?> file) async {
  live.emit({'type': 'msg', 'm': wire(id, file)});
  await settled();
  return locator<ChatService>().messages('lounge').firstWhere((m) => m.id == id);
}

MessageFilesService get files => locator<MessageFilesService>();
DataService get data => locator<DataService>();
Future<void> until(bool Function() done) async {
  for (var i = 0; i < 2000 && !done(); i++) {   // (a busy computer is slow; goes on as soon as it is there)
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(done(), isTrue);
}

void main() {
  for (final e in kinds.entries) {
    test('${e.key.name}: comes by itself once, then is shown from the phone, offline and after a restart', () async {
      final live = await member();
      final m = await arrives(live, 'a1', e.value);
      await until(() => files.at(m) != null);
      expect(asked, hasLength(1), reason: 'when it arrived, before the chat is opened');
      broken = const OcError(status: 0);
      files.want(m);
      expect(await files.bring(m), startsWith('file:'));
      final again = MessageFilesService();
      await again.ready;
      expect(again.at(m), files.at(m));
      expect(asked, hasLength(1));
    });

    test('${e.key.name}: not by itself: a button, and a tap downloads it', () async {
      final live = await member();
      data.onWifi = false;
      if (e.key != OcFileKind.voice) await data.setAuto(e.key, OcAutoLoad.wifi);
      final m = await arrives(live, 'a1', e.value), c = ConversationViewModel(roomId: 'lounge');
      if (e.key == OcFileKind.voice) return c.dispose();   // (always comes, as in WhatsApp)
      expect((c.shown(m), c.waits(m)), (null, true));
      await pumpEventQueue();
      expect(asked, isEmpty);
      await c.download(m);
      expect((c.here(m), c.waits(m)), (true, false));
      c.dispose();
    });
  }

  test('on Wi-Fi again: what waits for it comes', () async {
    final live = await member();
    data.onWifi = false;
    final m = await arrives(live, 'v', kinds[OcFileKind.video]!), c = ConversationViewModel(roomId: 'lounge');
    c.shown(m);
    expect(c.waits(m), isTrue);
    data.onWifi = true;
    c.shown(m);
    expect(c.waits(m), isFalse, reason: 'on its way: a ring, no button');
    await until(() => c.here(m));
    c.dispose();
  });

  test('three at a time, the last one asked first; a tap does not wait its turn', () async {
    await member();
    hold = Completer();
    final all = [for (var i = 0; i < 6; i++) ApiMessage.fromJson(wire('q$i', {'image': {'url': '/$i.webp', 'w': 4, 'h': 3}}))];
    for (final m in all) {
      files.want(m);
    }
    await until(() => asked.length == 3);
    await pumpEventQueue();
    expect(asked, hasLength(3));
    final waiting = all.firstWhere((m) => !asked.contains('/${m.id.substring(1)}.webp'));
    final tapped = files.bring(waiting);
    await until(() => asked.length == 4);
    expect(asked.last, '/${waiting.id.substring(1)}.webp');
    hold!.complete();
    expect(await tapped, startsWith('file:'));
    await until(() => all.every((m) => files.at(m) != null));
    expect(asked.toSet(), hasLength(6));
    expect(asked, hasLength(6), reason: 'each one once');
  });

  test('stopped on its ring: it waits for a tap, nothing half is kept', () async {
    final live = await member();
    hold = Completer();
    final m = await arrives(live, 's', kinds[OcFileKind.photo]!), c = ConversationViewModel(roomId: 'lounge');
    await until(() => asked.length == 1);
    expect(locator<TransferService>().of('s').value, isNotNull);
    c.moving(m)!.onStop!();
    await until(() => c.waits(m));
    c.shown(m);
    await pumpEventQueue();
    expect((asked.length, c.waits(m), files.at(m)), (1, true, null));
    hold!.complete();
    await c.download(m);
    expect(c.here(m), isTrue);
    c.dispose();
  });

  test('it failed: the button is back; the network is back: it comes by itself', () async {
    final live = await member();
    broken = const OcError(status: 0);
    final m = await arrives(live, 'f', kinds[OcFileKind.photo]!), c = ConversationViewModel(roomId: 'lounge');
    await until(() => c.waits(m));
    c.shown(m);
    await pumpEventQueue();
    expect(asked, hasLength(1), reason: 'not asked again and again');
    broken = null;
    data
      ..seen(const [])
      ..seen(const [.wifi]);
    await pumpEventQueue();
    c.shown(m);
    await until(() => c.here(m));
    c.dispose();
  });

  test('a file that is not the one sent is not kept', () async {
    await member();
    final m = ApiMessage.fromJson(wire('x', {'doc': {'url': '/a.pdf', 'name': 'a.pdf', 'mime': 'application/pdf', 'sha256': 'f' * 64}}));
    await expectLater(files.bring(m), throwsA(anything));
    expect(files.at(m), isNull);
  });

  test('a document: the first tap downloads it, then it is here under its own name; deleted with its message', () async {
    final live = await member();
    await data.setAuto(OcFileKind.doc, OcAutoLoad.never);
    final m = await arrives(live, 'd', kinds[OcFileKind.doc]!), c = ConversationViewModel(roomId: 'lounge');
    await c.openDocument(m);
    await until(() => c.here(m));
    final path = (await files.open(m))!;
    expect(path, endsWith('/d/Plan.pdf'));
    await locator<SyncService>().messages.remove(['d']);
    await until(() => !File(path).existsSync());
    c.dispose();
  });

  test('removed to free space: counted by kind, gone, and back on a tap only', () async {
    final live = await member();
    final m = await arrives(live, 'p', kinds[OcFileKind.photo]!);
    await until(() => files.at(m) != null);
    final space = locator<SpaceService>();
    final part = (await space.measure()).rooms.firstWhere((r) => r.room == 'lounge').files[OcFileKind.photo]!;
    expect((part.count, part.bytes, part.free), (1, 4, 4));
    await space.free('lounge', {OcFileKind.photo});
    files.want(m);
    await pumpEventQueue();
    expect((files.at(m), files.coming(m), asked.length), (null, false, 1));
    expect((await space.measure()).of(OcFileKind.photo), 0);
    expect(await files.bring(m), startsWith('file:'));
  });

  test('mine are kept as I sent them: never downloaded', () async {
    final live = await member();
    final s = locator<ApiService>().transport as FakeServer;
    s.on('/chat-api/image', (_) => {'ok': true, 'id': 'mine1'});
    s.on('/chat-api/voice', (_) => {'ok': true, 'id': 'mine2'});
    final chat = locator<ChatService>();
    await chat.sendPhoto('lounge', const OcPickedPhoto(upload: OcUpload(bytes: [9, 9], filename: 'a.jpg', contentType: 'image/jpeg'), width: 4, height: 3));
    await settled();
    live.emit({'type': 'msg', 'm': wire('mine1', kinds[OcFileKind.photo]!, by: ana)});
    await settled();
    final m = chat.messages('lounge').firstWhere((x) => x.id == 'mine1');
    await until(() => files.at(m) != null);
    expect(File.fromUri(Uri.parse(files.at(m)!)).readAsBytesSync(), [9, 9]);
    expect(asked, isEmpty);
  });

  test('a view-once photo is never kept here', () async {
    await member();
    final m = ApiMessage.fromJson(wire('o', {...kinds[OcFileKind.photo]!, 'once': {'by': <String>[]}}));
    files.want(m);
    await pumpEventQueue();
    expect(await files.bring(m), isNull);
    expect(asked, isEmpty);
  });

  test('a story is downloaded once, then played from the phone', () async {
    await member();
    final at = DateTime.now().millisecondsSinceEpoch, stories = locator<StoryService>();
    final i = ApiStoryItem.fromJson({'id': 'aa', 'kind': 'video', 'url': '/s.mp4', 'thumb': '/s.webp', 'text': '', 'at': at, 'expiresAt': at + 9999999, 'seen': false, 'replies': true, 'views': 0});
    final first = await stories.bring(i);
    expect([first.url, first.thumb, first.overlay], [endsWith('aa-f.mp4'), startsWith('file:'), null]);
    broken = const OcError(status: 0);
    expect((await stories.bring(i)).url, first.url);
    expect(asked, hasLength(2));
  });

  // ---- what the chat shows ----
  Future<void> page(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: locator<ThemeService>().theme, home: const ConversationView(roomId: 'lounge')));
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('the chat: an arrow with the size on each one that is not here; a tap, and it is here', (t) async {
    await t.runAsync(() async {
      final live = await member();
      data.onWifi = false;
      await data.setAuto(OcFileKind.photo, OcAutoLoad.never);
      for (final k in [OcFileKind.photo, OcFileKind.video, OcFileKind.doc]) {
        await arrives(live, 'w-${k.name}', kinds[k]!);
      }
    });
    await page(t);
    Finder inside(Type of, IconData icon) => find.descendant(of: find.byType(of), matching: find.byIcon(icon));
    expect(inside(OcPhotoView, Icons.arrow_downward_rounded), findsOneWidget);
    expect(inside(OcVideoView, Icons.arrow_downward_rounded), findsOneWidget);
    expect(inside(OcVideoView, Icons.play_arrow_rounded), findsNothing);
    expect(find.byKey(const Key('doc-download')), findsOneWidget);
    expect(find.text('1.1 MB'), findsOneWidget);
    expect(asked, isEmpty);
    for (final of in [OcPhotoView, OcVideoView, OcDocView]) {
      await t.runAsync(() async {
        await t.tap(find.byType(of));
        await Future<void>.delayed(const Duration(milliseconds: 420));   // (a document waits for a second tap first)
      });
      await t.pump();
    }
    await t.pump(const Duration(seconds: 1));
    expect(asked, hasLength(3));
    expect(inside(OcPhotoView, Icons.arrow_downward_rounded), findsNothing);
    expect(inside(OcVideoView, Icons.play_arrow_rounded), findsOneWidget);
    expect(find.byKey(const Key('doc-download')), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('the picture of who wrote it sits next to the bubble, in every shape', (t) async {
    await t.runAsync(() async => arrives(await member(), 'g', kinds[OcFileKind.photo]!));
    for (final shape in OcBubbleShape.values) {
      await t.runAsync(() => locator<ThemeService>().setLook(OcChatLook(bubble: shape)));
      await page(t);
      final pic = find.byType(OcPhotoView), row = find.ancestor(of: pic, matching: find.byType(Row)).last;
      final face = t.getRect(find.descendant(of: row, matching: find.byType(OcAvatar)).first);
      final gap = t.getRect(pic).left - face.right;
      // (to the picture: its border of 4 is inside that, and the room of a tail where there is one)
      expect(gap, inInclusiveRange(4, 18), reason: '${shape.name}: $gap');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    }
  });
}
