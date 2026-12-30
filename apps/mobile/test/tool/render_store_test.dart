// Draws real app screens for the pictures of Google Play and the App Store (store/make_screenshots.py frames them).
//
//   OUT=/some/folder flutter test test/tool/render_store_test.dart
//
// Without OUT the test is skipped, so it never slows the normal run. The people and messages are made up for the pictures;
// the screens are the real ones, with the real fonts. No emoji (tests have no font for them), no football, no betting.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/call_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/call_engine.dart';
import 'package:talkbie/services/group_call_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/story_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_view.dart';
import 'package:talkbie/ui/views/conversation/conversation_view.dart';
import 'package:talkbie/ui/views/group_call/group_call_view.dart';
import 'package:talkbie/ui/views/wallpaper/wallpaper_view.dart';
import 'package:talkbie/ui/views/welcome/welcome_view.dart';

import '../helpers/oc_test_services.dart';
import '../services/group_calls_test.dart' show FakeGroupEngine;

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

Map<String, Object?> msg(String by, String room, String text, int minutesAgo, {Map<String, Object?>? reply, Map<String, Object?>? poll}) =>
    {'id': _id(), 'by': by, 'text': text, 'ts': _ago(minutesAgo), 'room': room, 'reply': reply, 'reactions': const <String, Object?>{}, 'poll': ?poll};

Map<String, Object?> profile(String name, String a, String b) => {'name': name, 'color': a, 'gradient': 'linear-gradient(135deg, $a, $b)'};

const hikers = '6c1e9be452f3730f6bbe9d01', family = '6c1e9be452f3730f6bbe9d02', kitchen = '6c1e9be452f3730f6bbe9d03';
Map<String, Object?> group(String id, String name, int members, String a, String b, {String kind = 'group'}) => {
      'id': id, 'name': name, 'description': '', 'rules': '', 'kind': kind, 'join': 'open', 'gradient': 'linear-gradient(135deg, $a, $b)', 'photo': null, 'members': members, 'status': 'member', //
      'canRead': true, 'canPost': kind == 'group', 'isAdmin': false, 'isOwner': false, 'owned': true, 'media': {'view': 'members', 'save': true}, 'vis': 'public', 'preview': true, 'forward': true, //
      'questions': <Object?>[], 'answered': true,
    };

