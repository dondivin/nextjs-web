import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/match_details.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/break_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/match_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_match_stats.dart';

enum MatchTab { stats, lineups, timeline, odds }

/// One moment of the timeline as shown (newest first).
typedef OcMoment = ({String clock, String title, String? text, bool right, bool goal, bool centre, bool card});

/// C12 Match stats: the score, then one tab each for the statistics, the line-ups, the timeline and the odds
/// (only the tabs with something to show, as on the website).
class MatchStatsViewModel extends BaseViewModel with OcTexts {
  MatchStatsViewModel({required this.matchId, this.initial, this.fromRoom = false});

  final String matchId;

  /// the match as the board has it, to show the score at once
  final ApiMatch? initial;

  /// opened from the match room: no "Open the match chat" button
  final bool fromRoom;

  final _matches = locator<MatchService>();
  final chat = locator<ChatService>();

  ApiMatch? _match;
  OcMatchDetails? details;
  bool failed = false;
  MatchTab? _tab;

  ApiMatch? get match => _match ?? initial;

  Future<void> load({bool fresh = false}) async {
    failed = false;
    await runBusyFuture(() async {
      try {
        final r = await _matches.detail(matchId, fresh: fresh);
        _match = r.match;
        details = r.details;
      } catch (_) {
        failed = true;
      }
    }());
  }

  // ---- the head ----
  String get title => match == null ? t('md.open') : t('chat.matchTitle', {'home': match!.home, 'away': match!.away});
  String get status => match == null ? '' : chat.matchStatus(match!);
  bool get live => match?.status == ApiMatchStatus.live;
  bool get started => match != null && match!.status != ApiMatchStatus.upcoming;

  /// "Premier Division · Round 12 · 67'"
  String get subtitle => [match?.league, details?.round, if (match != null) status].whereType<String>().where((s) => s.isNotEmpty).join(' · ');

  /// "HT 1–1 · Pens 4–3"
  String get extraScores {
    final d = details;
    if (d == null) return '';
    String s((int, int)? x, String key) => x == null ? '' : '${t(key)} ${x.$1}–${x.$2}';
    return [s(d.ht, 'md.ht'), s(d.et, 'md.et'), s(d.pen, 'md.pen')].where((x) => x.isNotEmpty).join(' · ');
  }

  /// "Harbour Park, Harbour City · Referee: A. Smith"
  String get place {
    final d = details;
    if (d == null) return '';
    return [
      if (d.venue != null) d.city == null ? d.venue! : '${d.venue}, ${d.city}',
      if (d.referee != null) t('md.referee', {'name': d.referee!}),
    ].join(' · ');
  }

  // ---- the tabs ----
  /// (hidden during a break, I7)
  bool get hasOdds => !locator<BreakService>().on && ((match?.p1 ?? 0) > 0 || (match?.p2 ?? 0) > 0);

  List<MatchTab> get tabs => [
        if (details?.stats.isNotEmpty ?? false) MatchTab.stats,
        if (details?.lineups.isNotEmpty ?? false) MatchTab.lineups,
        if (details?.events.isNotEmpty ?? false) MatchTab.timeline,
        if (hasOdds) MatchTab.odds,
      ];

  MatchTab? get tab => tabs.contains(_tab) ? _tab : tabs.firstOrNull;

  void pick(int i) {
    _tab = tabs[i];
    notifyListeners();
  }

  String tabLabel(MatchTab x) => switch (x) {
        MatchTab.stats => t('md.stats'),
        MatchTab.lineups => t('md.lineups'),
        MatchTab.timeline => t('md.timeline'),
        MatchTab.odds => t('app.odds'),
      };

  // ---- statistics ----
  List<OcStat> get stats => details?.stats ?? const [];
  String statLabel(OcStat s) => t('st.${s.key}');

  // ---- line-ups ----
  OcLineup? lineup(OcSide side) => details?.lineup(side);
  List<List<OcPitchPlayer>> pitch(OcSide side) => [
        for (final r in lineup(side)?.rows ?? const <List<OcPlayer>>[]) [for (final p in r) OcPitchPlayer(name: p.name, number: p.number, captain: p.captain)],
      ];

  /// "4-3-3 Harbour City · 4-2-3-1 Northgate"
  String get formations => [
        for (final side in OcSide.values)
          if (lineup(side)?.formation != null) '${lineup(side)!.formation} ${side == OcSide.home ? match?.home ?? '' : match?.away ?? ''}'.trim(),
      ].join(' · ');

