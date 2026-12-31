import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:video_player/video_player.dart';

import '../../../app/app.locator.dart';
import '../../../models/video_cut.dart';
import '../../../services/config_service.dart';
import '../../../services/media_service.dart';
import '../../../utils/format.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_change.dart';
import 'oc_media_editor.dart';

/// A picked video while it is looked at before it goes: played, and what is kept of it ([cut]). [OcVideoTrim] shows it.
class OcVideoTrimmer extends ChangeNotifier {
  /// [most]: the seconds that may go; [loops]: the kept part plays over and over (else once, then it waits at its start);
  /// [onCut]: what is kept was changed, and the finger is gone
  OcVideoTrimmer(this.path, {required double seconds, required this.most, this.loops = false, this.onCut}) : _seconds = seconds, cut = OcVideoCut.first(seconds, most);

  final String path;
  final int most;
  final bool loops;
  final void Function(OcVideoCut cut)? onCut;

  /// how long all of it is (0: not known yet)
  double get seconds => _seconds;
  double _seconds;
  OcVideoCut cut;

  /// null: it isn't open yet, or can't be played
  VideoPlayerController? player;
  bool _gone = false, _held = false, _went = false;

  bool get plays => player?.value.isPlaying ?? false;

  /// a finger is on the strip
  bool get held => _held;

  /// Opens it; it plays at once when it [loops].
  Future<void> open() async {
    final v = VideoPlayerController.file(File(path));
    try {
      await v.initialize();
    } catch (_) {
      return v.dispose();   // (its first picture stays; it can be sent all the same)
    }
    if (_gone) return v.dispose();
    if (_seconds <= 0) {
      _seconds = v.value.duration.inMilliseconds / 1000;
      cut = OcVideoCut.first(_seconds, most);
      onCut?.call(cut);
    }
    player = v..addListener(_playing);
    if (cut.mute) unawaited(v.setVolume(0));
    if (loops) unawaited(v.play());
    notifyListeners();
  }

  /// where it is, in seconds, between two words from the player too: the line over the strip moves evenly
  double get at {
    final v = player;
    if (_shown case final s?) return s;
    if (v == null) return cut.from;
    final said = v.value.position.inMicroseconds / 1e6;
    return (v.value.isPlaying ? said + math.min(_since.elapsedMicroseconds / 1e6, .25) : said).clamp(cut.from, cut.to);
  }

  final _since = Stopwatch()..start();
  Duration _said = Duration.zero;

  void _playing() {
    final v = player;
    if (v == null || _gone) return;
    if (v.value.position != _said) {
      _said = v.value.position;
      _since.reset();
    }
    if (_held || _turning) return;
    final done = v.value.position.inMicroseconds / 1e6 >= cut.to - .03 || v.value.isCompleted;
    if (done && (v.value.isPlaying || v.value.isCompleted)) _again();
  }

  bool _turning = false;

  /// the end of what is kept: from its start again
  Future<void> _again() async {
    final v = player!;
    _turning = true;
    if (!loops) await v.pause();
    await v.seekTo(_time(cut.from));
    if (loops && !_gone && !_held) await v.play();
    _turning = false;
  }

  Future<void> toggle() async {
    final v = player;
    if (v == null) return;
    if (v.value.isPlaying) return v.pause();
    final now = v.value.position.inMicroseconds / 1e6;
    if (now < cut.from - .05 || now >= cut.to - .05) await v.seekTo(_time(cut.from));
    await v.play();
  }

  static Duration _time(double s) => Duration(microseconds: (s * 1e6).round());

  // ---- a finger on the strip ----

  /// the video stands still under the finger
  void hold() {
    if (_held) return;
    _held = true;
    _went = plays;
    player?.pause();
  }

  /// what is kept now; the video shows [see]
  void set(OcVideoCut to, {required double see}) {
    cut = to;
    show(see);
  }

  double? _shown, _want;
  bool _seeking = false;

  /// the picture at [s] seconds (one at a time: a fast finger would leave a queue of them)
  void show(double s) {
    _shown = s;
    _want = s;
    notifyListeners();
    if (!_seeking) unawaited(_seek());
  }