Map<String, Object?> hello() {
  final ra = _room(amina), rj = _room(jonas), rl = _room(lea), rk = _room(kevin);
  const rh = 'g:$hikers', rf = 'g:$family', rc = 'g:$kitchen';
  final ask = msg(me, ra, 'Shall I bring the tent or do you have one?', 38);
  return {
    'type': 'hello', 'conn': 'store-1', 'uid': me, 'staff': false, 'canPost': true, 'canEdit': false,
    'me': {'name': 'Nora Vance', 'email': 'nora@talkbie.test', 'pmPolicy': 'request'},
    'rulesAccepted': true,
    'messages': [
      msg(kevin, 'lounge', 'Good morning everyone!', 325),
      msg(sam, 'lounge', 'Hello from the lake', 319),
    ],
    'myDm': [msg('staff', 'dm:$me', 'Welcome to TalkBie! Ask us anything here.', 1500)],
    'perms': {'roleId': '6b1e9be452f3730f6bbe9bdb', 'role': 'Member', 'color': '#3E63DD', 'createGroups': true, 'createChannels': true, 'maxRooms': 5, 'sendPictures': true, 'privateChats': true, 'showBadge': false},
    'pms': [
      for (final u in [amina, jonas, lea, kevin]) {'uid': u, 'status': 'accepted', 'id': _id(), 'at': _ago(3000), 'lastSeen': u == amina ? _now + 60000 : _ago(1)},
    ],
    'pmMsgs': {
      amina: [
        msg(amina, ra, 'Morning! Did you sleep well?', 66),
        msg(me, ra, 'Like a stone. Is the weekend still on?', 63),
        msg(amina, ra, 'Of course! We leave on Saturday at 8', 60),
        msg(amina, ra, 'Jonas drives, there is one seat left for you', 59),
        msg(me, ra, 'Perfect, I will be ready', 52),
        msg(me, ra, 'What should I cook for the road?', 51),
        msg(amina, ra, 'Your lemon cake, please. Everybody asked!', 44),
        ask,
        msg(amina, ra, 'Bring yours, ours is for two people only', 31, reply: {'id': ask['id'], 'by': me, 'text': ask['text']}),
        msg(me, ra, 'Done. Tent and cake', 24),
        msg(amina, ra, 'You are the best. See you on Saturday!', 12),
      ],
      jonas: [msg(jonas, rj, 'I sent you the photos from Saturday', 95)],
      lea: [msg(lea, rl, 'The library closes at 6 today', 178), msg(me, rl, 'Thank you, I will hurry!', 170)],
      kevin: [msg(kevin, rk, 'Happy birthday, Nora!', 1440), msg(me, rk, 'Thank you Kevin!', 1430)],
    },
    'groups': [
      group(hikers, 'Weekend Hikers', 24, '#1F8A70', '#7CC242'),
      group(family, 'Family', 7, '#E0592F', '#F2B33D'),
      group(kitchen, 'Easy Kitchen', 310, '#8E44E0', '#E04F9B', kind: 'channel'),
    ],
    'gMsgs': {
      hikers: [
        msg(lea, rh, 'The weather looks great for Sunday', 48),
        msg(me, rh, 'Then let us go early', 46),
        msg(jonas, rh, 'Which trail do we take?', 40, poll: {
          'options': ['Lake loop, 8 km', 'Forest path, 12 km', 'Old mill, 5 km'],
          'votes': {lea: '0', kevin: '0', amina: '0', me: '0', sam: '1', jonas: '1'},
        }),
        msg(amina, rh, 'The lake! We can swim after', 33),
        msg(kevin, rh, 'I bring sandwiches for everyone', 28),
        msg(me, rh, 'And I bring the coffee', 21),
        msg(lea, rh, 'We meet at the bridge at 9', 9),
      ],
      family: [msg(sam, rf, 'Dinner at ours on Friday?', 130), msg(me, rf, 'Yes! We bring dessert', 122)],
      kitchen: [msg(sam, rc, 'New: a tomato soup in 20 minutes', 210)],
    },
    'agent': null, 'muted': <String, Object?>{}, 'myReports': <Object?>[], 'receipts': <Object?>[],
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

Map<String, Object?> _stories() {
  Map<String, Object?> one(String id, String text, bool seen) => {
        'id': id, 'kind': 'text', 'url': null, 'thumb': null, 'text': text, 'gradient': 'linear-gradient(135deg, #3e63dd, #8e4ec6)', 'duration': null, //
        'at': _ago(40), 'expiresAt': _now + 3600000 * 20, 'replies': true, 'seen': seen, 'reaction': null, 'views': 0,
      };
  return {
    'feed': [
      for (final (i, u) in [amina, jonas, lea, kevin].indexed) {'uid': u, 'items': [one('s$i', 'Good morning', i == 3)], 'unseen': i != 3, 'last': 9 - i},
    ],
    'profiles': <String, Object?>{},
  };
}

/// Nobody's camera is on: the tiles show the people's pictures.
class _Quiet extends FakeGroupEngine {
  @override
  Widget? view(String uid) => null;
  @override
  Widget? localView() => null;
}

/// a phone, or a tablet (`ipad-` before the names)
typedef _Device = ({String mark, Size size, EdgeInsets edges, double ratio});
const _phone = (mark: '', size: Size(402, 874), edges: EdgeInsets.only(top: 54, bottom: 26), ratio: 3.0);
const _tablet = (mark: 'ipad-', size: Size(820, 1093), edges: EdgeInsets.only(top: 30, bottom: 20), ratio: 2.5);
_Device _on = _phone;

Widget app(Widget home) => RepaintBoundary(
      key: const ValueKey('shot'),
      child: MediaQuery(
        data: MediaQueryData(size: _on.size, padding: _on.edges, disableAnimations: true),
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.fromId(ocDefaultStyle)), home: home),
      ),
    );

