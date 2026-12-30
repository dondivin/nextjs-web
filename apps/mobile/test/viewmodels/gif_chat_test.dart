// GIFs in a chat: picking one in the tray, how it goes and shows, and what can be done with it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/gif.dart';
import 'package:oddsclub/models/oc_error.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/data_service.dart';
import 'package:oddsclub/services/gif_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/sync_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/conversation/gif_tray.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const me = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2', id = '6b1e9c1c968bc6553d7415aa', pm = 'pm:$ben';
const goal = OcGif(url: 'https://static.klipy.com/ii/a/goal.webp', w: 498, h: 280, title: 'Goal');

typedef Phone = ({FakeServer server, FakeLive live, ChatService chat, String Function(String, [Map<String, Object>]) t});

/// [photos]: allowed in private chats (a setting of the team; GIFs follow it)
Future<Phone> phone({bool photos = true}) async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  final config = fixture('config_en.json');
  s.server.on('/chat-api/config', (_) => {...config, 'chat': {...config['chat'] as Map<String, Object?>, 'pmPictures': photos}});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  final chat = locator<ChatService>()..attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  for (final p in ['receipt', 'presence']) {
    s.server.on('/chat-api/$p', (_) => {'ok': true});
  }
  s.server.on('/chat-api/stickers', (_) => {'stickers': <Object?>[]});
  s.server.on('/chat-api/send', (_) => {'id': id});
  return (server: s.server, live: s.live, chat: chat, t: locator<ConfigService>().t);
}

FakeGifs klipy() => locator<GifService>() as FakeGifs;
final _theme = OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first);

