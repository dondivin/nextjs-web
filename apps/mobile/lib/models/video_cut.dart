import 'dart:math' as math;

/// What is kept of a video before it goes: from second [from] to second [to], with its sound or without ([mute]).
class OcVideoCut {
  const OcVideoCut({required this.from, required this.to, this.mute = false});

  /// all of a video of [whole] seconds, or as much as may go
  OcVideoCut.first(double whole, int most)
      : from = 0,
        to = math.min(whole, most.toDouble()),
        mute = false;

  final double from, to;
  final bool mute;

  double get seconds => to - from;

  /// nothing to do: it goes as it is
  bool keepsAll(double whole) => !mute && from <= 0 && to >= whole;

  static double _least(double whole) => math.min(1, whole);

  /// Its start put at [at]. It stays a second long at least and [most] at most: further back than that, its end comes along.
  OcVideoCut startAt(double at, {required double whole, required int most}) {
    final f = at.clamp(0.0, math.max(0.0, to - _least(whole))).toDouble();
    return OcVideoCut(from: f, to: math.min(to, f + most), mute: mute);
  }

  /// Its end put at [at]: further than [most], its start comes along.
  OcVideoCut endAt(double at, {required double whole, required int most}) {
    final t = at.clamp(math.min(whole, from + _least(whole)), whole).toDouble();
    return OcVideoCut(from: math.max(from, t - most), to: t, mute: mute);
  }

  /// the same length, [by] seconds later
  OcVideoCut later(double by) => OcVideoCut(from: from + by, to: to + by, mute: mute);

  OcVideoCut withMute(bool on) => OcVideoCut(from: from, to: to, mute: on);

  @override
  bool operator ==(Object other) => other is OcVideoCut && other.from == from && other.to == to && other.mute == mute;

  @override
  int get hashCode => Object.hash(from, to, mute);

  @override
  String toString() => 'OcVideoCut($from–$to${mute ? ', no sound' : ''})';
}

/// A video or a document that was looked at and is to be sent (the page SendPreviewView gives it back).
class OcToSend {
  const OcToSend({required this.caption, this.cut});
  final String caption;

  /// a video: the part that goes; null: all of it
  final OcVideoCut? cut;
}
