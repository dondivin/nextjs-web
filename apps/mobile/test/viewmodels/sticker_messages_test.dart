import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/conversation/gif_tray.dart';
import 'package:oddsclub/ui/views/emoji_tray/emoji_tray.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2';
String t(String k) => locator<ConfigService>().t(k);

Future<({FakeServer server, FakeLive live})> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  s.server.on('/chat-api/stickers', (_) => {'stickers': [{'id': 'st1', 'url': '/stickers/mine.webp'}]});
  s.server.on('/chat-api/sticker-send', (_) => {'id': '6b1e9c1c968bc6553d7418aa'});
  return (server: s.server, live: s.live);
}

void main() {
  test('C8 the tray: the team\'s stickers, mine; a tap sends one (shown at once), kept in Recent; the list says "Sticker"', () async {
    final x = await member();
    final chat = locator<ChatService>();
    final m = ConversationViewModel(roomId: 'lounge');
    expect(m.canSticker, isTrue);
    await m.toggleStickers();
    expect(m.stickersOpen, isTrue);
    expect(m.teamStickers.map((s) => s.name), ['Goal', 'Scarf']);
    expect(m.myStickers.single.id, 'st1');
    await m.sendSticker('/api/media/file/goal.webp');
    expect(x.server.calls.last.$1, '/chat-api/sticker-send');
    expect(x.server.calls.last.$2, containsPair('url', '/api/media/file/goal.webp'));
    expect(x.server.calls.last.$2, containsPair('room', 'lounge'));
    final sent = chat.messages('lounge').last;
    expect(sent.sticker, '/api/media/file/goal.webp');
    expect(chat.messagePreview(sent), t('chat.sticker'));
    expect(chat.recentStickers.first, '/api/media/file/goal.webp');
    m.dispose();
  });

  testWidgets('a sticker message has no bubble; the tray opens in place of the keyboard', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late FakeLive live;
    await tester.runAsync(() async => live = (await member()).live);
    live.emit({'type': 'msg', 'm': {'id': 'k1', 'by': ben, 'text': '', 'ts': DateTime.now().millisecondsSinceEpoch, 'room': 'lounge', 'reply': null, 'reactions': <String, Object?>{}, 'sticker': '/api/media/file/scarf.webp'}});
    await tester.runAsync(settled);
    for (final style in OcStyle.values) {
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
        child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, style), home: const ConversationView(roomId: 'lounge')),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: style.id);
    }
    expect(find.byType(OcStickerMessage), findsOneWidget);
    await tester.tap(find.byKey(const Key('composer-stickers')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
    expect(find.byKey(const Key('chat-stickers')), findsOneWidget);
    // the emoji come first, then GIFs, then the stickers
    expect(find.byType(EmojiTray), findsOneWidget);
    await tester.tap(find.text(t('gif.label')).last);
    await tester.pump();
    expect(find.byType(GifTray), findsOneWidget);
    await tester.ensureVisible(find.text(t('app.stickers.team')).last);
    await tester.pump();
    await tester.tap(find.text(t('app.stickers.team')).last);
    await tester.pump();
    expect(find.byType(OcStickerTile), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
