import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';

/// One thing turning into another in the same place (a number, a word, a symbol): the old one fades out while the new
/// one fades in, or pops in with [OcChange.pop]. Say what it shows now in [value]: it moves when that changes. At once
/// when the phone asks for less motion.
class OcChange extends StatelessWidget {
  const OcChange({super.key, required this.value, required this.child, this.alignment = AlignmentDirectional.center}) : _pop = false;
  const OcChange.pop({super.key, required this.value, required this.child, this.alignment = AlignmentDirectional.center}) : _pop = true;

  final Object? value;
  final Widget child;
  final AlignmentGeometry alignment;
  final bool _pop;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: context.motion(OcMotion.swap),
        reverseDuration: context.motion(OcMotion.leave),
        switchInCurve: OcMotion.curve,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, t) => FadeTransition(opacity: t, child: _pop ? ScaleTransition(scale: Tween(begin: .6, end: 1.0).animate(t), child: child) : child),
        // (what leaves is no longer said or tapped)
        layoutBuilder: (now, before) => Stack(alignment: alignment, children: [for (final b in before) ExcludeSemantics(child: IgnorePointer(child: b)), ?now]),
        child: KeyedSubtree(key: ValueKey(value), child: child),
      );
}

/// The mark at the end of a row that is picked or not: a ring that turns into a tick (a square one when several can be
/// chosen of a few, [square]).
class OcMark extends StatelessWidget {
  const OcMark(this.on, {super.key, this.square = false, this.size = 24, this.color, this.offColor});

  final bool on, square;
  final double size;

  /// default: the action colour, and soft ink when off
  final Color? color, offColor;

  @override
  Widget build(BuildContext context) => OcChange.pop(
        value: on,
        child: Icon(
          square ? (on ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded) : (on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded),
          size: size,
          color: on ? color ?? context.oc.action : offColor ?? context.oc.inkSoft,
        ),
      );
}

/// Rings going out from [child] while something is really going on ([live]: looking for the place, waiting for an
/// answer). Still when the phone asks for less motion, and when it is over.
class OcPulse extends StatefulWidget {
  const OcPulse({super.key, required this.child, this.live = true, this.size = 112});

  final Widget child;
  final bool live;
  final double size;

  @override
  State<OcPulse> createState() => _OcPulseState();
}

class _OcPulseState extends State<OcPulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: OcMotion.live);

  void _look() {
    if (widget.live && !context.reduceMotion) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _look();
  }

  @override
  void didUpdateWidget(OcPulse old) {
    super.didUpdateWidget(old);
    _look();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.size,
        child: RepaintBoundary(child: CustomPaint(painter: _Rings(_c, widget.live ? context.oc.action : const Color(0x00000000)), child: Center(child: widget.child))),
      );
}

class _Rings extends CustomPainter {
  _Rings(this.t, this.color) : super(repaint: t);
  final Animation<double> t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final far = size.shortestSide / 2;
    for (final start in const [0.0, .5]) {
      final x = (t.value + start) % 1;
      canvas.drawCircle(size.center(Offset.zero), far * (.45 + .55 * x), Paint()..color = color.withValues(alpha: color.a * .18 * (1 - x)));
    }
  }

  @override
  bool shouldRepaint(_Rings old) => old.color != color;
}
