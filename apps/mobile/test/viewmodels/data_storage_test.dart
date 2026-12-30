import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/data_service.dart';
import 'package:oddsclub/services/menu_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/storage_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/data_storage/data_storage_view.dart';
import 'package:oddsclub/ui/views/data_storage/data_storage_viewmodel.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2';

Future<FakeLive> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  return s.live;
}

void main() {
  test('J11 the size and Clear; photos "Wi-Fi only" wait for a tap on mobile data', () async {
    final live = await member();
    final m = DataStorageViewModel();
    await m.load();
    expect((m.size, m.tempSize), ('5.0 MB', '5.0 MB'));
    await m.clear();
    expect(m.tempSize, '0 B');
    expect(m.space!.bytes, m.space!.text, reason: 'the messages stay');

    (locator<MenuService>() as FakeMenus).next = 'wifi';
    await m.pickPhotos();
    expect(locator<DataService>().photos, OcAutoLoad.wifi);
    expect(locator<StorageService>().read(OcStorageKeys.autoPhotos), 'wifi');

    live.emit({'type': 'msg', 'm': {'id': 'p9', 'by': ben, 'text': '', 'ts': DateTime.now().millisecondsSinceEpoch, 'room': 'lounge', 'reply': null, 'reactions': <String, Object?>{},
      'image': {'url': '/x.webp', 'w': 1600, 'h': 1200, 'thumb': 'data:image/png;base64,iVBORw0KGgo='}}});
    await settled();
    final c = ConversationViewModel(roomId: 'lounge');
    final pic = locator<ChatService>().messages('lounge').firstWhere((x) => x.id == 'p9');
    locator<DataService>().onWifi = false;
    expect(c.photoLoads(pic), isFalse);
    c.loadPhoto(pic);
    expect(c.photoLoads(pic), isTrue);
    locator<DataService>().onWifi = true;
    expect(ConversationViewModel(roomId: 'lounge').photoLoads(pic), isTrue);
    c.dispose();
  });

  test('Clear empties the temporary folder but for the files that belong to a chat', () async {
    await member();
    final tmp = Directory.systemTemp.createTempSync('oc-tmp');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger..setMockMethodCallHandler(channel, (_) async => tmp.path);
    addTearDown(() => m.setMockMethodCallHandler(channel, null));
    File file(String path) => File('${tmp.path}/$path')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(10, 1));
    final keep = file('oc-open/m1-video.mp4'), all = [file('oc-open/m2-x.pdf'), file('voice-1.m4a'), file('picked/a/b.jpg')];
    final data = DataService();
    expect(await data.cacheSize(), 40);
    expect(await data.cacheSize(except: {keep.path}), 30);
    await data.clearCache(keep: {keep.path});
    expect((keep.existsSync(), all.any((f) => f.existsSync())), (true, false));
    await data.clearCache();
    expect(tmp.listSync(), isEmpty);
  });

  testWidgets('Data and storage builds in every style', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(member);
    for (final style in OcStyle.values) {
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
        child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, style), home: const DataStorageView()),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: style.id);
    }
    expect(tester.widget<Text>(find.byKey(const Key('data-size'))).data, '5.0 MB');
    await tester.pumpWidget(const SizedBox());
  });
}