void main() {
  List<Map<String, Object?>> sends(Phone x) => [for (final c in x.server.calls) if (c.$1 == '/chat-api/send') c.$2];
  void arrives(Phone x, {Object? gif}) => x.live.emit({
        'type': 'msg',
        'm': {'id': id, 'by': ben, 'text': 'GIF', 'ts': DateTime.now().millisecondsSinceEpoch, 'room': 'pm:${me}_$ben', 'reply': null, 'reactions': <String, Object?>{}, 'up': 1, 'gif': gif ?? goal.toJson()},
      });

  test('a tap sends it: at once in the chat, its address and shape to the server, and the list says "GIF"', () async {
    final x = await phone();
    final m = ConversationViewModel(roomId: pm);
    expect(m.canGif, isTrue);
    await m.sendGif(goal);
    final sent = x.chat.messages(pm).last, body = sends(x).single;
    expect([OcGif.of(sent)!.toJson(), sent.text, x.chat.messagePreview(sent)], [goal.toJson(), 'GIF', x.t('gif.label')]);
    expect([body['gif'], body['text']], [goal.toJson(), 'GIF']);
    m.dispose();
  });

  test('where photos may not be sent there are no GIFs', () async {
    await phone(photos: false);
    final m = ConversationViewModel(roomId: pm);
    expect(m.canGif, isFalse);
    m.dispose();
  });

  test('offline it waits in the send queue, then goes with everything', () async {
    final x = await phone();
    x.server.fail('/chat-api/send', 0, 'offline');
    await x.chat.sendGif(pm, goal);
    await settled();
    expect(await locator<SyncService>().outbox.all(), hasLength(1));
    expect(OcGif.of(x.chat.messages(pm).last), isNotNull);
    x.server.on('/chat-api/send', (_) => {'id': id});
    await locator<SyncService>().run();
    await settled();
    expect(sends(x).last['gif'], goal.toJson());
  });

  test('one that came: no edit, no copy, but sent on, quoted with its picture; a stranger\'s address is only the word', () async {
    final x = await phone();
    arrives(x);
    await settled();
    final m = ConversationViewModel(roomId: pm), got = x.chat.messages(pm).firstWhere((m) => m.id == id);
    final can = {for (final a in m.actions(got)) a.id};
    expect([can.contains('reply'), can.contains('forward'), can.contains('copy'), can.contains('edit')], [true, true, false, false]);
    arrives(x, gif: {...goal.toJson(), 'url': 'https://evil.com/a.webp'});
    await settled();
    expect(OcGif.of(x.chat.messages(pm).firstWhere((m) => m.id == id)), isNull);
    m.dispose();
  });

  test('photos only on tap: a GIF waits for a tap too, mine does not', () async {
    final x = await phone();
    arrives(x);
    await settled();
    await locator<DataService>().setPhotos(OcAutoLoad.never);
    final m = ConversationViewModel(roomId: pm), got = x.chat.messages(pm).firstWhere((m) => m.id == id);
    expect([m.gifLoads(got), m.gifLoads(ApiMessage.fromJson({...got.toJson(), 'by': me}))], [false, true]);
    m.loadPhoto(got);
    expect(m.gifLoads(got), isTrue);
    m.dispose();
  });

  group('the tray', () {
    Future<void> tray(WidgetTester tester, {bool still = true, List<OcGif>? picked, List<bool>? searching}) => tester.pumpWidget(MediaQuery(
          data: MediaQueryData(size: const Size(390, 844), disableAnimations: still),
          child: MaterialApp(theme: _theme, home: Scaffold(body: SizedBox(height: 300, child: GifTray(onPick: (g) => picked?.add(g), onSearching: (on) => searching?.add(on))))),
        ));

    testWidgets('the GIFs of the moment; words are asked once the typing stops; none found is said', (tester) async {
      late Phone x;
      await tester.runAsync(() async => x = await phone());
      final picked = <OcGif>[], searching = <bool>[];
      await tray(tester, picked: picked, searching: searching);
      await tester.pump();
      expect(klipy().asked, ['trending 1']);
      expect([find.text(x.t('gif.search')).evaluate().length, find.text(x.t('gif.by')).evaluate().length], [1, 1], reason: 'KLIPY\'s rules: "Search KLIPY", and its name');
      await tester.tap(find.bySemanticsLabel('Happy dance'));
      expect(picked.single.title, 'Happy dance');
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(searching, [true]);
      for (final w in ['g', 'go', 'goal ']) {
        await tester.enterText(find.byType(TextField), w);
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(klipy().asked, hasLength(1));
      klipy().found = const [];
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(klipy().asked, ['trending 1', '"goal" 1']);
      expect(find.text(x.t('gif.none', {'q': 'goal'})), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(searching.last, isFalse, reason: 'the message box comes back');
      expect(tester.takeException(), isNull);
    });

    testWidgets('refused: said in the tray, and asked again with the button', (tester) async {
      await tester.runAsync(() => phone());
      klipy().error = const OcError(status: 429, message: 'Too many');
      await tray(tester);
      await tester.pump();
      expect(find.text('Too many'), findsOneWidget);
      klipy().error = null;
      await tester.tap(find.byKey(const Key('gif-retry')));
      await tester.pump();
      await tester.pump();
      expect(find.byType(OcGifGrid), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    test('more at the end: added once each, an error keeps what is there and asks again later', () async {
      await phone();
      final m = GifTrayModel((_) {});
      klipy().more = true;
      await m.load();
      klipy().error = const OcError(status: 0, message: 'offline');
      await m.more();
      expect([m.gifs!.length, m.problem], [3, null]);
      klipy()
        ..error = null
        ..found = [goal, const OcGif(url: 'https://static.klipy.com/ii/a/new.webp', w: 200, h: 100)]
        ..more = false;
      await m.more();
      await m.more();
      expect([m.gifs!.length, klipy().asked], [4, ['trending 1', 'trending 2', 'trending 2']]);
      m.dispose();
    });

    test('an answer that comes late does not replace the newer one', () async {
      await phone();
      final m = GifTrayModel((_) {});
      final first = m.load();
      m.query.text = 'goal';
      klipy().found = const [goal];
      final second = m.load();
      await Future.wait([first, second]);
      expect([m.shown, m.gifs!.length], ['goal', 1]);
      m.dispose();
    });

    testWidgets('a GIF appears softly; a tap stops it; with less motion it waits for a tap', (tester) async {
      await tester.runAsync(() => phone());
      Widget view(bool still) => MediaQuery(
            data: MediaQueryData(size: const Size(390, 844), disableAnimations: still),
            child: MaterialApp(theme: _theme, home: Scaffold(body: Center(child: OcGifView(key: ValueKey(still), gif: goal, label: 'GIF', play: 'Play', pause: 'Pause')))),
          );
      await tester.pumpWidget(view(false));
      expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
      await tester.tap(find.byType(OcGifView));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      await tester.pumpWidget(view(true));
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  });

  testWidgets('searching on a small phone with the keyboard up: the tray fits, the message box makes room and comes back', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => phone());
    await tester.pumpWidget(MaterialApp(
      theme: _theme,
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true, textScaler: const TextScaler.linear(1.3)), child: child!),
      home: ConversationView(roomId: pm),
    ));
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-stickers')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
    await tester.tap(find.text(locator<ConfigService>().t('gif.label')).last);
    await tester.pump();
    await tester.pump();
    expect(find.byType(GifTray), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.descendant(of: find.byType(GifTray), matching: find.byType(TextField)));
    tester.view.viewInsets = const FakeViewPadding(bottom: 253);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('composer-stickers')), findsNothing);
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.byKey(const Key('gif-search'))).bottom, lessThan(568 - 253));
    FocusManager.instance.primaryFocus?.unfocus();
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('composer-stickers')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