  Future<void> _seek() async {
    final v = player;
    if (v == null) return;
    _seeking = true;
    // (nothing is drawn at the very end of a video)
    while (_want != null && !_gone) {
      final s = math.min(_want!, math.max(0.0, _seconds - .08));
      _want = null;
      await v.seekTo(_time(s));
    }
    _seeking = false;
  }

  /// The finger is gone. [moved]: what is kept was changed, so it is seen from its start.
  Future<void> letGo({required bool moved}) async {
    if (!_held) return;
    if (moved) {
      onCut?.call(cut);
      _want = cut.from;
      if (!_seeking) await _seek();
    }
    _held = false;
    // (the line stays where it is put until the player is there)
    final v = player;
    if (_gone) return;
    if (v != null && _went) await v.play();
    _shown = null;
    if (!_gone) notifyListeners();
  }

  /// [to] by other means than a finger (a screen reader)
  void put(OcVideoCut to) {
    hold();
    cut = to;
    unawaited(letGo(moved: true));
    notifyListeners();
  }

  void mute(bool on) {
    cut = cut.withMute(on);
    player?.setVolume(on ? 0 : 1);
    onCut?.call(cut);
    notifyListeners();
  }

  /// the second at the left edge of the strip (a long video: it doesn't fit). Kept here: the strip goes away while something is
  /// drawn, and comes back as it was.
  double left = 0;

  // ---- the pictures of the strip ----
  final _frames = <int, MemoryImage?>{};
  final _wanted = <int>[];
  double _step = 0;
  bool _reading = false;

  ImageProvider? frame(int i) => _frames[i];

  /// the pictures [first] to [last] are seen, one every [step] seconds: read one after the other, those seen now first
  void need(int first, int last, double step) {
    if (step != _step) {
      _step = step;
      _frames.clear();
    }
    _wanted
      ..clear()
      ..addAll([for (var i = first; i <= last; i++) if (!_frames.containsKey(i)) i]);
    if (_wanted.isNotEmpty && !_reading) unawaited(_read());
  }

  Future<void> _read() async {
    _reading = true;
    final media = locator<MediaService>();
    while (_wanted.isNotEmpty && !_gone) {
      final i = _wanted.removeAt(0), step = _step;
      final got = await media.stripFrame(path, math.min((i + .5) * step, math.max(0, _seconds - .2)));
      if (_gone) return;
      if (step != _step) continue;
      _frames[i] = got == null || got.isEmpty ? null : MemoryImage(got);
      notifyListeners();
    }
    _reading = false;
  }

  @override
  void dispose() {
    _gone = true;
    player?.dispose();
    super.dispose();
  }
}

enum _Grip { start, end, middle }

/// What is kept of a video, over its picture, as in WhatsApp and Telegram: its pictures in a strip with a handle at both ends,
/// the sound on or off, and how long it is now.
///  - A handle dragged: the video shows that very picture; let go, the part that is left plays from its start.
///  - A finger between them: the video goes there. Of a long video the strip shows a part, and moves under the finger.
class OcVideoTrim extends StatefulWidget {
  const OcVideoTrim(this.video, {super.key});
  final OcVideoTrimmer video;

  static const height = 44.0;

  @override
  State<OcVideoTrim> createState() => _OcVideoTrimState();
}

class _OcVideoTrimState extends State<OcVideoTrim> with SingleTickerProviderStateMixin {
  static const _handle = 16.0;
  OcVideoTrimmer get v => widget.video;
  String _t(String k) => locator<ConfigService>().t(k);

  /// (the line over the strip is drawn again every frame while the video plays)
  late final Ticker _ticker;
  final _line = ValueNotifier(0);

  double get _left => v.left;
  set _left(double s) => v.left = s;

