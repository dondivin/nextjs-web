// Pictures of people are on the phone and ready with the first screen (owner, 2026-12-31: "after splash it looks like it
// tries to load the profile pictures … it must in that time the splash was loading, like WhatsApp").
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/api_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/db/oc_database.dart';
import 'package:talkbie/services/picture_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/start_service.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';
import 'package:drift/native.dart';

import '../helpers/oc_test_services.dart';

final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
const url = 'https://x.test/ben.webp', ben = '6b1e9be452f3730f6bbe9bf2';

void main() {
  setUp(() => PaintingBinding.instance.imageCache
    ..clear()
    ..clearLiveImages());

  Future<Uint8List> never(String _) => throw const SocketException('no network');

  test('downloaded once; after a restart it comes from the phone, also offline; gone when I sign out', () async {
    await setUpServices();
    final asked = <String>[];
    final one = locator<PictureService>()
      ..download = (u) async {
        asked.add(u);
        return png;
      };
    expect(await one.bytes(url), png);
    expect(await one.bytes(url), png);
    expect(asked, [url]);
    final again = PictureService()..download = never;
    expect(await again.bytes(url), png);
    expect((await PictureService.folder()).listSync(), hasLength(1), reason: 'no half files left');
    await again.signedOut();
    await expectLater(again.bytes(url), throwsA(isA<SocketException>()));
  });

  test('too many: the oldest go', () async {
    await setUpServices();
    final s = locator<PictureService>()..download = (_) async => Uint8List(100);
    PictureService.most = 250;
    addTearDown(() => PictureService.most = 60 * 1024 * 1024);
    for (var i = 0; i < 4; i++) {
      await s.bytes('$url$i');
    }
    await s.tidy();
    expect((await PictureService.folder()).listSync(), hasLength(2));
  });

  test('a file that is no picture is downloaded again the next time', () async {
    await setUpServices();
    var good = false;
    final s = locator<PictureService>()..download = (_) async => good ? png : Uint8List.fromList([1, 2, 3]);
    await s.ready([url], within: const Duration(seconds: 5));
    await pumpEventQueue();
    expect(PaintingBinding.instance.imageCache.containsKey(const OcKeptPicture(url)), isFalse);
    good = true;
    await s.ready([url], within: const Duration(seconds: 5));
    expect(PaintingBinding.instance.imageCache.containsKey(const OcKeptPicture(url)), isTrue);
  });

  Widget face({double size = 52}) => MaterialApp(
        theme: OcTheme.build(OcTheme.fallback.palette, OcTheme.fallback.style),
        home: Center(child: OcAvatar(name: 'Ben Test', photo: url, size: size)),
      );

  testWidgets('ready: the photo is there in the very first frame, in every size; no initials, no fade', (tester) async {
    await tester.runAsync(() async {
      await setUpServices();
      locator<PictureService>().download = (_) async => png;
      await locator<PictureService>().ready([url], within: const Duration(seconds: 5));
    });
    for (final size in [40.0, 52.0, 108.0]) {
      await tester.pumpWidget(face(size: size));
      expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
      expect(find.text('BT'), findsNothing);
    }
  });

  testWidgets('not ready: the initials, never an empty circle; then softly the photo', (tester) async {
    final answer = Completer<Uint8List>();
    await tester.runAsync(() async {
      await setUpServices();
      locator<PictureService>().download = (_) => answer.future;
      await tester.pumpWidget(face());
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(find.text('BT'), findsOneWidget);
    await tester.runAsync(() async {
      answer.complete(png);
      for (var i = 0; i < 1000 && tester.widget<RawImage>(find.byType(RawImage)).image == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }
    });
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('BT'), findsOneWidget, reason: 'half way');
    await tester.pumpAndSettle();
    expect(find.text('BT'), findsNothing);
  });

  group('the splash', () {
    const secrets = {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'};
    late OcDatabase db;

    /// a phone that has its chats already, then is started again
    Future<FakeNavigation> phone(Future<Uint8List> Function(String) download) async {
      db = OcDatabase(NativeDatabase.memory());
      final x = await setUpServices(secrets: secrets, db: db);
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      locator<ChatService>().attach();
      final hello = {...fixture('hello_member.json')};
      hello['profiles'] = {
        ...?(hello['profiles'] as Map<String, Object?>?),
        ben: {'name': 'Ben Test', 'avatarUrl': '/api/media/file/ben.webp'},
      };
      x.live.emit(hello);
      await settled();
      locator<PictureService>().download = download;
      return x.nav;
    }

    test('stays until the pictures of the first chats are ready to draw', () async {
      final order = <String>[];
      final nav = await phone((u) async {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        order.add(u);
        return png;
      });
      final address = locator<ApiService>().fileUrl('/api/media/file/ben.webp');
      expect(locator<ChatService>().homePictures(14), contains(address));
      unawaited(locator<StartService>().start());
      for (var i = 0; i < 200 && nav.log.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(nav.last, 'clear ${Routes.chatListView}');
      expect(order, contains(address));
      expect(PaintingBinding.instance.imageCache.containsKey(OcKeptPicture(address)), isTrue);
    });

    test('a server that never answers holds it no longer than 1.5 s', () async {
      final nav = await phone((_) => Completer<Uint8List>().future);
      final t = Stopwatch()..start();
      unawaited(locator<StartService>().start());
      while (nav.log.isEmpty && t.elapsedMilliseconds < 6000) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(nav.last, 'clear ${Routes.chatListView}');
      expect(t.elapsedMilliseconds, inInclusiveRange(1400, 4000));
    });
  });

  testWidgets('one that can’t be had, and is gone from the screen by then, is no error of the app', (t) async {
    await t.runAsync(setUpServices);
    final late = Completer<Uint8List>();
    var asked = false;
    locator<PictureService>().download = (_) {
      asked = true;
      return late.future;
    };
    await t.runAsync(() async {
      await t.pumpWidget(const Image(image: OcKeptPicture('https://maps.test/3/2/1.png')));
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(asked, isTrue);
      await t.pumpWidget(const SizedBox());
      late.completeError('no internet');
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    expect(t.takeException(), isNull);
  });
}
