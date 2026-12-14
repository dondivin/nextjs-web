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
}
