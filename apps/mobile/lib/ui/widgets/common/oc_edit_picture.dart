import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../models/photo_edit.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_edit_motion.dart';
import 'oc_pressable.dart';

/// The colours of the pen and of the text (as WhatsApp's: white, black, then bright ones), with the text that names each.
const ocEditColors = <(Color, String)>[
  (Color(0xFFFFFFFF), 'app.edit.color1'),
  (Color(0xFF000000), 'app.edit.color6'),
  (Color(0xFFE5484D), 'app.edit.color3'),
  (Color(0xFFF76B15), 'app.edit.color7'),
  (Color(0xFFFFC53D), 'app.edit.color4'),
  (Color(0xFF46A758), 'app.edit.color5'),
  (Color(0xFF0090FF), 'app.edit.color2'),
  (Color(0xFF8E4EC6), 'app.edit.color8'),
  (Color(0xFFD6409F), 'app.edit.color9'),
];

/// black or white, whichever reads on [c]
Color ocReadableOn(Color c) => c.computeLuminance() > .55 ? Colors.black : Colors.white;

/// The photo or video being edited: how it is cropped, what was put on it. The photo editor and the story editor each have
/// one; `OcMediaEditor` changes it, [OcEditPicture] shows it, [take] saves it.
class OcEditBoard extends ChangeNotifier {
  OcEditBoard({this.size = const Size(3, 4)});

  /// the picture's own size, in pixels (a video: its shape is enough)
  Size size;
  OcCrop crop = const OcCrop();
  final items = <OcPlaced>[];
  final strokes = <OcStroke>[];

  /// what was added, in order (for Undo)
  final _done = <Object>[];

  bool get edited => items.isNotEmpty || strokes.isNotEmpty || !crop.isNone;
  bool get canUndo => _done.isNotEmpty;

  /// it is being saved: everything on it stands in its last place
  bool still = false;

  /// the crop page has the picture: it isn't shown here meanwhile
  bool away = false;

  void changed() => notifyListeners();

  void add(OcPlaced l) {
    items.add(l);
    _done.add(l);
    notifyListeners();
  }

  void draw(OcStroke s) {
    strokes.add(s);
    _done.add(s);
    notifyListeners();
  }

  void remove(OcPlaced l) {
    items.remove(l);
    _done.remove(l);
    notifyListeners();
  }

  /// the last thing added goes
  void undo() {
    if (_done.isEmpty) return;
    final last = _done.removeLast();
    last is OcStroke ? strokes.remove(last) : items.remove(last);
    notifyListeners();
  }

  /// what is touched comes on top
  void raise(OcPlaced l) {
    if (items.isEmpty || items.last == l) return;
    items
      ..remove(l)
      ..add(l);
    notifyListeners();
  }

  void setCrop(OcCrop c) {
    crop = c;
    notifyListeners();
  }

  void setAway(bool v) {
    if (away == v) return;
    away = v;
    notifyListeners();
  }

  /// the picture with what is on it, and only what is on it
  final wholeKey = GlobalKey(), overKey = GlobalKey();

  /// The finished picture as PNG, [width] pixels wide (never smaller than on screen, its longest side at most 2048);
  /// [over]: only what was put on it, see-through (for a video). It stays [still] until [release].
  Future<({Uint8List png, int width, int height})?> take({required double width, bool over = false}) async {
    still = true;
    notifyListeners();
    await WidgetsBinding.instance.endOfFrame;
    final box = (over ? overKey : wholeKey).currentContext?.findRenderObject();
    if (box is! RenderRepaintBoundary) return null;
    final most = 2048 / box.size.longestSide;
    final image = await box.toImage(pixelRatio: (width / box.size.width).clamp(1.0, math.max(1.0, most)));
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final out = data == null ? null : (png: data.buffer.asUint8List(), width: image.width, height: image.height);
    image.dispose();
    return out;
  }

  void release() {
    still = false;
    notifyListeners();
  }
}

/// The cropped (and turned) picture alone as a PNG, its longest side at most [max] pixels (a profile photo).
Future<Uint8List?> ocCropped(ui.Image image, OcCrop crop, {int max = 640}) async {
  final px = Size(image.width.toDouble(), image.height.toDouble()), kept = crop.kept(px);
  final k = math.min(1.0, max / kept.longestSide);
  final out = Size((kept.width * k).roundToDouble(), (kept.height * k).roundToDouble());
  final rec = ui.PictureRecorder();
  final place = OcEditPlace(picture: px, crop: crop, shown: Offset.zero & out);
  final canvas = Canvas(rec)
    ..clipRect(Offset.zero & out)
    ..transform(place.matrix.storage);
  canvas.drawImageRect(image, Offset.zero & px, Offset.zero & place.whole, Paint()..filterQuality = FilterQuality.high);
  final done = await rec.endRecording().toImage(out.width.toInt(), out.height.toInt());
  final data = await done.toByteData(format: ui.ImageByteFormat.png);
  done.dispose();
  return data?.buffer.asUint8List();
}