  String team(OcSide side) => (side == OcSide.home ? match?.home : match?.away) ?? '';
  String? coach(OcSide side) => lineup(side)?.coach == null ? null : t('md.coach', {'name': lineup(side)!.coach!});

  /// substitutes who came on first, then the bench
  List<OcPlayer> subs(OcSide side) {
    final all = lineup(side)?.subs ?? const <OcPlayer>[];
    return [...all.where((p) => p.minutes != null && p.minutes! > 0), ...all.where((p) => p.minutes == null || p.minutes == 0)];
  }

  // ---- timeline ----
  List<OcMoment> get moments {
    final d = details;
    if (d == null) return const [];
    final out = <OcMoment>[];
    var halfTimeShown = false;
    for (final e in d.events) {
      if (!halfTimeShown && d.ht != null && e.minute > 45) {
        out.add(_halfTime(d.ht!));
        halfTimeShown = true;
      }
      out.add(_moment(e));
    }
    final over = match?.status == ApiMatchStatus.ft || (d.events.isNotEmpty && d.events.last.minute > 45);
    if (!halfTimeShown && d.ht != null && over) out.add(_halfTime(d.ht!));
    return out.reversed.toList();
  }

  OcMoment _halfTime((int, int) ht) => (clock: "45'", title: t('match.halfTime'), text: '${ht.$1}–${ht.$2}', right: false, goal: false, centre: true, card: false);

  OcMoment _moment(OcEvent e) {
    final title = switch (e.kind) {
      OcEventKind.goal => t('ev.goal'),
      OcEventKind.own => t('ev.own'),
      OcEventKind.pen => t('ev.pen'),
      OcEventKind.miss => t('md.missed'),
      OcEventKind.yellow => t('ev.yellow'),
      OcEventKind.red => t('ev.red'),
      OcEventKind.red2 => t('ev.red2'),
      OcEventKind.sub => t('app.sub'),
      OcEventKind.var_ => t('app.var'),
    };
    final text = switch (e.kind) {
      OcEventKind.sub => t('app.subInOut', {'in': e.other ?? '?', 'out': e.player ?? '?'}),
      OcEventKind.goal when e.other != null => '${e.player ?? ''}, ${t('ev.assist', {'name': e.other!})}',
      OcEventKind.var_ => [e.player, e.detail].whereType<String>().join(' · '),
      _ => e.player,
    };
    final card = e.kind == OcEventKind.yellow || e.kind == OcEventKind.red || e.kind == OcEventKind.red2;
    return (clock: e.clock, title: title, text: text, right: e.side == OcSide.away, goal: e.isGoal, centre: false, card: card);
  }

  // ---- odds ----
  bool get twoWay => !((match?.px ?? 0) > 0);

  /// (label, price, came true)
  List<({String label, String odd, bool won})> get odds {
    final m = match;
    if (m == null) return const [];
    final w = winner;
    String o(double? v) => v == null || v <= 0 ? '–' : OcFormat.odd(v);
    return [
      (label: t('app.oddHome'), odd: o(m.p1), won: w == 'p1'),
      if (!twoWay) (label: t('app.oddDraw'), odd: o(m.px), won: w == 'px'),
      (label: t('app.oddAway'), odd: o(m.p2), won: w == 'p2'),
    ];
  }

  /// the outcome that came true once the match is over: p1, px or p2
  String? get winner {
    final m = match;
    if (m == null || m.status != ApiMatchStatus.ft) return null;
    final h = m.hs ?? 0, a = m.asValue ?? 0;
    return h > a ? 'p1' : (h < a ? 'p2' : (twoWay ? null : 'px'));
  }

  /// "Harbour City won. Odds were 1.85"
  String? get outcome {
    final m = match, w = winner;
    if (m == null || w == null) return null;
    final price = switch (w) { 'p1' => m.p1, 'p2' => m.p2, _ => m.px };
    if (price == null || price <= 0) return null;
    return w == 'px' ? t('app.drawOdds', {'odd': OcFormat.odd(price)}) : t('app.wonOdds', {'team': w == 'p1' ? m.home : m.away, 'odd': OcFormat.odd(price)});
  }

  // ---- the match chat ----
  /// the match is on the board now: its chat can be opened (not when we came from it)
  bool get canOpenChat => !fromRoom && (match?.on ?? 0) == 1;

  /// a match room's id is the match's own
  void openChat() => locator<NavigationService>().navigateToConversationView(roomId: matchId);
}
