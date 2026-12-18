import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../models/photo_edit.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';

/// C7 the edited photo: the picture cropped and turned, then the lines, texts and stickers over it. The same widget is
/// on screen and is what gets saved (wrap it in a RepaintBoundary). Placed items can be moved, pinched and turned when
/// [onMove] is given; [selected] shows a ✕ on that one.
class OcPhotoCanvas extends StatelessWidget {
  const OcPhotoCanvas({
    super.key,
    required this.image,
    required this.crop,
    required this.layers,
    this.selected,
    this.onSelect,
    this.onMove,
    this.onRemove,
    this.removeLabel = 'Remove',
  });

  final ui.Image image;
  final OcCrop crop;
  final List<OcLayer> layers;
  final OcPlaced? selected;
  final ValueChanged<OcPlaced?>? onSelect;

  /// a placed item moved / scaled / turned (the canvas changed it in place)
  final VoidCallback? onMove;
  final ValueChanged<OcPlaced>? onRemove;
  final String removeLabel;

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
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: aspectOf(image, crop),
        child: LayoutBuilder(builder: (context, box) {
          final size = box.biggest;
          return Stack(clipBehavior: Clip.hardEdge, children: [
            Positioned.fill(child: CustomPaint(painter: _PhotoPainter(image, crop, [for (final l in layers) if (l is OcStroke) l]))),
            for (final l in layers)
              if (l is OcPlaced) _placed(context, l, size),
          ]);
        }),
      );

  Widget _placed(BuildContext context, OcPlaced l, Size size) {
    final Widget body = switch (l) {
      OcTextLayer t => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: t.color, borderRadius: OcShapes.r(12), boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 8, offset: Offset(0, 2))]),
          child: Text(t.text, style: OcType.heading.copyWith(fontSize: size.width * .055, color: t.color.computeLuminance() > .5 ? const Color(0xFF1B1B1B) : Colors.white)),
        ),
      OcStickerLayer s => Image.network(s.url, width: size.width * .28, height: size.width * .28, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.square(dimension: 40)),
      _ => const SizedBox.shrink(),
    };
    var start = (scale: l.scale, rotation: l.rotation);
    final item = Transform.rotate(angle: l.rotation, child: Transform.scale(scale: l.scale, child: body));
    return Positioned(
      left: l.center.dx * size.width,
      top: l.center.dy * size.height,
      child: FractionalTranslation(
        translation: const Offset(-.5, -.5),
        child: onMove == null
            ? item
            : GestureDetector(
                onTap: () => onSelect?.call(l),
                onScaleStart: (_) {
                  start = (scale: l.scale, rotation: l.rotation);
                  onSelect?.call(l);
                },
                onScaleUpdate: (d) {
                  l.center = Offset((l.center.dx + d.focalPointDelta.dx / size.width).clamp(0, 1), (l.center.dy + d.focalPointDelta.dy / size.height).clamp(0, 1));
                  l.scale = (start.scale * d.scale).clamp(.3, 5);
                  l.rotation = start.rotation + d.rotation;
                  onMove!();
                },
                child: Stack(clipBehavior: Clip.none, children: [
                  item,
                  if (identical(selected, l) && onRemove != null)
                    Positioned(
                      right: -14,
                      top: -14,
                      child: OcPressable(
                        onTap: () => onRemove!(l),
                        label: removeLabel,
                        child: Container(width: 28, height: 28, decoration: const BoxDecoration(color: Colors.black87, shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 16, color: Colors.white)),
                      ),
                    ),
                ]),
              ),
      ),
    );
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
  bool shouldRepaint(covariant _PhotoPainter old) => true;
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
            child: Container(
              width: 36,
              height: 36,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: c == selected ? Colors.white : Colors.white38, width: c == selected ? 3 : 1.5)),
            ),
          ),
      ]);
}
