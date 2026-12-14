import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/models/match_details.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/match_stats/match_stats_view.dart';
import 'package:oddsclub/ui/views/match_stats/match_stats_viewmodel.dart';

import '../helpers/oc_test_services.dart';

const id = '6650f0c2a1b2c3d4e5f60718';
String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);

/// a made-up finished match (names invented; the server's shape from apps/api/src/football/details.ts)
Map<String, Object?> match({String status = 'ft', int hs = 3, int as = 1, double? px = 3.4, int on = 1}) => {
      'id': id, 'sport': 'football', 'league': 'Premier Division', 'home': 'Harbour City', 'away': 'Northgate', 'status': status,
      'hs': hs, 'as': as, 'p1': 1.85, 'px': ?px, 'p2': 4.2, 'on': on, 'startsAt': '2026-12-12T15:00:00Z',
    };

Map<String, Object?> player(String n, int num, {String pos = 'M', int? min, bool c = false}) => {'n': n, 'num': num, 'pos': pos, 'min': ?min, if (c) 'c': true};

final details = <String, Object?>{
  'v': 1, 'round': 'Round 12', 'venue': 'Harbour Park', 'city': 'Harbour City', 'referee': 'J. Doe',
  'ht': [1, 1], 'et': null, 'pen': null,
  'stats': [
    {'k': 'possession', 'h': '58%', 'a': '42%'},
    {'k': 'shots', 'h': 14, 'a': 7},
    {'k': 'corners', 'h': 0, 'a': 0},
  ],
  'lineups': [
    {
      'side': 'home', 'formation': '4-3-3', 'coach': 'A. Coach',
      'xi': [player('Keeper One', 1, pos: 'G'), for (var i = 2; i <= 11; i++) player('Player H$i', i, c: i == 9)],
      'subs': [player('Sub Bench', 12), player('Sub Kerr', 14, min: 28)],
    },
    {
      'side': 'away', 'formation': '4-2-3-1',
      'xi': [player('Away Keeper', 1, pos: 'G'), for (var i = 2; i <= 11; i++) player('Away P$i', i)],
      'subs': <Object?>[],
    },
  ],
  'events': [
    {'t': 'goal', 'min': 12, 'side': 'home', 'player': 'Silva'},
    {'t': 'goal', 'min': 23, 'side': 'away', 'player': 'Okafor'},
    {'t': 'yellow', 'min': 52, 'side': 'away', 'player': 'Brandt'},
    {'t': 'goal', 'min': 58, 'side': 'home', 'player': 'Dahl', 'other': 'Okafor'},
    {'t': 'sub', 'min': 62, 'x': null, 'side': 'away', 'player': 'Brandt', 'other': 'Kerr'},
    {'t': 'pen', 'min': 90, 'x': 3, 'side': 'home', 'player': 'Silva'},
    {'t': 'goal', 'min': 120, 'side': 'home', 'player': 'Kick', 'detail': 'shootout'},
  ],
};

Future<FakeServer> serve({Map<String, Object?>? m, Map<String, Object?>? d}) async {
  final s = await setUpServices();
  await locator<ConfigService>().load();
  s.server.on('/match-api/detail', (q) => {'m': m ?? match(), 'details': d});
  return s.server;
}

