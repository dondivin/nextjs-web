import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/db/oc_repositories.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/storage_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/views/saved/saved_view.dart';
import 'package:talkbie/ui/views/saved/saved_viewmodel.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2';

Future<FakeServer> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  final now = DateTime.now().millisecondsSinceEpoch;
  s.live.emit({'type': 'msg', 'm': {'id': 's1', 'by': ben, 'text': 'Coach leaves 9:00 sharp', 'ts': now, 'room': 'lounge', 'reply': null, 'reactions': <String, Object?>{}},
    'profiles': {ben: {'name': 'Ben Test', 'color': '#E0592F'}}});
  await settled();
  s.live.emit({'type': 'msg', 'm': {'id': 's2', 'by': ben, 'text': '', 'ts': now + 1, 'room': 'lounge', 'reply': null, 'reactions': <String, Object?>{},
    'image': {'url': '/x.webp', 'w': 1600, 'h': 1200, 'thumb': 'data:image/png;base64,iVBORw0KGgo='}}});
  await settled();
  return s.server;
}

void main() {
  test('Save in the menu keeps a copy on this phone; the Saved page filters it; the bookmark removes it', () async {
    await member();
    final chat = locator<ChatService>();
    final conv = ConversationViewModel(roomId: 'lounge');
    final text = chat.messages('lounge').firstWhere((x) => x.id == 's1'), pic = chat.messages('lounge').firstWhere((x) => x.id == 's2');
    expect(conv.actions(text).map((a) => a.id), contains('save'));
    await conv.act(text, 'save');
    await conv.act(pic, 'save');
    expect(conv.actions(text).map((a) => a.id), contains('unsave'));
    expect(jsonEncode(await SavedRepository().all(chat.uid!)), contains('Coach leaves'));
    expect(locator<StorageService>().read(OcStorageKeys.saved), isNull, reason: 'never in the preferences: they are plain text');

    final m = SavedViewModel();
    expect(m.items.map((x) => x.message.id), ['s2', 's1']);
    expect(m.where(m.items.last), contains(chat.rooms.firstWhere((r) => r.id == 'lounge').title));
    m.pick(SavedFilter.photos);
    expect(m.items.single.message.id, 's2');
    m.pick(SavedFilter.messages);
    expect(m.items.single.message.id, 's1');
    await m.remove(m.items.single);
    expect(chat.isSaved('s1'), isFalse);
    conv.dispose();
  });

  testWidgets('the Saved page builds, empty and full, in every style', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(member);
    Future<void> show(OcStyle style) async {
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
        child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, style), home: const SavedView()),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: style.id);
    }

    await show(OcStyle.values.first);
    final chat = locator<ChatService>();
    await tester.runAsync(() => chat.setSaved('lounge', chat.messages('lounge').firstWhere((x) => x.id == 's1'), true));
    for (final style in OcStyle.values) {
      await show(style);
    }
    expect(find.text('Coach leaves 9:00 sharp'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
