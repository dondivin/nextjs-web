import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/space.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/data_service.dart';
import 'package:talkbie/services/menu_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/storage_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/data_storage/data_storage_view.dart';
import 'package:talkbie/ui/views/data_storage/data_storage_viewmodel.dart';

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
  test('J11 the size and Clear; what downloads by itself is chosen for photos, videos and documents', () async {
    await member();
    final m = DataStorageViewModel();
    await m.load();
    expect((m.size, m.tempSize), ('5.0 MB', '5.0 MB'));
    await m.clear();
    expect(m.tempSize, '0 B');
    expect(m.space!.bytes, m.space!.text, reason: 'the messages stay');

    (locator<MenuService>() as FakeMenus).next = 'wifi';
    await m.pick(OcFileKind.photo);
    expect(locator<DataService>().autoOf(OcFileKind.photo), OcAutoLoad.wifi);
    expect(locator<StorageService>().read(OcStorageKeys.autoPhotos), 'wifi');

    // (who chose nothing: as WhatsApp does it)
    expect([for (final k in OcFileKind.values) locator<DataService>().autoOf(k)], [OcAutoLoad.wifi, OcAutoLoad.wifi, OcAutoLoad.wifi, OcAutoLoad.always]);
    (locator<MenuService>() as FakeMenus).next = 'always';
    await m.pick(OcFileKind.video);
    expect([for (final k in OcFileKind.values) DataService().autoOf(k).name], ['wifi', 'always', 'wifi', 'always'], reason: 'kept on the phone');
    locator<DataService>().onWifi = false;
    expect([for (final k in OcFileKind.values) locator<DataService>().loads(k)], [false, true, false, true]);
    m.dispose();
  });

  test('Clear empties the temporary folder (the files of chats are not in it)', () async {
    await member();
    final tmp = Directory.systemTemp.createTempSync('oc-tmp');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger..setMockMethodCallHandler(channel, (_) async => tmp.path);
    addTearDown(() => m.setMockMethodCallHandler(channel, null));
    File file(String path) => File('${tmp.path}/$path')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(10, 1));
    for (final f in ['oc-faces/a', 'voice-1.m4a', 'picked/a/b.jpg']) {
      file(f);
    }
    final data = DataService();
    expect(await data.cacheSize(), 30);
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
