import 'package:flutter/material.dart';

import '../../common/theme/oc_type.dart';

/// The OddsClub mark: a speech bubble with "1:1" (design A1, A3; drawn from its 32 × 32 SVG), and the word next to it.
class OcLogo extends StatelessWidget {
  const OcLogo({super.key, this.size = 32, required this.bubble, required this.marks, this.word, this.wordColor, this.wordSize, this.label = 'OddsClub'});

  final double size;
  final Color bubble;
  final Color marks;

  /// the name next to the mark (A3 header) or under it (A1)
  final String? word;
  final Color? wordColor;
  final double? wordSize;
  final String label;

  @override
  Widget build(BuildContext context) {
    final mark = CustomPaint(size: Size.square(size), painter: _Mark(bubble, marks));
    if (word == null) return Semantics(label: label, image: true, child: mark);
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        mark,
        SizedBox(width: size * .25),
        Flexible(child: Text(word!, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.score(wordSize ?? size * .7).copyWith(color: wordColor ?? bubble, height: .9))),
      ]),
    );
  }
}

class _Mark extends CustomPainter {
  _Mark(this.bubble, this.marks);
  final Color bubble, marks;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32);
    // M16 3C8.3 3 3 8.2 3 15c0 6.8 5.3 12 13 12h1.5l5.5 4v-6C27 22.6 29 19 29 15 29 8.2 23.7 3 16 3Z
    final b = Path()
      ..moveTo(16, 3)
      ..cubicTo(8.3, 3, 3, 8.2, 3, 15)
      ..cubicTo(3, 21.8, 8.3, 27, 16, 27)
      ..lineTo(17.5, 27)
      ..lineTo(23, 31)
      ..lineTo(23, 25)
      ..cubicTo(27, 22.6, 29, 19, 29, 15)
      ..cubicTo(29, 8.2, 23.7, 3, 16, 3)
      ..close();
    canvas.drawPath(b, Paint()..color = bubble);
    final line = Paint()
      ..color = marks
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(10, 10.5), const Offset(10, 19.5), line);
    canvas.drawLine(const Offset(22, 10.5), const Offset(22, 19.5), line);
    final dot = Paint()..color = marks;
    canvas.drawCircle(const Offset(16, 12), 1.9, dot);
    canvas.drawCircle(const Offset(16, 18), 1.9, dot);
  }

  @override
  bool shouldRepaint(_Mark old) => old.bubble != bubble || old.marks != marks;
}
