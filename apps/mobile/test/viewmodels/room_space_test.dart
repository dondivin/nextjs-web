// J11 The space each chat takes on this phone, and freeing it.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/models/space.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/api_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/db/oc_database.dart';
import 'package:talkbie/services/db/oc_repositories.dart';
import 'package:talkbie/services/e2ee/oc_sealed.dart';
import 'package:talkbie/services/e2ee_service.dart';
import 'package:talkbie/services/expiry_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/space_service.dart';
import 'package:talkbie/services/sync_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/views/data_storage/data_storage_viewmodel.dart';
import 'package:talkbie/ui/views/room_space/room_space_view.dart';
import 'package:talkbie/ui/views/room_space/room_space_viewmodel.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2', gone = '6b1e9be452f3730f6bbe9bff';
const app = 'pm:$ben';
late String pm, old;
late Directory media, open;
late ({FakeServer server, FakeNavigation nav, FakeLive live}) s;
int _n = 0;

String pair(String other) => 'pm:${([locator<ChatService>().uid!, other]..sort()).join('_')}';

Future<void> member() async {
  s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  media = Directory.systemTemp.createTempSync('oc-space-media');
  open = Directory.systemTemp.createTempSync('oc-space-open');
  E2eeService.mediaDir = () async => media;
  ExpiryService.openDir = () async => open;
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  locator<ExpiryService>().start();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  await locator<E2eeService>().ready;
  open.createSync();   // (signing in emptied it: ExpiryService.forgetFiles)
  s.server
    ..on('/chat-api/receipt', (_) => {'ok': true})
    ..on('/chat-api/presence', (_) => {'ok': true});
  pm = pair(ben);
  old = pair(gone);
}

/// an encrypted message with a file, opened on this phone; the bytes the server holds, by address
final onServer = <String, Uint8List>{};
Future<({String id, String sha})> sealed(String room, String kind, int size, {bool expired = false, bool here = true, int? ts}) async {
  final id = '6d${(++_n).toRadixString(16).padLeft(22, '0')}', at = ts ?? DateTime.now().millisecondsSinceEpoch + _n;
  final raw = Uint8List.fromList(List.filled(size, _n % 250)), e = OcFileCrypto.encrypt(raw), url = 'https://files.test/$id';
  onServer[url] = e.data;
  final wire = {
    'id': id, 'by': ben, 'text': '', 'ts': at, 'up': at, 'room': room, 'reply': null, 'reactions': <String, Object?>{},
    'cipher': {'v': 1, 't': 'msg', 'b': base64Encode(utf8.encode(id))}, if (expired) 'expired': 'photo',
  };
  final m = ApiMessage.fromJson(wire);
  if (here) File('${media.path}/${e.sha}').writeAsBytesSync(raw);
  await E2eeRepository().putPlain(
    key: '$id:${OcFileCrypto.sha256Hex(utf8.encode(m.cipher!.b)).substring(0, 24)}',
    id: id,
    ok: true,
    json: jsonEncode({'v': 1, 'text': '', kind: {'url': url, 'key': e.key, 'sha': e.sha, 'size': size, if (kind == 'doc') 'name': 'a.pdf', 'dur': 3}}),
  );
  await MessageRepository().put([m]);
  return (id: id, sha: e.sha);
}

bool has(String sha) => File('${media.path}/$sha').existsSync();
Future<OcRoomSpace> of(String room) async => (await locator<SpaceService>().measure()).rooms.firstWhere((r) => r.room == room);

/// the app starts again on the same phone: what was opened is read from the database
Future<void> reread() async {
  await locator<E2eeService>().takeIn(() async {});
  await settled();
}

