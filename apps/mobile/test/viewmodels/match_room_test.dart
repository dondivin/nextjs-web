import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_features.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/models/chat_room.dart';
import 'package:oddsclub/ui/bottom_sheets/forward/forward_sheet_model.dart';
import 'package:oddsclub/ui/views/search/search_viewmodel.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/views/catch_up/catch_up_viewmodel.dart';
import 'package:oddsclub/ui/views/conversation/conversation_items.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/utils/match_clock.dart';

import '../helpers/oc_test_services.dart';

const room = 'aaaaaaaaaaaaaaaaaaaaaaaa', ben = '6b1e9be452f3730f6bbe9bf2';
final kickoff = DateTime.now().toUtc().subtract(const Duration(minutes: 90));
int at(int minutes) => kickoff.add(Duration(minutes: minutes)).millisecondsSinceEpoch;

Map<String, Object?> msg(String id, int ts, {String text = '', Map<String, Object?>? ev}) =>
    {'id': id, 'by': ev == null ? ben : null, 'text': text, 'ts': ts, 'room': room, 'reply': null, 'reactions': <String, Object?>{}, 'ev': ?ev};
Map<String, Object?> goal(int min, String key) => {'k': 'goal', 'min': min, 'side': 'home', 'team': 'Harbour City', 'key': key};

Future<FakeLive> live() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  s.live.emit({'type': 'matches', 'matches': [
    {'id': room, 'sport': 'football', 'league': 'Premier Division', 'home': 'Harbour City', 'away': 'Northgate', 'status': 'live', 'minute': 67, 'hs': 2, 'as': 1, 'startsAt': kickoff.toIso8601String()},
  ]});
  await settled();
  // a goal posted at 12' (on time) and one at 58' posted 15 minutes late (half-time)
  for (final m in [
    msg('a', at(5), text: 'Come on'),
    msg('g1', at(12), ev: goal(12, 'g1')),
    msg('b', at(40), text: 'Half-time soon'),
    msg('g2', at(73), ev: goal(58, 'g2')),
    msg('c', at(74), text: 'YESSS'),
  ]) {
    s.live.emit({'type': 'msg', 'm': m});
  }
  await settled();
  return s.live;
}

