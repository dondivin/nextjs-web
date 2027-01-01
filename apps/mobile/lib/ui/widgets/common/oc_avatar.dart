import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../services/picture_service.dart';
import '../../../utils/format.dart';
import '../../../utils/gradient.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';

/// A person's or room's picture: the photo, else the initials on their colour (a `linear-gradient(…)` from the API).
/// [online] adds the green dot; [story] draws the ring: unseen, a colour sweep that turns slowly (design V2
/// "Story rings": once every 6 s, still with reduce motion); seen, a hairline.
class OcAvatar extends StatelessWidget {
  const OcAvatar({super.key, required this.name, this.photo, this.fresh, this.gradient, this.size = 52, this.online = false, this.story});

  final String name;

  /// a full image URL (use ApiService.fileUrl for the API's relative ones)
  final String? photo;

  /// a picture chosen just now, not on the server yet (shown instead of [photo])
  final ImageProvider? fresh;
  final String? gradient;
  final double size;
  final bool online;

  /// null: no story; true: unseen; false: seen
  final bool? story;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final g = OcGradient.parse(gradient);
    Widget face = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: g == null ? p.action : null, gradient: g),
      child: Text(
        OcFormat.initials(name),
        style: TextStyle(color: g == null ? p.onAction : Colors.white, fontSize: size * .33, fontWeight: FontWeight.w700, height: 1),
      ),
    );
    if (fresh != null) {
      face = ClipOval(child: Image(image: fresh!, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true));
    } else if (photo != null) {
      final initials = face;
      face = ClipOval(
        child: Image(
          image: OcKeptPicture(photo!),
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => initials,
          // ready (as on the first screen): just there. Still on its way: the initials, which turn softly into it
          frameBuilder: (context, picture, frame, atOnce) => atOnce
              ? picture
              : TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: frame == null ? 0 : 1),
                  duration: context.motion(OcMotion.colour),
                  child: picture,
                  builder: (_, t, picture) => Stack(fit: StackFit.expand, children: [if (t < 1) initials, Opacity(opacity: t, child: picture)]),
                ),
        ),
      );
    }
    if (story != null) {
      final ring = size * .055;
      face = story!
          ? _TurningRing(width: ring, child: face)
          : Container(
              // seen: a hairline where the ring was (the same size, so nothing moves)
              padding: EdgeInsets.all(ring * 2 - 1.5),
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: p.line, width: 1.5)),
              child: face,
            );
    }
    final total = size + (story != null ? size * .22 : 0);
    return Semantics(
      label: name,
      image: true,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: total,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          face,
          Positioned(
              right: total * .02,
              bottom: total * .02,
              // (grows in when they come, shrinks away when they go)
              child: AnimatedScale(
                scale: online ? 1 : 0,
                duration: context.motion(OcMotion.turn),
                curve: OcMotion.curve,
                child: Container(
                width: size * .27,
                height: size * .27,
                decoration: BoxDecoration(shape: BoxShape.circle, color: p.ok, border: Border.all(color: p.ground, width: size * .05)),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// An unseen story's ring: brand colour → pink → light blue → brand colour, turning once every 6 s, with a gap in
/// the page colour between it and the face.
class _TurningRing extends StatefulWidget {
  const _TurningRing({required this.width, required this.child});
  final double width;
  final Widget child;

  @override
  State<_TurningRing> createState() => _TurningRingState();
}

class _TurningRingState extends State<_TurningRing> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _turn.stop();
    } else if (!_turn.isAnimating) {
      _turn.repeat();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Stack(alignment: Alignment.center, children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: RotationTransition(
            turns: _turn,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(
                  // conic-gradient(from 200deg, accent, #C2557D, #A9DDF7, accent)
                  transform: const GradientRotation(200 * math.pi / 180 - math.pi / 2),
                  colors: [p.action, const Color(0xFFC2557D), const Color(0xFFA9DDF7), p.action],
                ),
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: EdgeInsets.all(widget.width),
        child: Container(
          padding: EdgeInsets.all(widget.width),
          decoration: BoxDecoration(shape: BoxShape.circle, color: p.ground),
          child: widget.child,
        ),
      ),
    ]);
  }
}
