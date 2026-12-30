import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/oc_edit_motion.dart';

/// Something put on a photo or video in the story editor: a text or an emoji sticker. Where it is ([at], a fraction of
/// the picture, its centre), how big ([scale]) and how turned ([turn], radians) change with the fingers.
class OcStoryLayer {
  OcStoryLayer.text({required this.text, required this.color, this.font = 'sans', this.boxed = false}) : emoji = false;
  OcStoryLayer.emoji(this.text)
      : emoji = true,
        color = Colors.white,
        font = 'sans',
        boxed = false;

  final bool emoji;
  String text;
  Color color;
  String font;

  /// text on a coloured box (the text takes black or white, whichever reads)
  bool boxed;
  Offset at = const Offset(.5, .5);
  double scale = 1, turn = 0;
}

/// One line drawn with the finger: its points are fractions of the picture, its width a fraction of its width.
class OcStroke {
  OcStroke(this.color, this.width);
  final Color color;
  final double width;
  final List<Offset> points = [];
}

/// The colours of the pens and of the text (WhatsApp-like: white, black, then bright ones).
const ocStoryColors = [
  Color(0xFFFFFFFF),
  Color(0xFF000000),
  Color(0xFFE5484D),
  Color(0xFFF76B15),
  Color(0xFFFFC53D),
  Color(0xFF46A758),
  Color(0xFF0090FF),
  Color(0xFF8E4EC6),
  Color(0xFFD6409F),
];

/// black or white, whichever reads on [c]
Color ocReadableOn(Color c) => c.computeLuminance() > .55 ? Colors.black : Colors.white;

/// How a text layer looks (the editor while typing and on the picture use the same).
Widget ocStoryText(OcStoryLayer l, {double size = 30}) {
  final style = OcType.story(l.font, size);
  if (l.boxed) {
    return DecoratedBox(
      decoration: BoxDecoration(color: l.color, borderRadius: BorderRadius.circular(10)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(l.text, textAlign: TextAlign.center, style: style.copyWith(color: ocReadableOn(l.color))),
      ),
    );
  }
  return Text(
    l.text,
    textAlign: TextAlign.center,
    style: style.copyWith(color: l.color, shadows: [Shadow(color: Colors.black.withValues(alpha: .45), blurRadius: 6)]),
  );
}

/// The drawn lines.
class OcStrokesPainter extends CustomPainter {
  OcStrokesPainter(this.strokes, {this.version = 0});
  final List<OcStroke> strokes;

  /// changes when a line grows (the list is the same object)
  final int version;

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = s.width * size.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (s.points.length == 1) {
        canvas.drawPoints(ui.PointMode.points, [Offset(s.points.first.dx * size.width, s.points.first.dy * size.height)], paint);
        continue;
      }
      final path = Path();
      for (var i = 0; i < s.points.length; i++) {
        final p = Offset(s.points[i].dx * size.width, s.points[i].dy * size.height);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(OcStrokesPainter old) => old.version != version || old.strokes != strokes;
}

/// One layer on the picture: drag it, pinch it bigger or smaller, turn it with two fingers; tap a text to change it.
/// [onMoving] tells where the finger is (global) while it moves, null when it lets go.
class OcStoryLayerView extends StatefulWidget {
  const OcStoryLayerView({super.key, required this.layer, required this.area, this.onTap, required this.onMoving, required this.onDropped, this.enabled = true, this.overBin = false, this.still = false});

  final OcStoryLayer layer;

  /// the size of the picture
  final Size area;
  final VoidCallback? onTap;
  final ValueChanged<Offset?> onMoving;

  /// let go at [Offset] (global)
  final ValueChanged<Offset> onDropped;
  final bool enabled;

  /// held over the bin: it gets small, ready to fall in
  final bool overBin;

  /// the picture is being saved: it stands in its last place
  final bool still;

  @override
  State<OcStoryLayerView> createState() => _OcStoryLayerViewState();
}

class _OcStoryLayerViewState extends State<OcStoryLayerView> {
  double _scale0 = 1, _turn0 = 0;
  Offset _last = Offset.zero;

  OcStoryLayer get l => widget.layer;

  @override
  Widget build(BuildContext context) {
    final w = widget.area.width;
    final child = l.emoji ? Text(l.text, style: TextStyle(fontSize: w * .17)) : ConstrainedBox(constraints: BoxConstraints(maxWidth: w * .86), child: ocStoryText(l, size: w * .075));
    return Positioned(
      left: l.at.dx * widget.area.width,
      top: l.at.dy * widget.area.height,
      child: FractionalTranslation(
        translation: const Offset(-.5, -.5),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.enabled ? widget.onTap : null,
          onScaleStart: widget.enabled
              ? (d) {
                  _scale0 = l.scale;
                  _turn0 = l.turn;
                  _last = d.focalPoint;
                }
              : null,
          onScaleUpdate: widget.enabled
              ? (d) {
                  setState(() {
                    final move = d.focalPoint - _last;
                    _last = d.focalPoint;
                    l.at = Offset((l.at.dx + move.dx / widget.area.width).clamp(0, 1), (l.at.dy + move.dy / widget.area.height).clamp(0, 1));
                    l.scale = (_scale0 * d.scale).clamp(.3, 6);
                    l.turn = _turn0 + d.rotation;
                  });
                  widget.onMoving(d.focalPoint);
                }
              : null,
          onScaleEnd: widget.enabled
              ? (_) {
                  widget.onMoving(null);
                  widget.onDropped(_last);
                }
              : null,
          child: OcPlop(
            still: widget.still,
            child: AnimatedScale(
              scale: widget.overBin ? .35 : 1,
              duration: context.motion(OcMotion.swap),
              curve: OcMotion.curve,
              child: Transform.rotate(
                angle: l.turn,
                child: Transform.scale(scale: l.scale, child: Padding(padding: const EdgeInsets.all(8), child: child)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
