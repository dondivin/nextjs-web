import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../models/photo_edit.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_edit_motion.dart';
import 'oc_pressable.dart';

/// C7 the edited photo: the picture cropped and turned, then the lines, texts and stickers over it. The same widget is
/// on screen and is what gets saved (wrap it in a RepaintBoundary). Placed items can be moved, pinched and turned when
/// [onMove] is given; [selected] shows a ✕ on that one. Things pop in and shrink away, and a new crop closes in;
/// [still] ends all of that at once (the picture is about to be saved).
class OcPhotoCanvas extends StatefulWidget {
  const OcPhotoCanvas({
    super.key,
    required this.image,
    required this.crop,
    required this.layers,
    this.selected,
    this.onSelect,
    this.onMove,
    this.onMoveEnd,
    this.onRemove,
    this.removeLabel = 'Remove',
    this.still = false,
  });

  final ui.Image image;
  final OcCrop crop;
  final List<OcLayer> layers;
  final OcPlaced? selected;
  final ValueChanged<OcPlaced?>? onSelect;

  /// a placed item moved / scaled / turned (the canvas changed it in place)
  final VoidCallback? onMove;

  /// the fingers let go of it
  final VoidCallback? onMoveEnd;
  final ValueChanged<OcPlaced>? onRemove;
  final String removeLabel;
  final bool still;

  /// width / height of the result
  static double aspectOf(ui.Image image, OcCrop crop) {
    final odd = crop.turns.isOdd;
    final tw = (odd ? image.height : image.width).toDouble(), th = (odd ? image.width : image.height).toDouble();
    return (crop.rect.width * tw) / (crop.rect.height * th);
  }

  /// the result's size in the picture's own pixels
  static Size pixelsOf(ui.Image image, OcCrop crop) {
    final odd = crop.turns.isOdd;
    final tw = (odd ? image.height : image.width).toDouble(), th = (odd ? image.width : image.height).toDouble();
    return Size(crop.rect.width * tw, crop.rect.height * th);
  }

  /// The cropped (and turned) picture as a PNG, its longest side at most [max] pixels (a profile photo).
  static Future<Uint8List?> encode(ui.Image image, OcCrop crop, {int max = 640}) async {
    final px = pixelsOf(image, crop);
    final k = math.min(1.0, max / math.max(px.width, px.height));
    final size = Size((px.width * k).roundToDouble(), (px.height * k).roundToDouble());
    final rec = ui.PictureRecorder();
    _PhotoPainter(image, crop, const []).paint(Canvas(rec), size);
    final out = await rec.endRecording().toImage(size.width.toInt(), size.height.toInt());
    final data = await out.toByteData(format: ui.ImageByteFormat.png);
    out.dispose();
    return data?.buffer.asUint8List();
  }

  @override
  State<OcPhotoCanvas> createState() => _OcPhotoCanvasState();
}

class _OcPhotoCanvasState extends State<OcPhotoCanvas> {
  /// what is drawn, in order: the layers, and those just removed until they have left
  final _shown = <OcLayer>[];
  final _leaving = <OcLayer>{};

  void _sync(bool still) {
    for (final l in _shown) {
      if (!widget.layers.contains(l)) _leaving.add(l);
    }
    for (final l in widget.layers) {
      if (!_shown.contains(l)) _shown.add(l);
    }
    if (still) {
      _shown.removeWhere(_leaving.contains);
      _leaving.clear();
    }
  }

  void _gone(OcLayer l) => setState(() {
        _leaving.remove(l);
        _shown.remove(l);
      });