/// A test draws every text as grey blocks until the fonts are loaded: the app's own (the files in assets/google_fonts,
/// under the names of pubspec.yaml) and the icons.
Future<void> loadFonts() async {
  for (final (family, file) in [('Sofia Sans', 'SofiaSans-'), ('Sofia Sans Extra Condensed', 'SofiaSansExtraCondensed-'), ('IBM Plex Sans', 'IBMPlexSans-')]) {
    final loader = FontLoader(family);
    for (final f in Directory('assets/google_fonts').listSync().whereType<File>().where((f) => f.path.split('/').last.startsWith(file))) {
      loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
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
    final image = await boundary.toImage(pixelRatio: _on.ratio);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    File('$_out/${_on.mark}$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes.buffer.asUint8List());
  });
}

void main() {
  for (final device in <_Device>[_phone, _tablet]) {
    testWidgets('store pictures ${device.mark}', (tester) async {
      _on = device;
      GoogleFonts.config.allowRuntimeFetching = false;
      await tester.runAsync(loadFonts);
      tester.view.physicalSize = device.size * device.ratio;
      tester.view.devicePixelRatio = device.ratio;
      addTearDown(tester.view.reset);

      // 1. the start page (signed out)
      await tester.runAsync(() async {
        await setUpServices();
        await locator<ConfigService>().load();
      });
      await tester.pumpWidget(app(const WelcomeView()));
      await tester.pump();
      await shoot(tester, 'welcome');

      // signed in, with the made-up chats
      late FakeLive live;
      late GroupCallService calls;
      final engines = <_Quiet>[];
      await tester.runAsync(() async {
        final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Nora Vance'});
        live = s.live;
        Map<String, Object?> person(String uid, {bool mic = true}) => {'uid': uid, 'sid': 's-$uid', 'cam': false, 'mic': mic};
        final call = {
          'id': '7c1e9be452f3730f6bbe9e00', 'room': 'g:$family', 'kind': 'voice', 'by': sam, 'at': _ago(3), 'status': 'live', 'since': _ago(3), //
          'people': [person(sam), person(amina), person(jonas, mic: false), person(lea), person(me)],
        };
        s.server
          ..on('/chat-api/history', (_) => {'ok': true, 'list': <Object?>[], 'more': false, 'profiles': <String, Object?>{}})
          ..on('/chat-api/stories', (_) => _stories())
          ..on('/chat-api/calls', (_) => {'calls': <Object?>[], 'groups': <Object?>[], 'more': false, 'profiles': <String, Object?>{}})
          ..on('/chat-api/gcall-start', (_) => {'call': call, 'sid': 's-$me', 'iceServers': <Object?>[], 'profiles': <String, Object?>{}})
          ..on('/chat-api/gcall-join', (_) => {'call': call, 'sid': 's-$me', 'iceServers': <Object?>[], 'profiles': <String, Object?>{}});
        for (final p in ['receipt', 'presence', 'gcall-leave', 'gcall-signal', 'gcall-beat']) {
          s.server.on('/chat-api/$p', (_) => {'ok': true, 'sent': true, 'gone': false});
        }
        await locator<ConfigService>().load();
        await locator<SessionService>().restore();
        locator.unregister<GroupCallService>();
        calls = GroupCallService(engine: () {
          engines.add(_Quiet());
          return engines.last;
        });
        locator.registerSingleton<GroupCallService>(calls);
        locator<ChatService>().attach();
        locator<CallService>().attach();
        live.emit(hello());
        live.emit({'type': 'peersDelta', 'set': [
          for (final u in [amina, jonas, kevin]) {'c': 'c$u', 'by': u, 'presence': {'room': 'lounge', 'typing': false, 'uid': u}},
        ], 'del': <String>[]});
        await settled();
        // (read, but for two of them)
        for (final r in locator<ChatService>().rooms) {
          if (r.id != 'g:$hikers' && r.id != 'pm:$jonas') await locator<ChatService>().markSeen(r.id);
        }
        await settled();
        await locator<StoryService>().refresh();
      });

      Future<void> draw(String name, Widget home, [Future<void> Function()? then]) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(app(home));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
        await tester.pump(const Duration(seconds: 1));
        await then?.call();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        await shoot(tester, name);
      }

      await draw('chats', const ChatListView());
      await draw('conversation', const ConversationView(roomId: 'pm:$amina'));
      await draw('group', const ConversationView(roomId: 'g:$hikers'));
      await draw('stories', const ChatListView(), () async => tester.tap(find.byIcon(Icons.donut_large_rounded)));
      await draw('themes', const WallpaperView());

      await tester.runAsync(() async {
        await calls.start('g:$family', video: false);
        for (final u in [sam, amina, jonas, lea]) {
          engines.single.onLink?.call(u, OcCallLink.connected);
        }
      });
      await draw('call', const GroupCallView());

      await tester.runAsync(() async => calls.reset());
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));   // let the screens' timers end
    }, skip: _out == null);
  }
}