void main() {
  test('football switched off (as in the app today): a match is in no list, search, forward or unread, and does not open', () async {
    expect(OcFeatures.matches, isFalse, reason: 'switched on again? then the store texts and the policy must speak of football (docs/STORE-FORMS.md §6)');
    await live();
    final chat = locator<ChatService>();
    List<bool> found() {
      final search = SearchViewModel(text: 'Harbour');
      final forward = ForwardSheetModel(message: ApiMessage.fromJson(msg('f', at(1), text: 'x')), done: () {});
      return [
        search.chats.any((r) => r.isMatch),
        forward.rooms.any((r) => r.isMatch),
        for (final f in OcRoomFilter.values) chat.rows(f).any((r) => r.room.isMatch),
        ConversationViewModel(roomId: room).room != null,
      ];
    }
    expect(found().where((x) => x).length, greaterThan(4), reason: 'with the rooms on, this test does see them');
    OcFeatures.matchRooms = false;
    expect(found(), everyElement(isFalse));
  });

  test('the clock: kick-off and the goal rows tie times to minutes', () async {
    await live();
    final clock = OcMatchClock.of(locator<ChatService>().rooms.firstWhere((r) => r.id == room).match, locator<ChatService>().messages(room))!;
    expect(clock.minuteAt(at(5)), 5);
    expect(clock.minuteAt(at(12)), 12);
    expect(clock.minuteAt(at(73)), 58, reason: 'the late goal row wins over the wall clock');
    expect(clock.minuteAt(at(74)), 59);
    expect(clock.minuteAt(kickoff.subtract(const Duration(minutes: 20)).millisecondsSinceEpoch), 0);
  });

  test('travel: from the last goal, only what came after; back to live', () async {
    await live();
    final m = ConversationViewModel(roomId: room);
    expect(m.canTravel, isTrue);
    expect(m.travelMax, 67);
    expect(m.goalMinutes, [12, 58]);
    m.startTravel();
    expect(m.travelMin, 58);
    List<String> shown() => [for (final i in m.items) if (i is OcMessageItem) i.m.id else if (i is OcEventItem) i.m.id];
    expect(shown(), ['g2', 'c']);
    m.travelTo(10);
    expect(shown(), ['g1', 'b', 'g2', 'c']);
    expect(m.items.whereType<OcStartItem>(), isEmpty);
    m.backToLive();
    expect(shown(), ['a', 'g1', 'b', 'g2', 'c']);
    m.dispose();
  });

  test('the goal moment: a new goal row in this room; not one sent again, not behind the shield', () async {
    final l = await live();
    final m = ConversationViewModel(roomId: room);
    await m.open();
    final g3 = {'id': 'g3', 'by': null, 'text': '', 'ts': at(80), 'room': room, 'reply': null, 'reactions': <String, Object?>{},
      'ev': {'k': 'goal', 'min': 80, 'side': 'home', 'team': 'Harbour City', 'player': 'Dahl', 'score': [3, 1], 'key': 'g3'}};
    l.emit({'type': 'msg', 'm': g3});
    await settled();
    await Future<void>.delayed(Duration.zero);
    expect(m.goalMoment?.id, 'g3');
    expect(m.goalWho, "Dahl, 80'");
    expect(m.goalLine, 'Harbour City 3–1');
    m.closeGoal();
    l.emit({'type': 'msg', 'm': g3});   // (the same row again: a reaction changed)
    await Future<void>.delayed(Duration.zero);
    expect(m.goalMoment, isNull);
    await m.toggleShield();
    l.emit({'type': 'msg', 'm': {...g3, 'id': 'g4', 'ev': {...g3['ev']! as Map<String, Object?>, 'key': 'g4'}}});
    await settled();
    await Future<void>.delayed(Duration.zero);
    expect(m.goalMoment, isNull);
    await m.toggleShield();
    m.dispose();
  });

  testWidgets('the room while reading back, and the goal moment, build', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late FakeLive l;
    await tester.runAsync(() async => l = await live());
    for (final style in OcStyle.values) {
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
        child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, style), home: const ConversationView(roomId: room)),
      ));
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('travel-start')));
    await tester.pump();
    expect(find.byKey(const Key('travel-slider')), findsOneWidget);
    expect(find.text('YESSS'), findsOneWidget);
    expect(find.text('Come on'), findsNothing);
    await tester.tap(find.byKey(const Key('travel-live')));
    await tester.pump();
    l.emit({'type': 'msg', 'm': {'id': 'g5', 'by': null, 'text': '', 'ts': at(81), 'room': room, 'reply': null, 'reactions': <String, Object?>{},
      'ev': {'k': 'goal', 'min': 81, 'side': 'away', 'team': 'Northgate', 'player': 'Nash', 'score': [3, 2], 'key': 'g5'}}});
    await tester.runAsync(settled);
    await tester.pump();
    expect(find.byKey(const Key('goal-moment')), findsOneWidget);
    expect(find.text('Northgate 3–2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('goal-close')));
    await tester.pump();
    expect(find.byKey(const Key('goal-moment')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 9));
  });

  test('J2 while you were away: matches with goals since I left, chats with news; jump to the first goal', () async {
    final l = await live();
    final chat = locator<ChatService>();
    chat.awayAt = DateTime.fromMillisecondsSinceEpoch(at(30));   // (left at 30': the 58' goal and "YESSS" came after)
    l.emit({'type': 'msg', 'm': {'id': 'n1', 'by': ben, 'text': 'Anyone?', 'ts': DateTime.now().millisecondsSinceEpoch, 'room': 'lounge', 'reply': null, 'reactions': <String, Object?>{}}});
    await settled();
    expect(chat.catchUpReady, isTrue);
    final m = CatchUpViewModel();
    expect(m.matches.single.room.id, room);
    expect(m.firstGoal(m.matches.single), 58);
    expect(m.matchLine(m.matches.single), contains('1'));
    expect(m.chats.map((r) => r.room.id), contains('lounge'));
    await m.jump(m.matches.single.room, 58);
    expect((locator<NavigationService>() as FakeNavigation).args.last.toString(), contains('58'));
    await m.done();
    expect(chat.catchUpReady, isFalse);
  });
}
