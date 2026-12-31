import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';

/// Something in a list that comes and goes while people look at it ("Online now", a card, one person of a row). It comes:
/// its room opens softly, what is after it glides away, and it fades in. It goes the same way back, still showing what it
/// showed. No [child]: it isn't there. What is there when the page opens is just there. At once with reduce motion.
///
/// In a scrolling page put it in an [OcSteadySliver]: then nothing moves for who has scrolled past it.
class OcComing extends StatefulWidget {
  const OcComing({super.key, this.child, this.axis = Axis.vertical, this.arrives = false, this.quick = false, this.onGone});

  final Widget? child;

  /// the way its room opens
  final Axis axis;

  /// it comes in when it is first built too (a person added to a row that is there already)
  final bool arrives;

  /// it answers a finger (the reply bar): sooner there, sooner gone
  final bool quick;
  final VoidCallback? onGone;

  @override
  State<OcComing> createState() => _OcComingState();
}

class _OcComingState extends State<OcComing> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _room = CurvedAnimation(parent: _c, curve: Curves.easeInOutCubic);
  // (seen once there is some room for it; gone before its room has closed)
  late final Animation<double> _seen = CurvedAnimation(parent: _c, curve: const Interval(.3, 1, curve: Curves.easeOut));
  late Widget? _last = widget.child;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.quick ? OcMotion.pop : OcMotion.come, reverseDuration: widget.quick ? OcMotion.swap : OcMotion.go)..addStatusListener(_ended);
  }

  void _ended(AnimationStatus s) {
    if (s != AnimationStatus.dismissed || widget.child != null || _last == null) return;
    setState(() => _last = null);
    widget.onGone?.call();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.child == null) return;
    widget.arrives && !context.reduceMotion ? _c.forward() : _c.value = 1;
  }

  @override
  void didUpdateWidget(OcComing old) {
    super.didUpdateWidget(old);
    if (widget.child != null) _last = widget.child;
    if ((widget.child == null) == (old.child == null)) return;
    if (context.reduceMotion) {
      if (widget.child == null) {
        _last = null;
        // (whoever put it here is being built: told after)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.child == null) widget.onGone?.call();
        });
      }
      _c.value = widget.child == null ? 0 : 1;
    } else {
      widget.child == null ? _c.reverse() : _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final down = widget.axis == Axis.vertical;
    if (_last == null) return down ? const SizedBox(width: double.infinity) : const SizedBox.shrink();
    final going = widget.child == null;
    return AnimatedBuilder(
      animation: _c,
      // (what is leaving can't be tapped any more, and is no longer said)
      // (the whole width of the page, as without it)
      child: IgnorePointer(ignoring: going, child: ExcludeSemantics(excluding: going, child: down ? SizedBox(width: double.infinity, child: _last) : _last)),
      builder: (_, child) => ClipRect(
        clipBehavior: _c.isCompleted ? Clip.none : Clip.hardEdge,
        child: Align(
          alignment: down ? Alignment.topCenter : Alignment.center,
          heightFactor: down ? _room.value : null,
          widthFactor: down ? null : _room.value,
          child: FadeTransition(
            opacity: _seen,
            // (a person of a row grows in; a wide piece only fades: it would visibly leave the page's edges)
            child: down ? child : Transform.scale(scale: .6 + .4 * _room.value, child: child),
          ),
        ),
      ),
    );
  }
}

/// A piece of a scrolling page that may change its height ([OcComing]) without moving what I'm reading further down: when
/// I have scrolled past it, the page takes the difference into its place instead of sliding under my finger.
class OcSteadySliver extends SingleChildRenderObjectWidget {
  const OcSteadySliver({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => RenderSteadySliver();
}

class RenderSteadySliver extends RenderSliverToBoxAdapter {
  double? _was;

  /// scrolled this little, it still counts as the top of the page: what comes there is seen coming
  static const _top = 8.0;

  @override
  void performLayout() {
    super.performLayout();
    final was = _was, now = child?.size.height ?? 0;
    _was = now;
    if (was == null || was == now) return;
    final past = constraints.scrollOffset;
    if (past > _top && past >= was) geometry = SliverGeometry(scrollOffsetCorrection: now - was);
  }
}
