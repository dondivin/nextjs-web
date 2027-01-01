import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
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

  /// done once every [OcComing] around [context] has stopped moving (who wants to scroll to something in it waits for its room)
  static Future<void> still(BuildContext context) async {
    final moving = <Future<void>>[];
    context.visitAncestorElements((e) {
      if (e is StatefulElement && e.state is _OcComingState) {
        final run = (e.state as _OcComingState)._run;
        if (run != null && (e.state as _OcComingState)._c.isAnimating) moving.add(run.orCancel.catchError((_) {}));
      }
      return true;
    });
    if (moving.isEmpty) return;
    await Future.wait(moving);
    await WidgetsBinding.instance.endOfFrame;   // (its last step is laid out)
  }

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

  /// on its way
  TickerFuture? _run;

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
    if (widget.arrives && !context.reduceMotion) {
      _run = _c.forward();
    } else {
      _c.value = 1;
    }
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
      _run = widget.child == null ? _c.reverse() : _c.forward();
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
        child: down
            // (a wide piece only fades: growing, it would visibly leave the page's edges)
            ? _Room(part: _room.value, most: MediaQuery.sizeOf(context).height, child: FadeTransition(opacity: _seen, child: child))
            : Align(widthFactor: _room.value, child: FadeTransition(opacity: _seen, child: Transform.scale(scale: .6 + .4 * _room.value, child: child))),
      ),
    );
  }
}

/// [head] was pressed and what is under it opens now ([OcComing]): the page goes up with it, in the same time, until [head] is at
/// its top, so what opens is seen. At once with reduce motion.
void ocFollowOpening(BuildContext head) => WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!head.mounted) return;
      final list = Scrollable.maybeOf(head)?.position, box = head.findRenderObject();
      if (list == null || box == null) return;
      final to = RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset - OcSpace.xl;
      if (to <= list.pixels) return;
      if (head.reduceMotion) return list.jumpTo(to.clamp(list.minScrollExtent, list.maxScrollExtent));
      // (the page gets longer while this runs, and a short one doesn't scroll at all at first: it goes as far as there is page)
      final from = list.pixels;
      Duration? start;
      void step(Duration now) {
        // (gone, or a finger took over)
        if (!head.mounted || list.isScrollingNotifier.value) return;
        final x = math.min((now - (start ??= now)).inMicroseconds / OcMotion.come.inMicroseconds, 1.0);
        void go() => list.jumpTo(math.min(from + (to - from) * Curves.easeInOutCubic.transform(x), list.maxScrollExtent));
        go();
        if (x < 1) {
          SchedulerBinding.instance.scheduleFrameCallback(step);
        } else {
          WidgetsBinding.instance.addPostFrameCallback((_) => head.mounted && !list.isScrollingNotifier.value ? go() : null);   // (its last bit of room)
        }
      }

      SchedulerBinding.instance.scheduleFrameCallback(step);
    });

/// The room of a piece that comes or goes: [part] of its height. Of one taller than the screen ([most]) only what can be seen
/// counts, else it would be there in the first moment, and the rest of the time nothing would move.
class _Room extends SingleChildRenderObjectWidget {
  const _Room({required this.part, required this.most, super.child});

  final double part, most;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderRoom(part, most);

  @override
  void updateRenderObject(BuildContext context, _RenderRoom o) => o.set(part, most);
}

class _RenderRoom extends RenderProxyBox {
  _RenderRoom(this._part, this._most);

  double _part, _most;
  void set(double part, double most) {
    if (part == _part && most == _most) return;
    _part = part;
    _most = most;
    markNeedsLayout();
  }

  double _of(double height) => _part >= 1 ? height : (height < _most ? height : _most) * _part.clamp(0.0, 1.0);

  @override
  double computeMinIntrinsicHeight(double width) => _of(super.computeMinIntrinsicHeight(width));
  @override
  double computeMaxIntrinsicHeight(double width) => _of(super.computeMaxIntrinsicHeight(width));

  BoxConstraints _free(BoxConstraints c) => BoxConstraints(minWidth: c.minWidth, maxWidth: c.maxWidth);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final s = child?.getDryLayout(_free(constraints)) ?? Size.zero;
    return constraints.constrain(Size(s.width, _of(s.height)));
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.smallest;
      return;
    }
    c.layout(_free(constraints), parentUsesSize: true);
    size = constraints.constrain(Size(c.size.width, _of(c.size.height)));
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