void main() {
  group('the details', () {
    test('read leniently: rows from the formation, shoot-out kicks left out, values kept as shown', () {
      final d = OcMatchDetails.fromJson(details)!;
      expect(d.ht, (1, 1));
      expect(d.stats.first.home, '58%');
      expect(d.stats.first.homeShare, closeTo(.58, .001));
      expect(d.stats[1].home, '14');
      expect(d.stats[2].homeShare, .5);
      expect(d.lineup(OcSide.home)!.rows.map((r) => r.length), [1, 4, 3, 3]);
      expect(d.lineup(OcSide.away)!.rows.map((r) => r.length), [1, 4, 2, 3, 1]);
      expect(d.events, hasLength(6));
      expect(d.events.last.clock, "90+3'");
      expect(d.events.last.isGoal, isTrue);
    });

    test('no formation (or one that does not add up): rows by position', () {
      final l = OcLineup.fromJson({'side': 'home', 'formation': '4-4', 'xi': [player('K', 1, pos: 'G'), player('D', 2, pos: 'D'), player('F', 9, pos: 'F'), player('X', 8, pos: '')]});
      expect(l.rows.map((r) => r.map((p) => p.name).toList()), [['K'], ['D'], ['X'], ['F']]);
    });

    test('nothing or a broken piece: no crash', () {
      expect(OcMatchDetails.fromJson(null), isNull);
      final d = OcMatchDetails.fromJson({'stats': 'oops', 'events': [{'t': 'nope', 'min': 3}, {'t': 'goal'}], 'ht': [1]})!;
      expect(d.isEmpty, isTrue);
      expect(d.ht, isNull);
    });
  });

  group('the screen', () {
    test('tabs with something to show; the head; the timeline newest first with half-time', () async {
      final server = await serve(d: details);
      final m = MatchStatsViewModel(matchId: id);
      await m.load();
      expect(server.calls.singleWhere((c) => c.$1 == '/match-api/detail').$2, {'id': id});
      expect(m.tabs, MatchTab.values);
      expect(m.title, t('chat.matchTitle', {'home': 'Harbour City', 'away': 'Northgate'}));
      expect(m.subtitle, 'Premier Division · Round 12 · ${t('app.ft')}');
      expect(m.extraScores, '${t('md.ht')} 1–1');
      expect(m.place, 'Harbour Park, Harbour City · ${t('md.referee', {'name': 'J. Doe'})}');
      expect(m.formations, '4-3-3 Harbour City · 4-2-3-1 Northgate');
      expect(m.subs(OcSide.home).map((p) => p.name), ['Sub Kerr', 'Sub Bench']);
      final tl = m.moments;
      expect(tl.map((x) => x.clock), ["90+3'", "62'", "58'", "52'", "45'", "23'", "12'"]);
      expect(tl[1].text, t('app.subInOut', {'in': 'Kerr', 'out': 'Brandt'}));
      expect(tl[1].right, isTrue);
      expect(tl[2].text, 'Dahl, ${t('ev.assist', {'name': 'Okafor'})}');
      expect(tl[4].title, t('match.halfTime'));
      expect(tl[4].text, '1–1');
      expect(tl.last.goal, isTrue);
    });

    test('odds: the outcome that came true; two-way prices; no draw when the match is not over', () async {
      await serve(d: details);
      final m = MatchStatsViewModel(matchId: id);
      await m.load();
      expect(m.odds.map((o) => o.odd), ['1.85', '3.40', '4.20']);
      expect(m.odds.map((o) => o.won), [true, false, false]);
      expect(m.outcome, t('app.wonOdds', {'team': 'Harbour City', 'odd': '1.85'}));

      await locator.reset();
      await serve(m: match(status: 'live', hs: 1, as: 1, px: null, on: 1), d: null);
      final l = MatchStatsViewModel(matchId: id, fromRoom: true);
      await l.load();
      expect(l.tabs, [MatchTab.odds]);
      expect(l.odds.map((o) => o.label), [t('app.oddHome'), t('app.oddAway')]);
      expect(l.winner, isNull);
      expect(l.outcome, isNull);
      expect(l.canOpenChat, isFalse);
    });

    test('no details and no odds: nothing to show; an error can be retried', () async {
      final server = await serve(m: match(status: 'upcoming')..remove('p1')..remove('p2')..remove('px'), d: null);
      final m = MatchStatsViewModel(matchId: id);
      await m.load();
      expect(m.tabs, isEmpty);
      expect(m.tab, isNull);
      expect(m.started, isFalse);
      expect(m.canOpenChat, isTrue);
      m.openChat();

      server.fail('/match-api/detail', 500, 'down');
      final e = MatchStatsViewModel(matchId: id);
      await e.load(fresh: true);
      expect(e.failed, isTrue);
      server.on('/match-api/detail', (q) => {'m': match(), 'details': details});
      await e.load(fresh: true);
      expect(e.failed, isFalse);
      expect(e.tabs, isNotEmpty);
    });

    test('kept for a minute: a second look costs no call', () async {
      final server = await serve(d: details);
      await MatchStatsViewModel(matchId: id).load();
      await MatchStatsViewModel(matchId: id).load();
      expect(server.calls.where((c) => c.$1 == '/match-api/detail'), hasLength(1));
    });
  });

  testWidgets('every tab draws (stats, pitch, timeline, odds), in every style, light and night', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => serve(d: details));
    Finder page() => find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
    Future<void> show(String palette, OcStyle style) async {
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
        child: MaterialApp(theme: OcTheme.build(ocPalettes[palette]!, style), home: const MatchStatsView(matchId: id)),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }

    await show(ocDefaultPalette, OcStyle.values.first);
    expect(find.text(t('st.possession')), findsOneWidget);
    expect(find.text('58%'), findsOneWidget);
    expect(find.text(t('md.chat')), findsOneWidget);

    await tester.tap(find.text(t('md.lineups')));
    await tester.pump();
    expect(find.text('H9 (C)'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('4-3-3 Harbour City · 4-2-3-1 Northgate'), 200, scrollable: page());
    await tester.scrollUntilVisible(find.text('Sub Kerr'), 200, scrollable: page());
    expect(find.text('Sub Kerr'), findsOneWidget);
    await tester.drag(page(), const Offset(0, 3000));
    await tester.pump();

    await tester.tap(find.text(t('md.timeline')));
    await tester.pump();
    expect(find.text("90+3'"), findsOneWidget);
    expect(find.text(t('match.halfTime')), findsOneWidget);

    await tester.tap(find.text(t('app.odds')));
    await tester.pump();
    expect(find.text('1.85'), findsOneWidget);
    expect(find.text(t('app.wonOdds', {'team': 'Harbour City', 'odd': '1.85'})), findsOneWidget);
    expect(tester.takeException(), isNull);

    for (final palette in [ocDefaultPalette, ocPalettes[ocDefaultPalette]!.nightId!]) {
      for (final style in OcStyle.values) {
        await show(palette, style);
        for (final tab in [t('md.stats'), t('md.lineups'), t('md.timeline'), t('app.odds')]) {
          await tester.tap(find.text(tab));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$tab $palette ${style.id}');
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