void main() {
  test('each chat has its files by kind, its messages and what waits; the biggest first', () async {
    await member();
    final p1 = await sealed(pm, 'image', 3000);
    await sealed(pm, 'image', 1000);
    await sealed(pm, 'image', 9999, here: false);   // (never downloaded: takes nothing)
    final v = await sealed(pm, 'video', 5000);
    await sealed(pm, 'voice', 700);
    await sealed(old, 'doc', 20000);
    // the same message sealed again (an edit) names the same photo: counted once
    await E2eeRepository().putPlain(key: '${p1.id}:again', id: p1.id, ok: true, json: jsonEncode({'text': 'x', 'image': {'sha': p1.sha}}));
    // a copy of the video, made to open it; one of a message that is no longer here
    File('${open.path}/${v.id}-video.mp4').writeAsBytesSync(Uint8List(5000));
    File('${open.path}/6dffffffffffffffffffffff-x.pdf').writeAsBytesSync(Uint8List(40));

    final x = await locator<SpaceService>().measure();
    expect(x.rooms.map((r) => r.room).take(2), [old, pm]);
    final r = x.rooms[1];
    expect({for (final e in r.files.entries) e.key: (e.value.count, e.value.bytes, e.value.free)}, {
      OcFileKind.photo: (2, 4000, 4000),
      OcFileKind.video: (2, 10000, 10000),
      OcFileKind.voice: (1, 700, 700),
    });
    expect(r.text, greaterThan(500));
    expect(r.bytes, 14700 + r.text);
    expect(x.bytes, x.rooms.fold(0, (n, r) => n + r.bytes) + x.temp + x.other);

    final m = DataStorageViewModel();
    await m.load();
    expect(m.detail(r), 'Videos 2 · Photos 2 · Voice messages 1');
    expect(m.pictureOf(pm).name, locator<ChatService>().nameOf(ben));
    expect(m.pictureOf('g:6b1e9be452f3730f6bbe9b00').name, 'Older chat');
    m.dispose();
  });

  test('freeing removes the picked kinds of that chat only; the messages stay and a tap brings a photo back', () async {
    await member();
    final photo = await sealed(pm, 'image', 3000), voice = await sealed(pm, 'voice', 700), video = await sealed(pm, 'video', 900);
    final other = await sealed(old, 'image', 800);
    File('${open.path}/${video.id}-video.mp4').writeAsBytesSync(Uint8List(900));
    await reread();

    final m = RoomSpaceViewModel(room: pm);
    await m.load();
    expect(m.free, 3000 + 700 + 1800);
    m.toggle(OcFileKind.voice);
    expect(m.free, 4800);
    await locator<SpaceService>().free(pm, m.picked);
    await m.load();
    expect((has(photo.sha), has(video.sha), has(voice.sha), has(other.sha)), (false, false, true, true));
    expect(open.listSync(), isEmpty);
    expect(m.free, 0, reason: 'only the voice message is left, and it isn’t picked');
    expect(m.files.single.$1, OcFileKind.voice);

    // the chat: the photo waits for a tap, also after a restart, though photos load by themselves
    var asked = 0;
    locator<ApiService>().download = (url, {watch}) async {
      asked++;
      return onServer[url] ?? (throw const OcError(status: 404));
    };
    await reread();
    final chat = locator<ChatService>(), c = ConversationViewModel(roomId: app);
    ApiMessage msg(String id) => chat.messages(app).firstWhere((x) => x.id == id);
    expect(msg(photo.id).image!.url, 'sealed:${photo.sha}');
    expect(c.photoLoads(msg(photo.id)), isFalse);
    c.photoUrl(msg(photo.id));
    await settled();
    expect(asked, 0);
    c.loadPhoto(msg(photo.id));
    c.photoUrl(msg(photo.id));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(asked, 1);
    expect(has(photo.sha), isTrue);
    for (var i = 0; i < 100 && !msg(photo.id).image!.url.startsWith('file:'); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));   // (a busy computer is slow)
    }
    expect(msg(photo.id).image!.url, startsWith('file:'));
    expect(locator<E2eeService>().freed('sealed:${photo.sha}'), isFalse);

    // a voice message too: brought back, then played
    await locator<SpaceService>().free(pm, {OcFileKind.voice});
    expect(msg(voice.id).voice!.url, 'sealed:${voice.sha}');
    expect(asked, 1);
    await c.playVoice(msg(voice.id));
    expect(asked, 2);
    expect(c.isPlaying(msg(voice.id)), isTrue);
    c.dispose();
    m.dispose();
  });

  test('files of saved messages, and files the server deleted, stay', () async {
    await member();
    final kept = await sealed(pm, 'image', 3000), last = await sealed(pm, 'image', 2000, expired: true), goes = await sealed(pm, 'image', 1000);
    await reread();
    final chat = locator<ChatService>();
    await chat.setSaved(app, chat.messages(app).firstWhere((x) => x.id == kept.id), true);
    final part = (await of(pm)).files[OcFileKind.photo]!;
    expect((part.count, part.bytes, part.free), (3, 6000, 1000));
    await locator<SpaceService>().free(pm, {OcFileKind.photo});
    expect((has(kept.sha), has(last.sha), has(goes.sha)), (true, true, false));

    // clearing the chat: its files go too, not the saved one's
    await chat.clearChat(app);
    await settled();
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect((has(kept.sha), has(last.sha)), (true, false));
  });

  test('Clear removes old files no message names; a new one, a saved one and the chats’ files stay', () async {
    await member();
    final photo = await sealed(pm, 'image', 3000);
    File file(String name, {required int days}) => File('${media.path}/$name')
      ..writeAsBytesSync(Uint8List(100))
      ..setLastModifiedSync(DateTime.now().subtract(Duration(days: days)));
    final lost = file('a' * 64, days: 3), arriving = file('b' * 64, days: 0);
    final before = await locator<SpaceService>().measure();
    expect((before.temp, before.other), (5 * 1024 * 1024 + 100, 100));
    await locator<SpaceService>().clear();
    expect((lost.existsSync(), arriving.existsSync(), has(photo.sha)), (false, true, true));
    expect((await locator<SpaceService>().measure()).temp, 0);
  });

  test('signed out: no opened file stays on the phone, stories and copies neither', () async {
    await member();
    final photo = await sealed(pm, 'image', 3000);
    Directory('${media.path}/stories').createSync();
    File('${media.path}/stories/x-f.img').writeAsBytesSync(Uint8List(10));
    File('${open.path}/${photo.id}-a.pdf').writeAsBytesSync(Uint8List(10));
    await locator<SyncService>().forget();
    expect(media.listSync(), isEmpty);
    expect(open.existsSync(), isFalse);
    expect(await locator<OcDatabase>().select(locator<OcDatabase>().messages).get(), isEmpty);
  });

  testWidgets('a chat’s storage builds in every style, with big text', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await member();
      await sealed(pm, 'image', 3000);
      await sealed(pm, 'doc', 2000000);
    });
    for (final style in OcStyle.values) {
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(size: Size(360, 740), textScaler: TextScaler.linear(1.5)),
        child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, style), home: RoomSpaceView(key: Key(style.id), room: pm)),
      ));
      // (it reads the files for real: slow on a busy computer; goes on as soon as it is there)
      for (var i = 0; i < 800 && find.text('Free up 1.9 MB').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
        await tester.pump();
      }
      expect(tester.takeException(), isNull, reason: style.id);
      expect(find.text('Free up 1.9 MB'), findsOneWidget);
    }
    await tester.tap(find.byKey(const Key('kind-doc')));
    await tester.pump();
    expect(find.text('Free up 3 KB'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
