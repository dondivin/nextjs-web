import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/chat_room.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/menu_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/chat_list/chat_list_view.dart';
import 'package:oddsclub/ui/views/chat_list/chat_list_viewmodel.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2';

Future<({FakeServer server, FakeLive live})> member({List<Object?>? folders}) async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  final hello = fixture('hello_member.json');
  if (folders != null) hello['me'] = {...hello['me'] as Map<String, Object?>, 'folders': folders};
  s.live.emit(hello);
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  // the server keeps whatever list it gets
  s.server.on('/chat-api/chat-folders', (b) => {'folders': b['folders']});
  return (server: s.server, live: s.live);
}

void main() {
  test('from the account: a folder tab after the filters, showing only its chats', () async {
    await member(folders: [{'id': 'away', 'name': 'Away days', 'rooms': ['pm:$ben']}]);
    final m = ChatListViewModel();
    expect(m.tabs.last, 'away');
    m.setFilter('away');
    expect(m.rows.map((r) => r.room.id), ['pm:$ben']);
    expect(m.tabLabel('away'), 'Away days');
    m.setFilter(OcRoomFilter.all);
    expect(m.folder, isNull);
  });

  test('row menu → Move to folder → New folder; then into another; out; rename and delete from the tab', () async {
    final x = await member();
    final chat = locator<ChatService>();
    final menus = locator<MenuService>() as FakeMenus;
    final dialogs = FakeDialogs.of();
    final m = ChatListViewModel();
    final lounge = chat.rows(OcRoomFilter.all).firstWhere((r) => r.room.id == 'lounge');

    menus.next = 'folder';
    dialogs.answers.add('Match days');
    await m.rowActions(lounge);   // (the menu opens "Move to folder", which opens a second menu)
    expect(menus.shown.last.actions.map((a) => a.id), contains('new'));
    expect(chat.folders, isEmpty, reason: 'the second menu was closed');

    menus.next = 'new';
    await m.moveToFolder(lounge.room);
    expect(chat.folders.single.name, 'Match days');
    expect(chat.folderOf('lounge')?.name, 'Match days');
    expect(x.server.calls.last.$1, '/chat-api/chat-folders');

    final id = chat.folders.single.id;
    menus.next = 'out';
    await m.moveToFolder(lounge.room);
    expect(chat.folderOf('lounge'), isNull);
    menus.next = 'f:$id';
    await m.moveToFolder(lounge.room);
    expect(chat.folderOf('lounge')?.id, id);

    menus.next = 'rename';
    dialogs.answers.add('Big games');
    await m.folderActions(id);
    expect(chat.folders.single.name, 'Big games');
    m.setFilter(id);
    menus.next = 'delete';
    dialogs.answers.add(true);
    await m.folderActions(id);
    expect(chat.folders, isEmpty);
    expect(m.selectedTab, OcRoomFilter.all);
  });

  testWidgets('the list with a folder tab builds; a folder with nothing in it says how to fill it', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => member(folders: [{'id': 'fam', 'name': 'Family', 'rooms': <String>[]}]));
    await tester.runAsync(settled);
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
      child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const ChatListView()),
    ));
    await tester.pump();
    await tester.scrollUntilVisible(find.text('Family'), 120, scrollable: find.byType(Scrollable).at(1));
    await tester.tap(find.text('Family'));
    await tester.pump();
    expect(find.text(locator<ConfigService>().t('app.emptyFolder')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
