import '../services/api/generated/api_models.g.dart';

/// J13 Travel through the match: the match minute of any moment of a match room, worked out from the room's goal /
/// card rows (each carries its minute and the time it was posted) and the kick-off time. Between two of them the
/// minute grows evenly; before the first and after the last, one minute per minute.
class OcMatchClock {
  OcMatchClock._(this._anchors);

  /// (time in ms, minute), oldest first
  final List<(int, int)> _anchors;

  /// null when nothing ties times to minutes (no kick-off time and no goal / card yet)
  static OcMatchClock? of(ApiMatch? match, Iterable<ApiMessage> messages) {
    final anchors = <(int, int)>[];
    final kickoff = DateTime.tryParse(match?.startsAt ?? '');
    if (kickoff != null) anchors.add((kickoff.millisecondsSinceEpoch, 0));
    for (final m in messages) {
      final ev = m.ev;
      if (ev != null) anchors.add((m.ts, ev.min + (ev.x ?? 0)));
    }
    if (anchors.isEmpty) return null;
    anchors.sort((a, b) => a.$1.compareTo(b.$1));
    return OcMatchClock._(anchors);
  }

  /// the minute at [ts] (never below 0)
  int minuteAt(int ts) {
    const minute = 60000;
    final first = _anchors.first, last = _anchors.last;
    if (ts <= first.$1) return (first.$2 - (first.$1 - ts) ~/ minute).clamp(0, 999);
    if (ts >= last.$1) return last.$2 + (ts - last.$1) ~/ minute;
    for (var i = 1; i < _anchors.length; i++) {
      final a = _anchors[i - 1], b = _anchors[i];
      if (ts <= b.$1) {
        if (b.$1 == a.$1) return b.$2;
        return a.$2 + ((ts - a.$1) * (b.$2 - a.$2) / (b.$1 - a.$1)).floor();
      }
    }
    return last.$2;
  }
}
