/// A match's details as the server keeps them (API `GET /match-api/detail`, `details`; shape from
/// `apps/api/src/football/details.ts`): round, stadium, referee, extra scores, statistics, line-ups and the timeline.
/// Read leniently: any piece may be missing, and a bad piece is dropped rather than failing the screen.
library;

enum OcSide { home, away }

OcSide _side(Object? v) => v == 'away' ? OcSide.away : OcSide.home;
String? _str(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
int? _int(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
double? _num(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v.replaceAll('%', '')) : null);
List<Map<String, Object?>> _list(Object? v) => v is List ? [for (final x in v) if (x is Map) Map<String, Object?>.from(x)] : const [];
(int, int)? _pair(Object? v) => v is List && v.length == 2 && v[0] is num && v[1] is num ? ((v[0] as num).toInt(), (v[1] as num).toInt()) : null;

/// one statistic: its key (translated as `st.<key>`) and both teams' values as shown ("58%", 14, "1.84")
class OcStat {
  const OcStat({required this.key, this.home, this.away});
  final String key;
  final String? home, away;

  /// the numbers behind the values (for the bars)
  double get h => _num(home) ?? 0;
  double get a => _num(away) ?? 0;

  /// the home team's share of the bar, 0–1 (half and half when both are 0)
  double get homeShare => h + a == 0 ? .5 : h / (h + a);
}

class OcPlayer {
  const OcPlayer({required this.name, this.number, this.pos, this.rating, this.goals = 0, this.yellow = 0, this.red = 0, this.captain = false, this.minutes});
  final String name;
  final int? number;

  /// G, D, M, F
  final String? pos;
  final double? rating;
  final int goals, yellow, red;
  final bool captain;

  /// minutes played (a substitute without any stayed on the bench)
  final int? minutes;

  factory OcPlayer.fromJson(Map<String, Object?> j) => OcPlayer(
        name: _str(j['n']) ?? '?',
        number: _int(j['num']),
        pos: _str(j['pos']),
        rating: _num(j['r']),
        goals: _int(j['g']) ?? 0,
        yellow: _int(j['y']) ?? 0,
        red: _int(j['rc']) ?? 0,
        captain: j['c'] == true,
        minutes: _int(j['min']),
      );
}

class OcLineup {
  const OcLineup({required this.side, this.formation, this.coach, this.xi = const [], this.subs = const []});
  final OcSide side;
  final String? formation, coach;
  final List<OcPlayer> xi, subs;

  factory OcLineup.fromJson(Map<String, Object?> j) => OcLineup(
        side: _side(j['side']),
        formation: _str(j['formation']),
        coach: _str(j['coach']),
        xi: [for (final p in _list(j['xi'])) OcPlayer.fromJson(p)],
        subs: [for (final p in _list(j['subs'])) OcPlayer.fromJson(p)],
      );

  /// the starting eleven in rows from the goal out: the keeper, then one row per number of the formation
  /// ("4-3-3" → 1, 4, 3, 3). Without a formation that adds up to the players, by position (G, D, M, F).
  List<List<OcPlayer>> get rows {
    if (xi.isEmpty) return const [];
    final sizes = (formation ?? '').split('-').map(int.tryParse).whereType<int>().toList();
    if (sizes.isNotEmpty && sizes.fold(0, (a, b) => a + b) + 1 == xi.length) {
      final out = <List<OcPlayer>>[[xi.first]];
      var i = 1;
      for (final n in sizes) {
        out.add(xi.sublist(i, i + n));
        i += n;
      }
      return out;
    }
    final by = <String, List<OcPlayer>>{};
    for (final p in xi) {
      by.putIfAbsent(switch (p.pos) { 'G' => 'G', 'D' => 'D', 'M' => 'M', 'F' => 'F', _ => 'M' }, () => []).add(p);
    }
    return [for (final k in const ['G', 'D', 'M', 'F']) ?by[k]];
  }
}

enum OcEventKind { goal, own, pen, miss, yellow, red, red2, sub, var_ }

class OcEvent {
  const OcEvent({required this.kind, required this.minute, this.extra, required this.side, this.player, this.other, this.detail});
  final OcEventKind kind;
  final int minute;

  /// added time (45+2)
  final int? extra;
  final OcSide side;

  /// for a substitution: the player going off; [other] is the one coming on (for a goal: the assist)
  final String? player, other;
  final String? detail;

  bool get isGoal => kind == OcEventKind.goal || kind == OcEventKind.own || kind == OcEventKind.pen;

  /// "67'", "45+2'"
  String get clock => extra == null ? "$minute'" : "$minute+$extra'";

  static OcEvent? fromJson(Map<String, Object?> j) {
    final kind = switch (j['t']) {
      'goal' => OcEventKind.goal, 'own' => OcEventKind.own, 'pen' => OcEventKind.pen, 'miss' => OcEventKind.miss,
      'yellow' => OcEventKind.yellow, 'red' => OcEventKind.red, 'red2' => OcEventKind.red2, 'sub' => OcEventKind.sub,
      'var' => OcEventKind.var_, _ => null,
    };
    final min = _int(j['min']);
    if (kind == null || min == null) return null;
    return OcEvent(kind: kind, minute: min, extra: _int(j['x']), side: _side(j['side']), player: _str(j['player']), other: _str(j['other']), detail: _str(j['detail']));
  }
}

class OcMatchDetails {
  const OcMatchDetails({this.round, this.venue, this.city, this.referee, this.ht, this.et, this.pen, this.stats = const [], this.lineups = const [], this.events = const []});
  final String? round, venue, city, referee;

  /// half-time, extra-time and penalty scores (home, away)
  final (int, int)? ht, et, pen;
  final List<OcStat> stats;
  final List<OcLineup> lineups;

  /// in the order they happened (shoot-out kicks left out, as on the website)
  final List<OcEvent> events;

  bool get isEmpty => stats.isEmpty && lineups.isEmpty && events.isEmpty;
  OcLineup? lineup(OcSide side) => lineups.where((l) => l.side == side).firstOrNull;

  static OcMatchDetails? fromJson(Map<String, Object?>? j) {
    if (j == null) return null;
    String? val(Object? v) => v == null ? null : (v is num && v == v.roundToDouble() ? '${v.toInt()}' : '$v');
    return OcMatchDetails(
      round: _str(j['round']),
      venue: _str(j['venue']),
      city: _str(j['city']),
      referee: _str(j['referee']),
      ht: _pair(j['ht']),
      et: _pair(j['et']),
      pen: _pair(j['pen']),
      stats: [
        for (final s in _list(j['stats']))
          if (_str(s['k']) != null) OcStat(key: s['k'] as String, home: val(s['h']), away: val(s['a'])),
      ],
      lineups: [for (final l in _list(j['lineups'])) OcLineup.fromJson(l)],
      events: [
        for (final e in _list(j['events']))
          if (e['detail'] != 'shootout') ?OcEvent.fromJson(e),
      ],
    );
  }
}
