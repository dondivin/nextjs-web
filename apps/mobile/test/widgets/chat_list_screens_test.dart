import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_view.dart';
import 'package:talkbie/ui/views/search/search_view.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2';

Future<FakeLive> ready(WidgetTester tester, {String hello = 'hello_member.json', bool signedIn = true}) async {
  late FakeLive live;
  await tester.runAsync(() async {
    final s = await setUpServices(secrets: signedIn ? {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'} : const {});
    live = s.live;
    await locator<ConfigService>().load();
    await locator<SessionService>().restore();
    locator<ChatService>().attach();
  });
  live.emit(fixture(hello));
  live.emit({'type': 'matches', 'matches': [
    {'id': 'aaaaaaaaaaaaaaaaaaaaaaaa', 'sport': 'football', 'league': 'Premier Division', 'home': 'Harbour City', 'away': 'Northgate', 'status': 'live', 'minute': 67, 'hs': 2, 'as': 1},
  ]});
  live.emit({'type': 'peersDelta', 'set': [{'c': 'b', 'by': ben, 'presence': {'room': 'lounge', 'typing': false, 'uid': ben}}], 'del': <String>[]});
  return live;
}

Widget app(Widget home, String palette, OcStyle style) => MediaQuery(
      data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
      child: MaterialApp(theme: OcTheme.build(ocPalettes[palette]!, style), home: home),
    );

void main() {
  testWidgets('chat list and search build in every style, light and night', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await ready(tester);
    for (final palette in [ocDefaultPalette, ocPalettes[ocDefaultPalette]!.nightId!]) {
      for (final style in OcStyle.values) {
        for (final screen in [const ChatListView(), const SearchView()]) {
          await tester.pumpWidget(app(screen, palette, style));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '${screen.runtimeType} $palette ${style.id}');
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('member: rows and online strip; matches are switched off: no match tabs, no match cards', (tester) async {
    await ready(tester);
    await tester.pumpWidget(app(const ChatListView(), ocDefaultPalette, OcStyle.flat));
    await tester.pump();
    String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);
    expect(find.text('TalkBie team'), findsOneWidget);
    expect(find.text(t('chat.lounge')), findsOneWidget);
    expect(find.text('Ben Test'), findsWidgets);   // row + online strip
    expect(find.byType(OcPeopleStrip), findsOneWidget);
    expect(find.text(t('chat.filter.matches')), findsNothing);
    expect(find.text(t('chat.filter.upcoming')), findsNothing);
    expect(find.byType(OcMatchCard), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the bottom menu (WhatsApp\'s way): Chats, Updates, Groups, Calls; matches, watch and radio stay off', (tester) async {
    await ready(tester);
    await tester.pumpWidget(app(const ChatListView(), ocDefaultPalette, OcStyle.flat));
    await tester.pump();
    String t(String k) => locator<ConfigService>().t(k);
    final dock = find.byType(OcDock);
    // (the dock names only the tab you are on; the others are icons)
    expect(find.descendant(of: dock, matching: find.text(t('app.dock.chats'))), findsOneWidget);
    for (final icon in [Icons.donut_large_rounded, Icons.groups_outlined, Icons.call_outlined]) {
      expect(find.descendant(of: dock, matching: find.byIcon(icon)), findsOneWidget, reason: '$icon');
    }
    for (final icon in [Icons.sports_soccer_rounded, Icons.live_tv_outlined, Icons.podcasts_rounded, Icons.settings_outlined]) {
      expect(find.descendant(of: dock, matching: find.byIcon(icon)), findsNothing, reason: '$icon');
    }
    // Groups: start one, then my groups (the channels are in Updates)
    await tester.tap(find.descendant(of: dock, matching: find.byIcon(Icons.groups_outlined)));
    await tester.pump();
    expect(find.descendant(of: dock, matching: find.text(t('app.dock.groups'))), findsOneWidget);
    expect(find.text(t('updates.channels')), findsNothing);
    // Updates: the stories, then the channels
    await tester.tap(find.descendant(of: dock, matching: find.byIcon(Icons.donut_large_rounded)));
    await tester.pump();
    expect(find.text(t('updates.channels')), findsOneWidget);
    // Calls: the history (none here)
    await tester.tap(find.descendant(of: dock, matching: find.byIcon(Icons.call_outlined)));
    await tester.pump();
    expect(find.text(t('home.callsEmptyTitle')), findsOneWidget);
    expect(find.text(t('home.callsEmptyText')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  // (owner, 2026-12-31: no black bar; the chats kept on the phone are simply there)
  testWidgets('offline: the list as always, nothing over it', (tester) async {
    await ready(tester);
    await tester.pumpWidget(app(const ChatListView(), ocDefaultPalette, OcStyle.flat));
    await tester.pump();
    final before = tester.widgetList<Text>(find.byType(Text)).map((x) => x.data).toList();
    locator<ChatService>().fromKept = true;   // as after a start without network
    await tester.pumpWidget(app(const ChatListView(), ocDefaultPalette, OcStyle.flat));
    await tester.pump();
    expect(tester.widgetList<Text>(find.byType(Text)).map((x) => x.data).toList(), before);
    expect(find.byIcon(Icons.wifi_off_rounded), findsNothing);
    expect(locator<ChatService>().rows(OcRoomFilter.all), isNotEmpty);
    await tester.pumpWidget(const SizedBox());
  });
}