/// A photo or video with what was put on it, cropped and turned: fills its box, which has the shape of the crop. [base] is
/// the whole picture (it is stretched over it). Things pop in and shrink away; a board that is `still` ends all that at once.
class OcEditPicture extends StatefulWidget {
  const OcEditPicture({super.key, required this.board, required this.base, this.crop, this.hidden, this.overBin, this.keys, this.still = false});

  final OcEditBoard board;
  final Widget base;

  /// another crop than the board's (the crop page shows all of the picture)
  final OcCrop? crop;

  /// typed again right now: not on the picture meanwhile
  final OcPlaced? hidden;

  /// held over the bin: it gets small, ready to fall in
  final OcPlaced? overBin;

  /// (the editor: to know how big each thing is, and to save the picture)
  final Map<OcPlaced, GlobalKey>? keys;
  final bool still;

  @override
  State<OcEditPicture> createState() => _OcEditPictureState();
}

class _OcEditPictureState extends State<OcEditPicture> {
  /// what is shown, in order: what is on it, and what was just taken away until it has left
  final _items = <OcPlaced>[], _lines = <OcStroke>[];
  final _leaving = <Object>{}, _fell = <Object>{};

  @override
  void didUpdateWidget(OcEditPicture old) {
    super.didUpdateWidget(old);
    final l = old.overBin;
    if (l != null && widget.overBin == null && !b.items.contains(l)) _fell.add(l);   // (in the bin: it stays small while it goes)
  }

  OcEditBoard get b => widget.board;
  bool get _still => widget.still || b.still;

  void _sync() {
    void one<T extends Object>(List<T> shown, List<T> now) {
      final gone = [for (final x in shown) if (!now.contains(x)) x];
      _leaving
        ..addAll(gone)
        ..removeWhere(now.contains);
      shown
        ..clear()
        ..addAll(now)
        ..addAll(gone);
    }

    one(_items, b.items);
    one(_lines, b.strokes);
    if (_still || context.reduceMotion) {
      _items.removeWhere(_leaving.contains);
      _lines.removeWhere(_leaving.contains);
      _leaving.clear();
    }
  }

