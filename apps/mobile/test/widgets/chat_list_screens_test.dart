import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/chat_room.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/chat_list/chat_list_view.dart';
import 'package:oddsclub/ui/views/search/search_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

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

  testWidgets('member: rows, online strip, tabs; the Matches tab shows cards', (tester) async {
    await ready(tester);
    await tester.pumpWidget(app(const ChatListView(), ocDefaultPalette, OcStyle.flat));
    await tester.pump();
    String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);
    expect(find.text('OddsClub team'), findsOneWidget);
    expect(find.text(t('chat.lounge')), findsOneWidget);
    expect(find.text('Ben Test'), findsWidgets);   // row + online strip
    expect(find.byType(OcPeopleStrip), findsOneWidget);
    expect(find.byType(OcMatchCard), findsNothing);
    await tester.tap(find.text(t('chat.filter.matches')).first);
    await tester.pump();
    expect(find.byType(OcMatchCard), findsOneWidget);
    expect(find.text('Harbour City'), findsOneWidget);
    expect(find.text("67'"), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('guest: the guest card; offline: the banner', (tester) async {
    await ready(tester, hello: 'hello_guest.json', signedIn: false);
    await tester.pumpWidget(app(const ChatListView(), ocDefaultPalette, OcStyle.flat));
    await tester.pump();
    String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);
    expect(find.text(t('app.guestTitle')), findsOneWidget);
    expect(find.byType(OcBanner), findsNothing);
    locator<ChatService>().fromKept = true;   // as after a start without network
    await tester.pumpWidget(app(const ChatListView(), ocDefaultPalette, OcStyle.flat));
    await tester.pump();
    expect(find.byType(OcBanner), findsOneWidget);
    expect(locator<ChatService>().rows(OcRoomFilter.all), isNotEmpty);
    await tester.pumpWidget(const SizedBox());
  });
}
