import 'package:flutter/widgets.dart';

import 'theme/oc_tokens.dart';

// How the pages that don't slide in from the side come and go (app.dart → CustomRoute). The app's own curve: the ones
// that come with the router move at one even speed, which looks mechanical.

/// up from below, and back down (a call, a story, the photo editor)
Widget ocSlideUp(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => SlideTransition(
      position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(_eased(animation)),
      child: child,
    );

/// fades in: a page that takes the place of another without being "the next one" (the chats after the start page)
Widget ocFade(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
    FadeTransition(opacity: _eased(animation), child: child);

/// a page that moves by itself with its route (the viewer: the picture flies out of its place, and back)
Widget ocOwnMotion(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => child;

Animation<double> _eased(Animation<double> a) => CurvedAnimation(parent: a, curve: OcMotion.curve, reverseCurve: OcMotion.curve.flipped);