  void _gone(Object x) => setState(() {
        _leaving.remove(x);
        _fell.remove(x);
        _items.remove(x);
        _lines.remove(x);
      });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: b,
        builder: (context, _) {
          _sync();
          return ClipRect(
            child: RepaintBoundary(
              key: widget.keys == null ? null : b.wholeKey,
              child: LayoutBuilder(builder: (context, box) {
                final place = OcEditPlace(picture: b.size, crop: widget.crop ?? b.crop, shown: Offset.zero & box.biggest);
                return Stack(clipBehavior: Clip.none, children: [
                  _over(place, widget.base),
                  Positioned.fill(
                    child: RepaintBoundary(
                      key: widget.keys == null ? null : b.overKey,
                      child: Stack(clipBehavior: Clip.none, children: [_over(place, _content(place))]),
                    ),
                  ),
                ]);
              }),
            ),
          );
        },
      );

  /// [child] laid over the whole picture, where the crop puts it
  Widget _over(OcEditPlace place, Widget child) => Positioned(
        left: 0,
        top: 0,
        width: place.whole.width,
        height: place.whole.height,
        child: Transform(transform: place.matrix, child: child),
      );

  Widget _content(OcEditPlace place) {
    final area = place.whole;
    return Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
      CustomPaint(painter: OcStrokesPainter([for (final s in _lines) if (!_leaving.contains(s)) s])),
      for (final s in _lines)
        if (_leaving.contains(s))
          // an undone line fades
          TweenAnimationBuilder<double>(
            key: ObjectKey(s),
            tween: Tween(begin: 1, end: 0),
            duration: OcMotion.swap,
            onEnd: () => _gone(s),
            builder: (_, o, line) => Opacity(opacity: o, child: line),
            child: CustomPaint(painter: OcStrokesPainter([s])),
          ),
      for (final l in _items)
        Positioned(
          key: ObjectKey(l),
          left: l.at.dx * area.width,
          top: l.at.dy * area.height,
          child: FractionalTranslation(
            translation: const Offset(-.5, -.5),
            child: Visibility(
              visible: l != widget.hidden,
              maintainState: true,
              maintainAnimation: true,
              maintainSize: true,
              child: Transform.rotate(
                angle: l.turn,
                child: Transform.scale(
                  scale: l.scale,
                  child: OcPlop(
                    leaving: _leaving.contains(l),
                    still: _still,
                    onGone: () => _gone(l),
                    child: AnimatedScale(
                      scale: l == widget.overBin || _fell.contains(l) ? .35 : 1,
                      duration: context.motion(OcMotion.swap),
                      curve: OcMotion.curve,
                      child: KeyedSubtree(key: widget.keys?.putIfAbsent(l, GlobalKey.new), child: OcEditItem(l, width: area.width)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// One thing on a picture [width] points wide, at its own size.
class OcEditItem extends StatelessWidget {
  const OcEditItem(this.item, {super.key, required this.width});
  final OcPlaced item;
  final double width;

  /// the letters of a text on a picture [width] wide
  static double letters(double width) => width * .075;

  /// a longer line breaks
  static double line(double width) => width * .76;

  @override
  Widget build(BuildContext context) => switch (item) {
        OcTextLayer t => ConstrainedBox(constraints: BoxConstraints(maxWidth: line(width)), child: OcEditText(t, size: letters(width) * t.size)),
        OcStickerLayer s => Image.network(s.url, width: width * .32, height: width * .32, fit: BoxFit.contain, errorBuilder: (_, _, _) => SizedBox.square(dimension: width * .32)),
        OcEmojiLayer e => Text(e.emoji, textScaler: TextScaler.noScaling, style: TextStyle(fontSize: width * .22, height: 1.15)),
        _ => const SizedBox.shrink(),
      };
}

/// The typed words as they look on the picture. While typing, the field takes the same [style] and [box].
class OcEditText extends StatelessWidget {
  const OcEditText(this.layer, {super.key, required this.size});
  final OcTextLayer layer;
  final double size;

  static TextStyle style(OcTextLayer l, double size) => OcType.story(l.font, size).copyWith(
        color: l.boxed ? ocReadableOn(l.color) : l.color,
        shadows: l.boxed ? null : [Shadow(color: Colors.black.withValues(alpha: .45), blurRadius: size * .2)],
      );
  static EdgeInsets padding(double size) => EdgeInsets.symmetric(horizontal: size * .4, vertical: size * .2);
  static BoxDecoration box(OcTextLayer l, double size) => BoxDecoration(color: l.color.withValues(alpha: l.boxed ? 1 : 0), borderRadius: BorderRadius.circular(size * .34));

  @override
  Widget build(BuildContext context) => Container(
        padding: padding(size),
        decoration: box(layer, size),
        child: Text(layer.text, textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: style(layer, size)),
      );
}

/// The lines drawn with a finger, their corners rounded.
class OcStrokesPainter extends CustomPainter {
  OcStrokesPainter(this.strokes) : _length = strokes.fold(0, (n, s) => n + s.points.length);
  final List<OcStroke> strokes;
  final int _length;

  @override
  void paint(Canvas canvas, Size size) {
    Offset at(Offset p) => Offset(p.dx * size.width, p.dy * size.height);
    for (final s in strokes) {
      if (s.points.isEmpty) continue;
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = s.width * size.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final p = [for (final x in s.points) at(x)];
      if (p.length == 1) {
        canvas.drawPoints(ui.PointMode.points, p, paint);
        continue;
      }
      // (through the middle of every two points: no corners however fast the finger went)
      final path = Path()..moveTo(p.first.dx, p.first.dy);
      for (var i = 1; i < p.length - 1; i++) {
        final mid = (p[i] + p[i + 1]) / 2;
        path.quadraticBezierTo(p[i].dx, p[i].dy, mid.dx, mid.dy);
      }
      path.lineTo(p.last.dx, p.last.dy);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(OcStrokesPainter old) => old._length != _length || old.strokes.length != strokes.length;
}

/// The row of colours of the pen and of the text; it slides when they don't all fit.
class OcColorDots extends StatelessWidget {
  const OcColorDots({super.key, required this.selected, required this.onPick, required this.t});

  final Color selected;
  final ValueChanged<Color> onPick;
  final String Function(String key) t;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        child: Center(
          child: ListView(
            scrollDirection: Axis.horizontal,
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(horizontal: OcSpace.s),
            children: [
              for (final (c, name) in ocEditColors)
                OcPressable(
                  key: Key('colour-$name'),
                  onTap: () => onPick(c),
                  selected: c == selected,
                  label: t(name),
                  child: SizedBox(width: 40, height: 48, child: Center(child: OcColorDot(color: c, on: c == selected))),
                ),
            ],
          ),
        ),
      );
}

/// One colour to pick; the picked one swells a little and gets a thick ring.
class OcColorDot extends StatelessWidget {
  const OcColorDot({super.key, required this.color, required this.on, this.size = 28});

  final Color color;
  final bool on;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedScale(
        scale: on ? 1.15 : 1,
        duration: context.motion(OcMotion.pop),
        curve: OcMotion.springy,
        child: AnimatedContainer(
          duration: context.motion(OcMotion.swap),
          width: size,
          height: size,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: on ? Colors.white : Colors.white54, width: on ? 3.5 : 1.5)),
        ),
      );
}