  /// how many seconds the strip shows
  double get _view => math.min(v.seconds, v.most * 1.25);
  double _width = 1;
  double get _perSecond => _width / _view;
  double _x(double s) => (s - _left) * _perSecond;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) => _line.value++);
    v.addListener(_changed);
    _changed();
  }

  VideoPlayerController? _heard;

  void _changed() {
    if (_heard != v.player) {
      _heard?.removeListener(_changed);
      _heard = v.player?..addListener(_changed);
    }
    if (v.plays && !_ticker.isActive) unawaited(_ticker.start());
    if (!v.plays && _ticker.isActive) _ticker.stop();
    _line.value++;
  }

  @override
  void dispose() {
    v.removeListener(_changed);
    _heard?.removeListener(_changed);
    _ticker.dispose();
    _line.dispose();
    super.dispose();
  }

  // ---- the finger ----
  int? _finger;
  _Grip _grip = _Grip.middle;
  double _off = 0, _downX = 0, _lastX = 0;
  bool _dragged = false;

  void _down(PointerDownEvent e) {
    if (_finger != null || v.seconds <= 0) return;
    _finger = e.pointer;
    final x = e.localPosition.dx - _handle, a = _x(v.cut.from) - _handle / 2, b = _x(v.cut.to) + _handle / 2;
    final toA = (x - a).abs(), toB = (x - b).abs();
    _grip = math.min(toA, toB) > 26 ? _Grip.middle : toA <= toB ? _Grip.start : _Grip.end;
    _off = _grip == _Grip.start ? x - _x(v.cut.from) : _grip == _Grip.end ? x - _x(v.cut.to) : 0;
    _downX = _lastX = x;
    _dragged = false;
    v.hold();
    if (_grip == _Grip.middle && _view >= v.seconds) _go(x);
    setState(() {});
  }

  void _go(double x) => v.show((_left + x / _perSecond).clamp(v.cut.from, v.cut.to));

  void _move(PointerEvent e) {
    if (e.pointer != _finger) return;
    final x = e.localPosition.dx - _handle;
    if (!_dragged && (x - _downX).abs() < 2) return;
    _dragged = true;
    switch (_grip) {
      case _Grip.start:
        final c = v.cut.startAt(_left + (x - _off) / _perSecond, whole: v.seconds, most: v.most);
        v.set(c, see: c.from);
        _follow(c.from);
      case _Grip.end:
        final c = v.cut.endAt(_left + (x - _off) / _perSecond, whole: v.seconds, most: v.most);
        v.set(c, see: c.to);
        _follow(c.to);
      case _Grip.middle when _view < v.seconds:
        final to = (_left - (x - _lastX) / _perSecond).clamp(0.0, v.seconds - _view), by = to - _left;
        _left = to;
        final c = v.cut.later(by);
        v.set(c, see: c.from);
      case _Grip.middle:
        _go(x);
    }
    _lastX = x;
  }

  /// (a handle at the edge of a strip that shows a part: the strip goes on)
  void _follow(double s) {
    if (_view >= v.seconds) return;
    final edge = _view * .04;
    if (s < _left + edge) _left = math.max(0, s - edge);
    if (s > _left + _view - edge) _left = math.min(v.seconds - _view, s + edge - _view);
  }

  void _up(PointerEvent e) {
    if (e.pointer != _finger) return;
    if (e is PointerUpEvent) _move(e);   // (a quick one: it is let go further than it was last seen)
    _finger = null;
    if (!_dragged && _grip == _Grip.middle && _view < v.seconds) _go(_downX);
    v.letGo(moved: _dragged && (_grip != _Grip.middle || _view < v.seconds));
    setState(() {});
  }

  // ---- what it looks like ----

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: v,
        builder: (context, _) {
          final quiet = v.cut.mute;
          return Row(children: [
            OcEditButton(
              key: const Key('trim-sound'),
              label: _t(quiet ? 'app.edit.soundOn' : 'app.edit.soundOff'),
              onTap: () => v.mute(!quiet),
              child: OcChange.pop(value: quiet, child: Icon(quiet ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: Colors.white, size: 23)),
            ),
            const SizedBox(width: OcSpace.s),
            Expanded(
              child: SizedBox(
                height: OcVideoTrim.height,
                child: v.seconds <= 0 ? null : LayoutBuilder(builder: (context, room) => _strip(context, math.max(1, room.maxWidth - 2 * _handle))),
              ),
            ),
            const SizedBox(width: OcSpace.s),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 36),
              child: Text(
                OcFormat.duration(v.cut.seconds),
                key: const Key('trim-length'),
                textAlign: TextAlign.end,
                style: OcType.meta.copyWith(color: Colors.white, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()], shadows: const [Shadow(blurRadius: 6, color: Colors.black87)]),
              ),
            ),
          ]);
        },
      );

  Widget _strip(BuildContext context, double width) {
    _width = width;
    _left = _left.clamp(0.0, v.seconds - _view);
    final many = math.max(4, (width / 40).round()), each = width / many, step = _view / many;
    final first = (_left / step).floor(), last = math.min(((_left + _view) / step).ceil() - 1, (v.seconds / step).ceil() - 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) v.need(first, last, step);
    });
    final a = _x(v.cut.from) + _handle, b = _x(v.cut.to) + _handle;
    const dim = ColoredBox(color: Color(0x99000000));
    return Listener(
      key: const Key('trim-strip'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: ColoredBox(
              color: const Color(0xFF2A2A2A),
              child: Stack(children: [
                for (var i = first; i <= last; i++)
                  Positioned(
                    key: ValueKey(i),
                    left: _handle + (i * step - _left) * _perSecond,
                    width: each + .5,
                    top: 0,
                    bottom: 0,
                    child: AnimatedOpacity(
                      opacity: v.frame(i) == null ? 0 : 1,
                      duration: context.motion(OcMotion.swap),
                      child: v.frame(i) == null ? null : Image(image: v.frame(i)!, fit: BoxFit.cover, gaplessPlayback: true),
                    ),
                  ),
                Positioned(left: 0, width: math.max(0, a - _handle / 2), top: 0, bottom: 0, child: dim),
                Positioned(left: b + _handle / 2, right: 0, top: 0, bottom: 0, child: dim),
              ]),
            ),
          ),
        ),
        // what is kept: a frame with a handle at both ends
        Positioned(
          left: a - _handle,
          width: b - a + 2 * _handle,
          top: 0,
          bottom: 0,
          child: const IgnorePointer(child: CustomPaint(painter: _FramePainter(_handle))),
        ),
        ValueListenableBuilder(
          valueListenable: _line,
          builder: (_, _, _) => Positioned(
            left: (_x(v.at) + _handle).clamp(a, math.max(a, b)) - 1.5,
            width: 3,
            top: 1,
            bottom: 1,
            child: IgnorePointer(
              child: AnimatedOpacity(
                // (a handle is held: the picture shown is the handle's)
                opacity: _finger != null && _grip != _Grip.middle ? 0 : 1,
                duration: context.motion(OcMotion.swap),
                child: const DecoratedBox(
                  key: Key('trim-line'),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.all(Radius.circular(2)), boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 3)]),
                ),
              ),
            ),
          ),
        ),
        _said('app.edit.trimStart', a - _handle / 2, v.cut.from, (s) => v.cut.startAt(s, whole: v.seconds, most: v.most), (c) => c.from),
        _said('app.edit.trimEnd', b + _handle / 2, v.cut.to, (s) => v.cut.endAt(s, whole: v.seconds, most: v.most), (c) => c.to),
      ]),
    );
  }

  /// a handle for a screen reader: a second further or back
  Widget _said(String label, double x, double at, OcVideoCut Function(double) to, double Function(OcVideoCut) read) => Positioned(
        left: x - 22,
        width: 44,
        top: 0,
        bottom: 0,
        child: Semantics(
          key: Key(label == 'app.edit.trimStart' ? 'trim-start' : 'trim-end'),
          container: true,
          slider: true,
          label: _t(label),
          value: OcFormat.duration(at),
          increasedValue: OcFormat.duration(read(to(at + 1))),
          decreasedValue: OcFormat.duration(read(to(at - 1))),
          onIncrease: () => v.put(to(at + 1)),
          onDecrease: () => v.put(to(at - 1)),
          child: const SizedBox.expand(),
        ),
      );
}

class _FramePainter extends CustomPainter {
  const _FramePainter(this.handle);
  final double handle;

  @override
  void paint(Canvas canvas, Size size) {
    final white = Paint()..color = Colors.white;
    final all = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8));
    final hole = RRect.fromRectAndRadius(Rect.fromLTRB(handle, 3, size.width - handle, size.height - 3), const Radius.circular(2));
    canvas.drawDRRect(all, hole, white);
    // (where to hold it)
    final grip = Paint()..color = const Color(0xFF6B6B6B);
    for (final x in [handle / 2, size.width - handle / 2]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, size.height / 2), width: 2.5, height: 15), const Radius.circular(2)), grip);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.handle != handle;
}
