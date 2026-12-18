// Draws real app screens for the Play Store pictures (store/play/make_screenshots.py frames them).
//
//   OUT=/some/folder flutter test test/tool/render_store_test.dart
//
// Without OUT the test is skipped, so it never slows the normal run. The people, messages and matches are made up
// for the pictures; the screens are the real ones, with the real fonts.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_features.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';
import 'package:oddsclub/ui/views/chat_list/chat_list_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/welcome/welcome_view.dart';

import '../helpers/oc_test_services.dart';

const me = '6b1e9be452f3730f6bbe9be4';
const amina = '6b1e9be452f3730f6bbe9bf2';
const jonas = '6b1e9be452f3730f6bbe9bf3';
const lea = '6b1e9be452f3730f6bbe9bf4';
const kevin = '6b1e9be452f3730f6bbe9bf5';
const sam = '6b1e9be452f3730f6bbe9bf6';

final _out = Platform.environment['OUT'];
final _now = DateTime.now().millisecondsSinceEpoch;
int _ago(int minutes) => _now - minutes * 60000;
String _room(String other) => 'pm:${me}_$other';
int _n = 0;
String _id() => '6b1e9c1c968bc6553d74${(1000 + _n++).toRadixString(16).padLeft(4, '0')}';

Map<String, Object?> msg(String by, String room, String text, int minutesAgo, {Map<String, Object?>? reply, Map<String, Object?> reactions = const {}}) =>
    {'id': _id(), 'by': by, 'text': text, 'ts': _ago(minutesAgo), 'room': room, 'reply': reply, 'reactions': reactions};

Map<String, Object?> profile(String name, String a, String b) => {'name': name, 'color': a, 'gradient': 'linear-gradient(135deg, $a, $b)'};

Map<String, Object?> hello() {
  final ra = _room(amina), rj = _room(jonas), rl = _room(lea), rk = _room(kevin);
  final first = msg(me, ra, 'Are you watching the derby tonight?', 52);
  final threadAmina = [
    msg(amina, ra, 'Morning! Did you see the line-ups?', 300),
    msg(me, ra, 'Just did. Harbour City rest two players', 296),
    msg(amina, ra, 'Interesting. Northgate have their full squad', 290),
    msg(me, ra, 'It will be a tight one', 287),
    msg(amina, ra, 'Pizza at mine before the game?', 120),
    msg(me, ra, 'Count me in, I bring the drinks', 110),
    msg(amina, ra, 'Perfect, see you at 7', 100),
    msg(amina, ra, 'Hi Nora! Yes, kick-off is at 8', 48),
    first,
    msg(amina, ra, 'Harbour City are on a roll. I think we take it 2-1', 41),
    msg(me, ra, 'Bold. I say a draw, they always concede late', 38),
    msg(amina, ra, 'Haha, we will see. Join us in the match room!', 12, reply: {'id': first['id'], 'by': me, 'text': first['text']}),
    msg(amina, ra, 'Jonas and Léa are in already', 11),
  ];
  return {
    'type': 'hello', 'conn': 'store-1', 'uid': me, 'staff': false, 'canPost': true, 'canEdit': false,
    'me': {'name': 'Nora Vance', 'email': 'nora@talkbie.test', 'pmPolicy': 'request'},
    'rulesAccepted': true,
    'messages': [
      msg(kevin, 'lounge', 'Anyone up for the late game?', 25),
      msg(lea, 'lounge', 'Count me in, snacks are ready', 19),
    ],
    'myDm': [msg('staff', 'dm:$me', 'Welcome to TalkBie! Ask us anything here.', 240)],
    'perms': {'roleId': '6b1e9be452f3730f6bbe9bdb', 'role': 'Member', 'color': '#3E63DD', 'createGroups': true, 'createChannels': true, 'maxRooms': 5, 'sendPictures': true, 'privateChats': true, 'showBadge': false},
    'pms': [
      for (final u in [amina, jonas, lea, kevin]) {'uid': u, 'status': 'accepted', 'id': _id(), 'at': _ago(3000), 'lastSeen': u == amina ? _now + 60000 : _ago(1)},
    ],
    'pmMsgs': {
      amina: threadAmina,
      jonas: [msg(jonas, rj, 'Sent you the photos from Saturday', 95)],
      lea: [msg(me, rl, 'See you at the stadium!', 180), msg(lea, rl, 'Bringing the flags', 170)],
      kevin: [msg(kevin, rk, 'That last goal though!!!', 1440)],
    },
    'groups': <Object?>[], 'gMsgs': <String, Object?>{}, 'agent': null, 'muted': <String, Object?>{}, 'myReports': <Object?>[], 'receipts': <Object?>[],
    'profiles': {
      me: profile('Nora Vance', '#2F6FE0', '#7CC242'),
      amina: profile('Amina K.', '#E0592F', '#F2B33D'),
      jonas: profile('Jonas B.', '#8E44E0', '#E04F9B'),
      lea: profile('Léa M.', '#1F8A70', '#7CC242'),
      kevin: profile('Kevin N.', '#2F6FE0', '#8E44E0'),
      sam: profile('Sam O.', '#E0A82F', '#E0592F'),
    },
    'peers': <Object?>[],
  };
}

