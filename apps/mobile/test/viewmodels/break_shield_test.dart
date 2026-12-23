import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/chat_room.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/break_service.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/start_service.dart';
import 'package:oddsclub/services/storage_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/chat_list/chat_list_view.dart';
import 'package:oddsclub/ui/views/chat_list/chat_list_viewmodel.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/take_break/take_break_view.dart';
import 'package:oddsclub/ui/views/take_break/take_break_viewmodel.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4';
const ben = '6b1e9be452f3730f6bbe9bf2';
String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);

Future<({FakeServer server, FakeNavigation nav, FakeLive live})> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  return s;
}

int _n = 0;
ApiMessage msg(String text, {String by = ben, Map<String, Object?>? ev}) => ApiMessage.fromJson({
      'id': 'm${_n++}', 'by': by, 'text': text, 'ts': 1797168160149 + _n, 'room': 'lounge', 'reply': null, 'reactions': <String, Object?>{}, 'ev': ?ev,
    });

Future<void> say(FakeLive live, ApiMessage m) async {
  live.emit({'type': 'msg', 'm': m.toJson(), 'profiles': {ben: {'name': 'Ben Test', 'color': '#E0592F'}}});
  await settled();
}

void main() {
  tearDown(() => BreakService.now = DateTime.now);

  group('I7 take a break', () {
    test('how long: "Tonight" lasts until 08:00 (today before 8, else tomorrow)', () {
      expect(BreakService.end(OcBreakLength.tonight, DateTime(2026, 12, 14, 22, 15)), DateTime(2026, 12, 15, 8));
      expect(BreakService.end(OcBreakLength.tonight, DateTime(2026, 12, 14, 1, 30)), DateTime(2026, 12, 14, 8));
      expect(BreakService.end(OcBreakLength.hour, DateTime(2026, 12, 14, 22)), DateTime(2026, 12, 14, 23));
      expect(BreakService.end(OcBreakLength.week, DateTime(2026, 12, 14, 22)), DateTime(2026, 12, 21, 22));
    });

    test('start closes the stream and is kept on the phone; end opens it again; an old break is forgotten', () async {
      final x = await member();
      final b = locator<BreakService>();
      BreakService.now = () => DateTime(2026, 12, 14, 22);
      await b.start(OcBreakLength.tonight);
      expect(b.on, isTrue);
      expect(x.live.stops, 1);
      expect(locator<StorageService>().read(OcStorageKeys.breakUntil), DateTime(2026, 12, 15, 8).toIso8601String());
      expect(BreakService().until, DateTime(2026, 12, 15, 8));   // (after a restart)

      final starts = x.live.starts;
      await b.stop();
      expect(b.on, isFalse);
      expect(x.live.starts, starts + 1);
      expect(locator<StorageService>().read(OcStorageKeys.breakUntil), isNull);

      await locator<StorageService>().write(OcStorageKeys.breakUntil, DateTime(2026, 12, 14, 8).toIso8601String());
      final old = BreakService();
      expect(old.on, isFalse);
      expect(locator<StorageService>().read(OcStorageKeys.breakUntil), isNull);
    });

    test('the chat list: paused, no offline banner, rooms do not open; ending it from the card', () async {
      final x = await member();
      final m = ChatListViewModel();
      BreakService.now = () => DateTime(2026, 12, 14, 22);
      await locator<BreakService>().start(OcBreakLength.tonight);
      expect(m.onBreak, isTrue);
      expect(m.offline, isFalse);
      expect(m.breakUntil, t('app.breakUntil', {'time': '08:00'}));
      await m.open(locator<ChatService>().rooms.first);
      expect(x.nav.log, isEmpty);
      await m.endBreak();
      expect(m.onBreak, isFalse);
    });

    test('the screen: "Tonight" first; start goes back to the list', () async {
      final x = await member();
      BreakService.now = () => DateTime(2026, 12, 14, 22);
      final m = TakeBreakViewModel();
      expect(m.startLabel, t('app.breakStart', {'time': '08:00'}));
      m.pick(OcBreakLength.week);
      expect(m.startLabel, t('app.breakStart', {'time': '21/12 22:00'}));
      await m.start();
      expect(locator<BreakService>().until, DateTime(2026, 12, 21, 22));
      expect(x.live.stops, 1);
    });

    test('signing out ends the break (it belongs to the account)', () async {
      final x = await member();
      await locator<BreakService>().start(OcBreakLength.hour);
      x.server.on('/chat-api/logout', (_) => {'ok': true});
      await locator<StartService>().signedOut();
      expect(locator<BreakService>().on, isFalse);
    });
  });

  group('J3 spoiler shield', () {
    test('what counts as a spoiler', () async {
      await member();
      final chat = locator<ChatService>();
      expect(chat.spoiler(msg('2-1 now!')), isTrue);
      expect(chat.spoiler(msg('it ends 3 – 0')), isTrue);
      expect(chat.spoiler(msg('3:0 at the break')), isTrue);
      expect(chat.spoiler(msg('kick-off at 20:30')), isFalse);
      expect(chat.spoiler(msg('what a GOAL')), isTrue);
      expect(chat.spoiler(msg('goalkeeper is good')), isFalse);   // (whole words only)
      expect(chat.spoiler(msg('see you all')), isFalse);
      expect(chat.spoiler(msg('', ev: {'k': 'goal', 'min': 12, 'side': 'home', 'team': 'Harbour City', 'key': 'g12'})), isTrue);
    });

    test('a room at a time, kept on the phone; my messages never hidden; tap to see', () async {
      final x = await member();
      final chat = locator<ChatService>();
      final m = ConversationViewModel(roomId: 'lounge');
      expect(m.canShield, isTrue);
      expect(m.shield, isFalse);
      await m.toggleShield();
      expect(m.shield, isTrue);
      expect(m.subtitle.text, t('app.shieldOn'));
      expect(locator<StorageService>().read(OcStorageKeys.shield), '["lounge"]');
      expect(ConversationViewModel(roomId: 'pm:$ben').canShield, isFalse);

      final theirs = msg('2-1 to us'), mine = msg('2-1!', by: ana);
      await say(x.live, theirs);
      expect(m.hidden(theirs), isTrue);
      expect(m.hidden(mine), isFalse);
      final row = chat.rows(OcRoomFilter.all).firstWhere((r) => r.room.id == 'lounge');
      expect(row.preview, t('app.shieldHidden'));
      m.reveal(theirs);
      expect(m.hidden(theirs), isFalse);
      await m.toggleShield();
      expect(m.hidden(msg('2-1 again')), isFalse);
      m.dispose();
    });
  });

  testWidgets('break screen, the list on a break and a shielded room build in every style, light and night', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late FakeLive live;
    await tester.runAsync(() async {
      live = (await member()).live;
      await locator<BreakService>().start(OcBreakLength.tonight);
      await locator<ChatService>().setShield('lounge', true);
    });
    await tester.runAsync(() async {
      await say(live, msg('What a goal from Silva'));
      await say(live, msg('see you all', by: ana));
    });
    for (final palette in [ocDefaultPalette, ocPalettes[ocDefaultPalette]!.nightId!]) {
      for (final style in OcStyle.values) {
        for (final s in [const TakeBreakView(), const ChatListView(), const ConversationView(roomId: 'lounge')]) {
          await tester.pumpWidget(MediaQuery(
            data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
            child: MaterialApp(theme: OcTheme.build(ocPalettes[palette]!, style), home: s),
          ));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '${s.runtimeType} $palette ${style.id}');
        }
      }
    }
    await tester.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const ChatListView()));
    await tester.pump();
    expect(find.text(t('app.breakOn')), findsOneWidget);
    expect(find.text(t('app.paused')), findsWidgets);
    await tester.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const ConversationView(roomId: 'lounge')));
    await tester.pump();
    expect(find.byType(OcSpoilerPill), findsOneWidget);
    expect(find.text('What a goal from Silva'), findsNothing);
    expect(find.text('see you all'), findsOneWidget);
    await tester.tap(find.byType(OcSpoilerPill));
    await tester.pump();
    expect(find.text('What a goal from Silva'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
