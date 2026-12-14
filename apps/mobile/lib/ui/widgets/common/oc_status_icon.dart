import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';

/// The big round icon of a state screen (A2 clock, A2n no network, A7 envelope). [waiting] adds two rings that
/// spread out (A7 "We're checking it"; still when the phone asks for less motion).
class OcStatusIcon extends StatefulWidget {
  const OcStatusIcon({super.key, required this.icon, this.waiting = false, this.color});

  final IconData icon;
  final bool waiting;

  /// default: the action colour
  final Color? color;

  @override
  State<OcStatusIcon> createState() => _OcStatusIconState();
}

class _OcStatusIconState extends State<OcStatusIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.waiting && !context.reduceMotion ? _c.repeat() : _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final size = widget.waiting ? 110.0 : 84.0;
    final disc = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: p.card, shape: BoxShape.circle, boxShadow: const [BoxShadow(offset: Offset(0, 10), blurRadius: 30, color: Color(0x14000000))]),
      child: Icon(widget.icon, size: widget.waiting ? 42 : 36, color: widget.color ?? p.action),
    );
    if (!widget.waiting) return ExcludeSemantics(child: disc);
    Widget ring(double shift) => AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = (_c.value + shift) % 1;
            return Transform.scale(
              scale: 1 + .45 * OcMotion.curve.transform(t),
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: p.action.withValues(alpha: (1 - t) * .8), width: 2)),
              ),
            );
          },
        );
    return ExcludeSemantics(
      child: SizedBox.square(dimension: size * 1.5, child: Stack(alignment: Alignment.center, children: [ring(0), ring(.5), disc])),
    );
  }
}