Widget app(Widget home) => RepaintBoundary(
      key: const ValueKey('shot'),
      child: MediaQuery(
        data: const MediaQueryData(size: Size(402, 874), padding: EdgeInsets.only(top: 54, bottom: 26), disableAnimations: true),
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.fromId(ocDefaultStyle)), home: home),
      ),
    );

/// A test draws every text as grey blocks until the fonts are loaded: the app's own (the files in assets/google_fonts,
/// under the names google_fonts asks for) and the icons.
Future<void> loadFonts() async {
  const weights = {'Regular': 'regular', 'Medium': '500', 'SemiBold': '600', 'Bold': '700', 'ExtraBold': '800'};
  for (final file in Directory('assets/google_fonts').listSync().whereType<File>()) {
    final m = RegExp(r'([A-Za-z]+)-([A-Za-z]+)\.ttf$').firstMatch(file.path);
    if (m == null || !weights.containsKey(m.group(2))) continue;
    final loader = FontLoader('${m.group(1)}_${weights[m.group(2)]}')..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    await loader.load();
  }
  // the icons: Flutter's own Material Icons file
  final root = Platform.environment['FLUTTER_ROOT'] ?? File(Platform.resolvedExecutable).parent.parent.parent.parent.path;
  final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
  }
}

Future<void> shoot(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    await GoogleFonts.pendingFonts();
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  await tester.pump(const Duration(milliseconds: 100));
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    File('$_out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes.buffer.asUint8List());
  });
}

void main() {
  testWidgets('store pictures', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.runAsync(loadFonts);
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // 1. the start page (signed out)
    await tester.runAsync(() async {
      await setUpServices();
      OcType.useGoogleFonts = true;   // the tests turn it off; the pictures need the real fonts
      await locator<ConfigService>().load();
    });
    await tester.pumpWidget(app(const WelcomeView()));
    await tester.pump();
    await shoot(tester, 'welcome');

    // signed in, with the made-up chats
    late FakeLive live;
    await tester.runAsync(() async {
      final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Nora Vance'});
      live = s.live;
      s.server.on('/chat-api/history', (_) => {'ok': true, 'list': <Object?>[], 'more': false, 'profiles': <String, Object?>{}});
      OcType.useGoogleFonts = true;
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      locator<ChatService>().attach();
    });
    live.emit(hello());
    live.emit({'type': 'matches', 'matches': [
      {'id': 'aaaaaaaaaaaaaaaaaaaaaaa1', 'sport': 'football', 'league': 'Premier Division', 'home': 'Harbour City', 'away': 'Northgate', 'status': 'live', 'minute': 67, 'hs': 2, 'as': 1},
      {'id': 'aaaaaaaaaaaaaaaaaaaaaaa2', 'sport': 'football', 'league': 'Premier Division', 'home': 'Riverside', 'away': 'Old Town', 'status': 'live', 'minute': 23, 'hs': 0, 'as': 0},
      {'id': 'aaaaaaaaaaaaaaaaaaaaaaa3', 'sport': 'football', 'league': 'Cup', 'home': 'Eastfield', 'away': 'Lakeside', 'status': 'live', 'minute': 81, 'hs': 3, 'as': 2},
      {'id': 'aaaaaaaaaaaaaaaaaaaaaaa4', 'sport': 'football', 'league': 'Premier Division', 'home': 'Westbrook', 'away': 'Stonebridge', 'status': 'upcoming', 'startsAt': DateTime.fromMillisecondsSinceEpoch(_now + 3 * 3600000, isUtc: true).toIso8601String()},
      {'id': 'aaaaaaaaaaaaaaaaaaaaaaa5', 'sport': 'football', 'league': 'Cup', 'home': 'Greenhill', 'away': 'Bayview', 'status': 'upcoming', 'startsAt': DateTime.fromMillisecondsSinceEpoch(_now + 26 * 3600000, isUtc: true).toIso8601String()},
    ]});
    live.emit({'type': 'peersDelta', 'set': [
      for (final u in [amina, jonas, kevin]) {'c': 'c$u', 'by': u, 'presence': {'room': 'lounge', 'typing': false, 'uid': u}},
    ], 'del': <String>[]});
    await tester.pump();

    // 2. the chat list
    await tester.pumpWidget(app(const ChatListView()));
    await tester.pump();
    await shoot(tester, 'chats');

    // 3. a conversation
    await tester.pumpWidget(app(ConversationView(roomId: 'pm:$amina')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));   // the (empty) answer for older messages
    await tester.pump(const Duration(seconds: 1));
    await shoot(tester, 'conversation');

    // 4. Settings (the second tab of the bottom menu)
    await tester.pumpWidget(app(const ChatListView()));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pump(const Duration(milliseconds: 400));
    await shoot(tester, 'settings');

    // 5. live matches: only while the matches are switched on
    if (OcFeatures.matches) {
      await tester.pumpWidget(app(const ChatListView()));
      await tester.pump();
      await tester.tap(find.text(locator<ConfigService>().t('chat.filter.matches')).first);
      await tester.pump();
      await shoot(tester, 'matches');
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));   // let the screens' timers end
    OcType.useGoogleFonts = false;
  }, skip: _out == null);
}
