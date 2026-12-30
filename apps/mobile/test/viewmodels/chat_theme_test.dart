// The chat themes and the fonts of the old website: the chat alone changes, for all chats or for one; what was picked
// stays; everything can be read; nothing is downloaded.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/start_service.dart';
import 'package:oddsclub/services/theme_service.dart';
import 'package:oddsclub/services/wallpaper_service.dart';
import 'package:oddsclub/ui/common/theme/oc_chat_look.dart';
import 'package:oddsclub/ui/common/theme/oc_chat_themes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_palette.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';
import 'package:oddsclub/ui/views/appearance/appearance_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/wallpaper/wallpaper_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2', pm = 'pm:$ben';

Future<({FakeServer server, FakeNavigation nav, FakeLive live})> signedIn() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  for (final p in ['receipt', 'presence']) {
    s.server.on('/chat-api/$p', (_) => {'ok': true});
  }
  return s;
}

WallpaperService get walls => locator<WallpaperService>();
ThemeService get theme => locator<ThemeService>();

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

void main() {
  test('the website\'s eight themes, and every word on them can be read', () {
    expect([for (final t in OcChatTheme.all) t.id], ['app', 'navy', 'mint', 'forest', 'garden', 'ocean', 'sunset', 'lines', 'azure']);
    for (final t in OcChatTheme.all.skip(1)) {
      final p = t.palette!;
      void reads(String what, Color ink, Iterable<Color> on, [double min = 4.5]) {
        for (final c in on) {
          expect(contrast(ink, c), greaterThanOrEqualTo(min), reason: '${t.id}: $what on $c');
        }
      }

      final pages = [p.ground, p.wash, p.card, p.soft, p.theirBubble], mine = p.myBubble.gradient?.colors ?? [p.myBubble.color!];
      reads('text', p.ink, pages);
      reads('quiet text', p.inkSoft, pages);
      reads('links', p.action, pages);
      reads('a button', p.onAction, [p.action]);
      reads('errors', p.bad, [p.ground, p.card]);
      reads('my message', p.myText, mine);
      reads('its time', p.myMeta, mine);
      reads('read ticks', p.tick!, mine, 3);
    }
  });

  test('a name keeps its owner\'s colour when it can be read, and is made readable when not, on every theme', () {
    const own = [Color(0xFF1E8E6A), Color(0xFF8A35D6), Color(0xFFF5C542), Color(0xFF2455C4), Color(0xFFFFFFFF), Color(0xFF000000)];
    for (final p in [...ocPalettes.values, for (final t in OcChatTheme.all) ?t.palette]) {
      for (final c in own) {
        final x = ocLegible(c, on: p.theirBubble, ink: p.ink);
        expect(contrast(x, p.theirBubble), greaterThanOrEqualTo(4.4), reason: '${p.id} $c');
        if (contrast(c, p.theirBubble) >= 4.6) expect(x, c);
      }
    }
  });

  testWidgets('a theme\'s own wallpaper isn\'t darkened at night; a picked pattern is, when asked', (tester) async {
    Future<int> shades(OcChatLook look) async {
      await tester.pumpWidget(MaterialApp(theme: theme.theme, home: OcChatSkin(look: look, child: const OcWallpaperView(night: true, child: SizedBox()))));
      return tester.widgetList<ColoredBox>(find.descendant(of: find.byType(OcWallpaperView), matching: find.byType(ColoredBox))).where((b) => b.color.r == 0 && b.color.a > 0 && b.color.a < 1).length;
    }

    await tester.runAsync(() async {
      await setUpServices();
      await theme.toggleNight();
    });
    expect(theme.palette.dark, isTrue);
    expect(await shades(const OcChatLook(theme: 'forest')), 0);
    expect(await shades(const OcChatLook(theme: 'forest', wall: OcWall.pattern(OcWallpaper.dots))), 1);
    expect(await shades(const OcChatLook(wall: OcWall.pattern(OcWallpaper.doodle))), 1);
  });

  test('every font is in the app, with a name and a hint in the texts', () async {
    await setUpServices();
    await locator<ConfigService>().load();
    final pubspec = File('pubspec.yaml').readAsStringSync(), t = locator<ConfigService>().t;
    for (final f in OcChatFont.values) {
      if (f.family case final family?) {
        final at = pubspec.indexOf('- family: $family\n');
        expect(at, greaterThan(0), reason: family);
        final file = RegExp(r'asset: (\S+)').firstMatch(pubspec.substring(at))!.group(1)!;
        expect(File(file).existsSync(), isTrue, reason: file);
        expect(f.on(OcType.message).fontFamily, family);
      }
      final hint = f.index < 4 ? 'app.font.${f.name}Hint' : 'fonts.desc.${f.name}';
      expect(t(hint), isNot(hint));
    }
    expect(OcChatFont.inter.on(OcType.message).fontWeight, FontWeight.w400);
    expect(OcChatFont.inter.on(OcType.name).fontWeight, FontWeight.w700);
    expect([for (final x in OcChatTheme.all) if (t('app.chatTheme.${x.id}') == 'app.chatTheme.${x.id}') x.id], isEmpty);
    // (all under the same free licence, which asks to come with them)
    expect(File('assets/google_fonts/OFL.txt').readAsStringSync(), allOf(contains('Merriweather'), contains('SIL OPEN FONT LICENSE')));
  });

  test('kept, read back; a phone from before the themes looks as it did', () {
    const look = OcChatLook(theme: 'garden', bubble: OcBubbleShape.leaf, wall: OcWall.own, font: OcChatFont.playfair);
    expect(OcChatLook.fromJson(look.toJson()), look);
    expect(OcChatLook.fromJson(const OcChatLook(theme: 'mint').toJson()), const OcChatLook(theme: 'mint'));
    expect(OcChatLook.fromJson({'b': 'rounded', 's': 1, 'w': 'plain', 'd': true, 'f': 'club'}), const OcChatLook());
    expect((const OcChatLook().shape, const OcChatLook().paper), (OcBubbleShape.rounded, OcWall.plain));
    expect(OcChatLook.fromJson({'t': 'gone'}).theme, 'app');
  });

  test('a theme brings its bubbles and its wallpaper, unless others were picked; one chat can have its own', () async {
    await signedIn();
    await walls.setTheme('garden');
    expect([walls.look(pm).shape, walls.of(pm)], [OcBubbleShape.curl, const OcWall.pattern(OcWallpaper.doodle)]);
    const photoLike = OcWall.colour(0xFF243244);
    await walls.set(photoLike);
    await theme.setLook(theme.look.copyWith(bubble: () => OcBubbleShape.leaf));
    await walls.setTheme('ocean');
    expect([walls.all, theme.look.shape], [photoLike, OcBubbleShape.leaf], reason: 'trying a theme loses nothing');

    // one chat: its theme with its own wallpaper, not the picture of all the others
    await walls.setTheme('mint', room: pm);
    expect([walls.look(pm).theme, walls.of(pm), walls.look('lounge').theme, walls.of('lounge')], ['mint', const OcWall.pattern(OcWallpaper.doodle), 'ocean', photoLike]);
    await walls.set(const OcWall.colour(0xFF3D1F2C), room: pm);
    await walls.setTheme('forest', room: pm);
    final again = WallpaperService();
    await again.init();
    await again.load();
    expect([again.look(pm).theme, again.of(pm)], ['forest', const OcWall.colour(0xFF3D1F2C)]);
    await walls.unset(pm);
    expect([walls.hasOwn(pm), walls.look(pm)], [false, theme.look]);

    // the chat's own ones go with the account, the look of all chats stays with the phone
    await walls.setTheme('mint', room: pm);
    await locator<StartService>().signedOut();
    expect([walls.hasOwn(pm), walls.look(pm).theme], [false, 'ocean']);
  });

  testWidgets('picked on the page of one chat; like the others again', (tester) async {
    await tester.runAsync(signedIn);
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: theme.theme, home: const WallpaperView(room: pm)));
    await tester.pumpAndSettle();
    Future<void> tap(String key) async {
      await tester.runAsync(() async {
        await tester.tap(find.byKey(Key(key)));
        await Future<void>.delayed(const Duration(milliseconds: 60));
      });
      await tester.pumpAndSettle();
    }

    final before = theme.theme;
    await tap('chat-theme-forest');
    expect([walls.look(pm).theme, theme.look.theme, theme.theme.colorScheme == before.colorScheme], ['forest', 'app', true]);
    final preview = tester.element(find.descendant(of: find.byKey(const Key('wall-preview')), matching: find.byType(OcBubble)).first);
    expect(preview.oc.id, 'chat-forest');
    expect(find.byKey(const Key('wall-doodle')), findsNothing, reason: 'it is the theme\'s own: not offered twice');
    await tap('wall-same');
    expect(walls.hasOwn(pm), isFalse);
  });

  /// what the server sends when the team made Navy a light, orange theme (apps/api/src/chat/theme.ts)
  const team = <String, Object?>{'dark': false, '--g': '#FFF8F0', '--w': '#FFE9D6', '--c': '#FFFFFF', '--c2': '#F3EAE0', '--i': '#2A1A10', '--i2': '#6A5648', '--a': '#A33B00', '--oa': '#FFFFFF', '--ln': '#D6E6FF1F', '--off': '#BFBAB7', '--bad': '#B00020', '--ok': '#A33B00', '--mb': '#A33B00', '--mt': '#FFFFFF', '--mm': '#DCE8FB', '--tb': '#FFFFFF', '--dk': '#FFFFFFE0', '--tk': '#8CF7BA', 'bubble': 'curl', 'wallpaper': 'doodle'};

  test('Navy as the server sends it by default is the design\'s own; a broken answer changes nothing', () async {
    await signedIn();
    final sent = OcChatTheme.fromServer(locator<ConfigService>().config!.theme)!, own = ocChatThemes['navy']!;
    List<Object?> all(OcPalette p) => [p.dark, p.ground, p.wash, p.card, p.soft, p.ink, p.inkSoft, p.action, p.onAction, p.line, p.off, p.bad, p.ok, p.myBubble.color, p.myText, p.myMeta, p.theirBubble, p.dock, p.tick];
    expect(all(sent.palette!), all(own.palette!));
    expect([sent.bubble, sent.wallpaper], [own.bubble, own.wallpaper]);
    for (final bad in <Map<String, Object?>>[{}, {'--c-accent': '#7CC242', '--fs-msg': 14.5}, {...team, '--i': 'red'}, {...team}..remove('--mb')]) {
      expect(OcChatTheme.fromServer(bad), isNull);
    }
    expect(OcChatTheme.fromServer({...team, 'bubble': 'star'})!.bubble, OcBubbleShape.rounded);
  });

  testWidgets('the team changes Navy: an open chat turns when the app is back on screen; the other themes stay', (tester) async {
    late FakeServer server;
    await tester.runAsync(() async => server = (await signedIn()).server);
    await tester.runAsync(() => walls.setTheme('navy', room: pm));
    await tester.pumpWidget(MaterialApp(theme: theme.theme, home: const ConversationView(roomId: pm)));
    await tester.pump(const Duration(seconds: 1));
    OcPalette now() => tester.element(find.byType(OcComposer)).oc;
    expect([now().dark, now().ground], [true, ocChatThemes['navy']!.palette!.ground]);

    var asked = 0;
    server.on('/chat-api/config', (_) {
      asked++;
      return {...fixture('config_en.json'), 'theme': team};
    });
    Future<void> back() async {
      await tester.runAsync(() async {
        locator<ChatService>().didChangeAppLifecycleState(AppLifecycleState.resumed);
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pump(const Duration(milliseconds: 300));
    }

    await back();
    expect(asked, 0, reason: 'it was read a moment ago');
    ConfigService.refreshAfter = Duration.zero;
    addTearDown(() => ConfigService.refreshAfter = const Duration(minutes: 15));
    await back();
    expect(asked, 1);
    expect([now().dark, now().ground, now().action], [false, const Color(0xFFFFF8F0), const Color(0xFFA33B00)]);
    expect([walls.look(pm).shape, walls.of(pm)], [OcBubbleShape.curl, const OcWall.pattern(OcWallpaper.doodle)]);
    expect(OcChatTheme.of('forest').palette, same(ocChatThemes['forest']!.palette));
    // no connection: what is here stays
    server.on('/chat-api/config', (_) => throw const SocketException('offline'));
    await back();
    expect(now().dark, isFalse);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  Future<OcPalette> open(WidgetTester tester, String id, {String room = pm}) async {
    await tester.pumpWidget(MaterialApp(theme: theme.theme, home: ConversationView(roomId: room)));
    await tester.pump(const Duration(seconds: 1));
    return tester.element(find.byType(OcComposer)).oc;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('the whole chat takes the colours: messages, header, writing, the menu, the clock on top', (tester) async {
    await tester.runAsync(signedIn);
    await tester.runAsync(() => walls.setTheme('forest', room: pm));
    expect((await open(tester, pm)).id, 'chat-forest');
    expect(tester.element(find.byKey(const Key('conversation-header'))).oc.id, 'chat-forest');
    final bars = tester.widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(find.byWidgetPredicate((w) => w is AnnotatedRegion<SystemUiOverlayStyle>));
    expect(bars.single.value.statusBarIconBrightness, Brightness.light);
    await tester.longPress(find.byType(OcBubble).last);
    await tester.pump(const Duration(milliseconds: 500));
    for (final e in find.byType(OcBubble).evaluate()) {
      expect(e.oc.id, 'chat-forest', reason: 'also the one lifted in the menu');
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    // another chat keeps the app's
    expect((await open(tester, 'lounge', room: 'lounge')).id, theme.palette.id);
    await close(tester);
  });

  testWidgets('a chat that changes keeps its theme object: its messages aren\'t all drawn again', (tester) async {
    await tester.runAsync(signedIn);
    await tester.runAsync(() => walls.setTheme('navy', room: pm));
    await open(tester, pm);
    final before = Theme.of(tester.element(find.byType(OcComposer)));
    locator<ChatService>().notifyListeners();
    await tester.pump();
    expect(identical(Theme.of(tester.element(find.byType(OcComposer))), before), isTrue);
    await close(tester);
  });

  testWidgets('lines: everybody on the same side, with a name, me too', (tester) async {
    await tester.runAsync(signedIn);
    await tester.runAsync(() => walls.setTheme('lines', room: pm));
    await open(tester, pm);
    final bubbles = tester.widgetList<OcBubble>(find.byType(OcBubble)).toList();
    expect({for (final b in bubbles) b.mine}, {true, false}, reason: 'the test chat has both');
    for (final b in bubbles) {
      if (b.first) expect(b.author, isNotNull);
      if (b.mine && b.first) expect(b.author, locator<ConfigService>().t('chat.you'));
    }
    final lefts = {for (final e in find.byType(OcBubble).evaluate()) (e.renderObject! as RenderBox).localToGlobal(Offset.zero).dx.round()};
    expect(lefts.length, 1);
    await close(tester);
  });

  testWidgets('every theme × style draws the chat, its page and the steps of Appearance', (tester) async {
    await tester.runAsync(signedIn);
    for (final t in OcChatTheme.all) {
      await tester.runAsync(() => walls.setTheme(t.id));
      for (final style in t.id == 'lines' || t.id == 'garden' ? OcStyle.values : [OcStyle.flat, OcStyle.glass]) {
        for (final page in <Widget>[const ConversationView(roomId: pm), const WallpaperView(room: pm), const AppearanceView(step: 2), const AppearanceView(step: 3), const AppearanceView(step: 4)]) {
          await tester.pumpWidget(MediaQuery(
            data: const MediaQueryData(size: Size(360, 780), disableAnimations: true),
            child: MaterialApp(theme: OcTheme.build(theme.palette, style, look: theme.look), home: page),
          ));
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull, reason: '${t.id} ${style.id} ${page.runtimeType}');
        }
      }
    }
    await close(tester);
  });
}
