import '../app/app.locator.dart';
import '../models/match_details.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';

/// C12 Match stats (API `GET /match-api/detail`, public and cached by the server): the match and its details.
/// Kept for a minute per match, so going back and forth between the room and the stats costs nothing.
class MatchService {
  ApiService get _api => locator<ApiService>();

  final _cache = <String, ({DateTime at, ApiMatch match, OcMatchDetails? details})>{};
  static const keep = Duration(minutes: 1);

  /// the match and its details (null: none kept yet). [fresh] skips the copy kept on the phone.
  Future<({ApiMatch match, OcMatchDetails? details})> detail(String matchId, {bool fresh = false}) async {
    final c = _cache[matchId];
    if (!fresh && c != null && DateTime.now().difference(c.at) < keep) return (match: c.match, details: c.details);
    final r = await _api.api.matchDetail(id: matchId);
    final out = (at: DateTime.now(), match: r.m, details: OcMatchDetails.fromJson(r.details));
    _cache[matchId] = out;
    return (match: out.match, details: out.details);
  }

  // ---- I2 predictions: who wins, until kick-off ----
  /// a match's poll as I see it (shares, my pick, how it went)
  Future<ApiPredictionMatch?> poll(String matchId) async => (await _api.api.predictions(ApiPredictionsInput(match: matchId))).match;

  Future<ApiPredictionMatch> predict(String matchId, ApiPredictionMatchMine pick) async => (await _api.api.predict(ApiPredictInput(match: matchId, pick: pick))).match;

  /// my points, streak and the last 20
  Future<ApiPredictionRecord?> myRecord() async => (await _api.api.predictions(const ApiPredictionsInput(me: true))).me;

  // ---- J1 teams to follow (kept 10 minutes) ----
  List<ApiTeam>? _teams;
  DateTime? _teamsAt;

  Future<List<ApiTeam>> teams() async {
    if (_teams != null && DateTime.now().difference(_teamsAt!) < const Duration(minutes: 10)) return _teams!;
    _teams = (await _api.api.teams(const ApiTeamsInput())).teams;
    _teamsAt = DateTime.now();
    return _teams!;
  }
}
