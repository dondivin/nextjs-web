import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import 'oc_arrive.dart';
import 'oc_inset.dart';
import 'oc_logo.dart';
import 'oc_screen_title.dart';

/// The pieces of a screen, moving by themselves ([OcPage] uses it, so every page does):
///  - a page that slides in has them all from its first frame: the page moves, not what is on it. One that doesn't slide
///    (the first page, a tab) has them rise and fade in one after another ([OcMotion.arrive]);
///  - a piece that comes later (a card once it has loaded, a notice, the next step) does the same, quicker (while the
///    page is still sliding it only fades). What was
///    already there stays still, also when it moves down to make room;
///  - a piece scrolled into view is just there.
///
/// A piece counts as new by what kind of widget it is, not by its text or key: typing in a search field or a new name in
/// a row moves nothing. Nothing at all moves when the phone asks for less motion.
class OcSections extends StatefulWidget {
  const OcSections({super.key, required this.children, required this.builder, this.first = 0});

  final List<Widget> children;

  /// lays the pieces out (a list, a column)
  final Widget Function(BuildContext context, List<Widget> pieces) builder;

  /// the place of the first one in the row of arrivals (the buttons come after the content)
  final int first;

  /// the last ones arrive together: a long page is complete in about a second
  static const most = 6;

  @override
  State<OcSections> createState() => _OcSectionsState();
}

class _OcSectionsState extends State<OcSections> {
  /// new in this frame: the place in the page → its turn
  Map<int, int> _new = const {};
  late bool _opening = true;

  static Widget _inside(Widget w) => w is OcInset ? _inside(w.child) : w;
  static Type _kind(Widget w) => _inside(w).runtimeType;

  /// these arrive on their own
  static bool _moves(Widget w) => switch (_inside(w)) { OcArrive() || OcScreenTitle() || OcBrandHeader() => true, _ => false };

  void _mark(Iterable<int> places) {
    var turn = 0;
    _new = {
      for (final i in places)
        if (!_moves(widget.children[i])) i: min(_opening ? widget.first + i : turn++, OcSections.most),
    };
    if (_new.isEmpty) return;
    // (only for this frame: a piece built later, by scrolling, isn't new)
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _new = const {};
      _opening = false;
    });
  }

  @override
  void initState() {
    super.initState();
    _mark(Iterable.generate(widget.children.length));
  }

  @override
  void didUpdateWidget(OcSections old) {
    super.didUpdateWidget(old);
    final now = widget.children, was = old.children;
    var head = 0;
    while (head < now.length && head < was.length && _kind(now[head]) == _kind(was[head])) {
      head++;
    }
    var tail = 0;
    while (tail < now.length - head && tail < was.length - head && _kind(now[now.length - 1 - tail]) == _kind(was[was.length - 1 - tail])) {
      tail++;
    }
    _opening = false;
    _mark(Iterable.generate(now.length - head - tail, (i) => head + i));
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, [
        for (final (i, child) in widget.children.indexed) _Section(key: child.key == null ? null : ValueKey(child.key), page: this, place: i, child: child),
      ]);
}

class _Section extends StatefulWidget {
  const _Section({super.key, required this.page, required this.place, required this.child});

  final _OcSectionsState page;
  final int place;
  final Widget child;

  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> with TickerProviderStateMixin {
  AnimationController? _c;
  Animation<double> _t = kAlwaysCompleteAnimation;
  double _rise = OcMotion.arriveRise;
  bool _looked = false;

  void _look() {
    final turn = widget.page._new[widget.place];
    if (turn == null || context.reduceMotion) return;
    final sliding = context.pageComingIn;
    if (sliding && widget.page._opening) return;
    _rise = sliding ? 0 : OcMotion.arriveRise;
    final wait = OcMotion.arriveStagger * turn, total = (widget.page._opening ? OcMotion.arrive : OcMotion.fade) + wait;
    _c?.dispose();
    final c = _c = AnimationController(vsync: this, duration: total);
    _t = CurvedAnimation(parent: c, curve: Interval(wait.inMilliseconds / total.inMilliseconds, 1, curve: OcMotion.curve));
    c.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_looked) return;
    _looked = true;
    _look();
  }

  @override
  void didUpdateWidget(_Section old) {
    super.didUpdateWidget(old);
    _look();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  // (the same widgets around it, moving or not: a field keeps its text and the keyboard)
  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _t,
        alwaysIncludeSemantics: true,
        child: AnimatedBuilder(
          animation: _t,
          builder: (_, child) => Transform.translate(offset: Offset(0, (1 - _t.value) * _rise), child: child),
          child: widget.child,
        ),
      );
}
