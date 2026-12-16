import 'package:flutter/widgets.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';

/// A piece of a screen arriving: it fades in while it rises [OcMotion.arriveRise], over [OcMotion.arrive]. Pieces of
/// one screen pass their place in [index] (0, 1, 2…) and arrive one after another, [OcMotion.arriveStagger] apart.
/// Plays once, when it first appears. No motion at all when the phone asks to reduce motion. Nothing waits on a timer.
class OcArrive extends StatefulWidget {
  const OcArrive({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  State<OcArrive> createState() => _OcArriveState();
}

class _OcArriveState extends State<OcArrive> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _t;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final wait = OcMotion.arriveStagger * widget.index;
    final total = OcMotion.arrive + wait;
    _c = AnimationController(vsync: this, duration: total);
    _t = CurvedAnimation(
      parent: _c,
      curve: Interval(wait.inMilliseconds / total.inMilliseconds, 1, curve: OcMotion.curve),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    child: widget.child,
    builder: (context, child) => Opacity(
      opacity: _t.value.clamp(0.0, 1.0),
      child: Transform.translate(offset: Offset(0, (1 - _t.value) * OcMotion.arriveRise), child: child),
    ),
  );
}

/// A new message in the list: it fades in while it rises [OcMotion.popRise] and grows from .94 to full size out of the
/// corner it sits in ([mine]: the right one), over [OcMotion.pop]. Plays once, when it first appears; nothing at all
/// when the phone asks to reduce motion.
class OcPop extends StatefulWidget {
  const OcPop({super.key, required this.child, required this.mine});

  final Widget child;
  final bool mine;

  @override
  State<OcPop> createState() => _OcPopState();
}

class _OcPopState extends State<OcPop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: OcMotion.pop);
  late final Animation<double> _t = CurvedAnimation(parent: _c, curve: OcMotion.curve);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    child: widget.child,
    builder: (context, child) => Opacity(
      opacity: _t.value.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, (1 - _t.value) * OcMotion.popRise),
        child: Transform.scale(scale: .94 + .06 * _t.value, alignment: widget.mine ? Alignment.bottomRight : Alignment.bottomLeft, child: child),
      ),
    ),
  );
}
