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
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/pick_teams/pick_teams_view.dart';
import 'package:oddsclub/ui/views/pick_teams/pick_teams_viewmodel.dart';
import 'package:oddsclub/ui/views/predictions/predictions_view.dart';
import 'package:oddsclub/ui/views/predictions/predictions_viewmodel.dart';

import '../helpers/oc_test_services.dart';

const up = 'bbbbbbbbbbbbbbbbbbbbbbbb', other = 'cccccccccccccccccccccccc';
String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);

Map<String, Object?> poll({String? mine, bool open = true, int home = 3, int draw = 1, int away = 0, String? result, String? winner}) => {
      'id': up, 'open': open, 'home': home, 'draw': draw, 'away': away, 'total': home + draw + away, 'mine': mine, 'result': result, 'winner': winner,
    };

Future<FakeServer> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  s.live.emit({'type': 'matches', 'matches': [
    {'id': other, 'sport': 'football', 'home': 'Lakeside', 'away': 'Vestby', 'status': 'upcoming', 'startsAt': DateTime.now().add(const Duration(hours: 1)).toIso8601String()},
    {'id': up, 'sport': 'football', 'home': 'Harbour City', 'away': 'Northgate', 'status': 'upcoming', 'startsAt': DateTime.now().add(const Duration(hours: 2)).toIso8601String()},
  ]});
  s.server.on('/chat-api/predictions', (b) => {
        if (b['match'] != null) 'match': poll(),
        if (b['me'] == true) 'me': {'points': 30, 'right': 3, 'settled': 4, 'streak': 2, 'best': 3, 'recent': [
          {'match': up, 'home': 'Harbour City', 'away': 'Northgate', 'startsAt': null, 'pick': 'home', 'result': 'waiting', 'points': 0},
          {'match': other, 'home': 'Lakeside', 'away': 'Vestby', 'startsAt': null, 'pick': 'draw', 'result': 'right', 'points': 10},
        ]},
      });
  s.server.on('/chat-api/predict', (b) => {'match': poll(mine: b['pick'] as String, home: 4)});
  s.server.on('/chat-api/teams', (_) => {'teams': [
    {'name': 'Harbour City', 'logo': null, 'sport': 'football'},
    {'name': 'Northgate', 'logo': null, 'sport': 'football'},
    {'name': 'Lakeside', 'logo': null, 'sport': 'football'},
  ]});
  s.server.on('/chat-api/my-teams', (b) => {'teams': b['teams']});
  return s.server;
}

void main() {
  test('I2 the room poll: home · draw · away; voting shows the shares; my record', () async {
    final server = await member();
    final m = ConversationViewModel(roomId: up);
    await m.loadPoll();
    expect(m.showPoll, isTrue);
    expect(m.pollOptions.map((o) => o.label), ['Harbour City', t('app.oddDraw'), 'Northgate']);
    await m.vote('home');
    expect(server.calls.last.$2, {'match': up, 'pick': 'home'});
    expect(m.pollOptions.first.mine, isTrue);
    expect(m.pollOptions.first.share, closeTo(.8, .001));
    m.dispose();

    final r = PredictionsViewModel();
    await r.load();
    expect(r.streak, 2);
    expect(r.rightPct, '75%');
    expect(r.streakLine, t('app.streakToBeat', {'best': 3, 'n': 2}));
    expect(r.resultLabel(r.recent.last), t('app.resultRight', {'n': 10}));
    expect(r.pickLine(r.recent.last), t('app.pickLine', {'pick': t('app.oddDraw')}));
  });

  test("J1 picking teams: saved on the account; their matches come first", () async {
    final server = await member();
    final chat = locator<ChatService>();
    expect(chat.rows(OcRoomFilter.matches).first.room.id, other, reason: 'soonest first by default');
    final m = PickTeamsViewModel();
    await m.load();
    m.toggle('Northgate');
    expect(m.saveLabel, t('app.followN1'));
    expect(m.teams.first.name, 'Northgate');
    await m.save();
    expect(server.calls.last.$2, {'teams': ['Northgate'], 'opId': server.calls.last.$2['opId']});
    expect(chat.myTeams, ['Northgate']);
    expect(chat.rows(OcRoomFilter.matches).first.room.id, up);
  });

  testWidgets('the poll card in a room, My predictions and Who do you follow build', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(member);
    for (final s in [const ConversationView(roomId: up), const PredictionsView(), const PickTeamsView()]) {
      for (final style in OcStyle.values) {
        await tester.pumpWidget(MediaQuery(
          data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
          child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, style), home: s),
        ));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '${s.runtimeType} ${style.id}');
      }
    }
    await tester.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const ConversationView(roomId: up)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
    expect(find.byKey(const Key('poll')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