  @override
  Widget build(BuildContext context) {
    _sync(widget.still || context.reduceMotion);
    return OcCropZoom(
      crop: widget.crop,
      still: widget.still,
      builder: (context, crop) => AspectRatio(
        aspectRatio: OcPhotoCanvas.aspectOf(widget.image, crop),
        child: LayoutBuilder(builder: (context, box) {
          final size = box.biggest;
          return Stack(clipBehavior: Clip.hardEdge, children: [
            Positioned.fill(child: CustomPaint(painter: _PhotoPainter(widget.image, crop, [for (final l in _shown) if (l is OcStroke && !_leaving.contains(l)) l]))),
            for (final l in _shown)
              if (l is OcPlaced)
                _placed(l, size)
              else if (l is OcStroke && _leaving.contains(l))
                // an undone line fades
                Positioned.fill(
                  key: ObjectKey(l),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 1, end: 0),
                    duration: OcMotion.swap,
                    onEnd: () => _gone(l),
                    builder: (_, o, line) => Opacity(opacity: o, child: line),
                    child: CustomPaint(painter: _StrokesPainter([l])),
                  ),
                ),
          ]);
        }),
      ),
    );
  }

  Widget _placed(OcPlaced l, Size size) {
    final w = widget;
    final Widget body = switch (l) {
      OcTextLayer t => _pill(t, size),
      OcStickerLayer s => Image.network(s.url, width: size.width * .28, height: size.width * .28, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.square(dimension: 40)),
      OcEmojiLayer e => Text(e.emoji, textScaler: TextScaler.noScaling, style: TextStyle(fontSize: size.width * .2, height: 1.15)),
      _ => const SizedBox.shrink(),
    };
    var start = (scale: l.scale, rotation: l.rotation);
    final on = w.onMove != null;
    return Positioned(
      key: ObjectKey(l),
      left: l.center.dx * size.width,
      top: l.center.dy * size.height,
      child: FractionalTranslation(
        translation: const Offset(-.5, -.5),
        child: OcPlop(
          leaving: _leaving.contains(l),
          still: w.still,
          onGone: () => _gone(l),
          child: GestureDetector(
            onTap: on ? () => w.onSelect?.call(l) : null,
            onScaleStart: on
                ? (_) {
                    start = (scale: l.scale, rotation: l.rotation);
                    w.onSelect?.call(l);
                  }
                : null,
            onScaleUpdate: on
                ? (d) {
                    l.center = Offset((l.center.dx + d.focalPointDelta.dx / size.width).clamp(0, 1), (l.center.dy + d.focalPointDelta.dy / size.height).clamp(0, 1));
                    l.scale = (start.scale * d.scale).clamp(.3, 5);
                    l.rotation = start.rotation + d.rotation;
                    w.onMove!();
                  }
                : null,
            onScaleEnd: on ? (_) => w.onMoveEnd?.call() : null,
            child: Stack(clipBehavior: Clip.none, children: [
              // (the room around it holds the ✕, so all of the ✕ can be tapped)
              Padding(padding: const EdgeInsets.all(14), child: Transform.rotate(angle: l.rotation, child: Transform.scale(scale: l.scale, child: body))),
              if (!w.still)
                Positioned(
                  right: 0,
                  top: 0,
                  child: OcSwap.grow(
                    resize: false,
                    child: on && identical(w.selected, l) && w.onRemove != null
                        ? OcPressable(
                            key: const ValueKey('remove'),
                            onTap: () => w.onRemove!(l),
                            label: w.removeLabel,
                            child: Container(width: 28, height: 28, decoration: const BoxDecoration(color: Colors.black87, shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 16, color: Colors.white)),
                          )
                        : null,
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _pill(OcTextLayer t, Size size) {
    const padding = EdgeInsets.symmetric(horizontal: 14, vertical: 8);
    final box = BoxDecoration(color: t.color, borderRadius: OcShapes.r(12), boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 8, offset: Offset(0, 2))]);
    final text = Text(t.text, style: OcType.heading.copyWith(fontSize: size.width * .055, color: t.color.computeLuminance() > .5 ? const Color(0xFF1B1B1B) : Colors.white));
    // a new colour flows in; saved: exactly the picked one
    return widget.still ? Container(padding: padding, decoration: box, child: text) : AnimatedContainer(duration: context.motion(OcMotion.colour), padding: padding, decoration: box, child: text);
  }
}

/// Only the picture, cropped and turned (no lines or items): fills its box, which should have
/// [OcPhotoCanvas.aspectOf] as its shape.
class OcCroppedPhoto extends StatelessWidget {
  const OcCroppedPhoto({super.key, required this.image, required this.crop});
  final ui.Image image;
  final OcCrop crop;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _PhotoPainter(image, crop, const []), size: Size.infinite);
}

class _PhotoPainter extends CustomPainter {
  _PhotoPainter(this.image, this.crop, this.strokes);
  final ui.Image image;
  final OcCrop crop;
  final List<OcStroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final odd = crop.turns.isOdd;
    final tw = (odd ? image.height : image.width).toDouble(), th = (odd ? image.width : image.height).toDouble();
    final k = size.width / (crop.rect.width * tw);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(-crop.rect.left * tw * k, -crop.rect.top * th * k);
    canvas.scale(k);
    switch (crop.turns % 4) {
      case 1:
        canvas.translate(tw, 0);
        canvas.rotate(math.pi / 2);
      case 2:
        canvas.translate(tw, th);
        canvas.rotate(math.pi);
      case 3:
        canvas.translate(0, th);
        canvas.rotate(-math.pi / 2);
    }
    canvas.drawImage(image, Offset.zero, Paint()..filterQuality = FilterQuality.high);
    canvas.restore();
    _StrokesPainter(strokes).paint(canvas, size);
  }

  @override
  bool shouldRepaint(covariant _PhotoPainter old) => true;
}

/// the lines drawn with a finger
class _StrokesPainter extends CustomPainter {
  _StrokesPainter(this.strokes);
  final List<OcStroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      if (s.points.isEmpty) continue;
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = s.width * size.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = Path()..moveTo(s.points.first.dx * size.width, s.points.first.dy * size.height);
      for (final p in s.points.skip(1)) {
        path.lineTo(p.dx * size.width, p.dy * size.height);
      }
      if (s.points.length == 1) path.lineTo(s.points.first.dx * size.width + .1, s.points.first.dy * size.height);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StrokesPainter old) => true;
}

/// The colour dots under the photo (draw, text): white, sky, the brand red, gold, green, black.
class OcColorDots extends StatelessWidget {
  const OcColorDots({super.key, required this.colors, required this.selected, required this.onPick, required this.labelOf});

  final List<Color> colors;
  final Color selected;
  final ValueChanged<Color> onPick;
  final String Function(Color) labelOf;

  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final c in colors)
          OcPressable(
            onTap: () => onPick(c),
            selected: c == selected,
            label: labelOf(c),
            child: OcColorDot(color: c, on: c == selected),
          ),
      ]);
}

/// One colour to pick; the picked one swells a little and gets a thick ring.
class OcColorDot extends StatelessWidget {
  const OcColorDot({super.key, required this.color, required this.on, this.size = 36, this.ring = Colors.white38, this.margin = const EdgeInsets.symmetric(horizontal: 4)});

  final Color color;
  final bool on;
  final double size;

  /// the thin ring of one that isn't picked
  final Color ring;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) => Padding(
        padding: margin,
        child: AnimatedScale(
          scale: on ? 1.12 : 1,
          duration: context.motion(OcMotion.pop),
          curve: OcMotion.springy,
          child: AnimatedContainer(
            duration: context.motion(OcMotion.swap),
            width: size,
            height: size,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: on ? Colors.white : ring, width: on ? 3 : 1.5)),
          ),
        ),
      );
}
