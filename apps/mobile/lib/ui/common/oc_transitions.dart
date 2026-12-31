import 'package:flutter/cupertino.dart' show CupertinoRouteTransitionMixin;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/widgets.dart';

import 'theme/oc_theme.dart';
import 'theme/oc_tokens.dart';

/// The next page pushes this one out: both move a whole screen to the side, together, edge to edge. Nothing fades, nothing
/// gets darker, on both phones (left to itself, Flutter moves pages a quarter of the way on Android and fades them).
/// Every ordinary page (`MaterialRoute` in app.dart) comes and goes like this (OcTheme.build); the page under it is moved by
/// [delegatedTransition], so one with its own way of coming in (the chats: [ocFade]) is pushed out too. On an iPhone the page
/// also follows the finger from the edge.
class OcPushTransitions extends PageTransitionsBuilder {
  const OcPushTransitions();

  @override
  Duration get transitionDuration => OcMotion.page;
  @override
  Duration get reverseTransitionDuration => OcMotion.pageBack;

  @override
  DelegatedTransitionBuilder? get delegatedTransition => (context, _, next, _, child) => _Slide(next, to: -1, child: child ?? const SizedBox.shrink());

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => _Slide(
        secondaryAnimation,
        to: -1,
        child: _Slide(
          animation,
          from: 1,
          // (only for the finger at the edge of an iPhone: the page itself is moved here)
          child: defaultTargetPlatform == TargetPlatform.iOS
              ? CupertinoRouteTransitionMixin.buildPageTransitions<T>(route, context, kAlwaysCompleteAnimation, kAlwaysDismissedAnimation, child)
              : child,
        ),
      );
}

/// Moves [child] sideways, in screens: from [from] to [to] (0: in its place) as [by] goes from 0 to 1. The two pages of a push
/// follow the same clock with the same curve, so no gap shows between them.
class _Slide extends StatefulWidget {
  const _Slide(this.by, {this.from = 0, this.to = 0, required this.child});
  final Animation<double> by;
  final double from, to;
  final Widget child;

  @override
  State<_Slide> createState() => _SlideState();
}

class _SlideState extends State<_Slide> {
  CurvedAnimation? _soft;
  late Animation<Offset> _at;
  bool? _finger, _still;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _set();
  }

  @override
  void didUpdateWidget(_Slide old) {
    super.didUpdateWidget(old);
    if (old.by != widget.by || old.from != widget.from || old.to != widget.to) _finger = null;
    _set();
  }

  void _set() {
    // (following a finger: exactly as far as it went; less motion: there at once)
    final finger = Navigator.maybeOf(context)?.userGestureInProgress ?? false, still = context.reduceMotion;
    if (finger == _finger && still == _still) return;
    _finger = finger;
    _still = still;
    _soft?.dispose();
    _soft = finger
        ? null
        : still
        ? CurvedAnimation(parent: widget.by, curve: const Threshold(0), reverseCurve: const Threshold(1))
        : CurvedAnimation(parent: widget.by, curve: OcMotion.pageCurve, reverseCurve: OcMotion.pageCurve.flipped);
    _at = Tween(begin: Offset(widget.from, 0), end: Offset(widget.to, 0)).animate(_soft ?? widget.by);
  }

  @override
  void dispose() {
    _soft?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SlideTransition(position: _at, textDirection: Directionality.maybeOf(context), child: widget.child);
}

// How the pages that don't slide in from the side come and go (app.dart → CustomRoute). The app's own curve: the ones
// that come with the router move at one even speed, which looks mechanical.

/// Up from below, and back down (a call, a story). A whole screen high: like the push it needs a soft start, or the page is
/// most of the way there in its first two frames.
Widget ocSlideUp(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => SlideTransition(
      position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(_by(context, animation, OcMotion.pageCurve)),
      child: child,
    );

/// Fades in: a page that takes the place of another without being "the next one" (the chats after the start page, the photo
/// editor after the library). Even at both ends: with the app's own curve a fade is over in two frames.
Widget ocFade(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
    FadeTransition(opacity: _by(context, animation, Curves.easeInOut), child: child);

/// a page that moves by itself with its route (the viewer: the picture flies out of its place, and back)
Widget ocOwnMotion(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => child;

/// (less motion: there at once)
Animation<double> _by(BuildContext context, Animation<double> a, Curve curve) => context.reduceMotion
    ? CurvedAnimation(parent: a, curve: const Threshold(0), reverseCurve: const Threshold(1))
    : CurvedAnimation(parent: a, curve: curve, reverseCurve: curve.flipped);
