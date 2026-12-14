import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';

/// A grey placeholder that shimmers while a list loads (still when the phone asks for less motion).
/// Put several [OcSkeletonBox]es under one [OcSkeleton] so they shimmer together.
class OcSkeleton extends StatefulWidget {
  const OcSkeleton({super.key, required this.child, this.label = 'Loading'});

  final Widget child;
  final String label;

  @override
  State<OcSkeleton> createState() => _OcSkeletonState();
}

class _OcSkeletonState extends State<OcSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: OcMotion.shimmer);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.reduceMotion ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Semantics(
      label: widget.label,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (r) => LinearGradient(
            colors: [p.soft, p.card, p.soft],
            stops: const [.35, .5, .65],
            begin: Alignment(-2.5 + _c.value * 4, 0),
            end: Alignment(-.5 + _c.value * 4, 0),
          ).createShader(r),
          child: child,
        ),
      ),
    );
  }
}

class OcSkeletonBox extends StatelessWidget {
  const OcSkeletonBox({super.key, this.width, this.height = 14, this.radius = 7, this.circle = false});

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  Widget build(BuildContext context) => Container(
        width: circle ? height : width,
        height: height,
        decoration: BoxDecoration(color: context.oc.soft, shape: circle ? BoxShape.circle : BoxShape.rectangle, borderRadius: circle ? null : OcShapes.r(radius)),
      );
}

/// A list row while it loads: a round picture and two lines.
class OcSkeletonRow extends StatelessWidget {
  const OcSkeletonRow({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(horizontal: OcSpace.screen, vertical: 9),
        child: Row(children: [
          OcSkeletonBox(height: 52, circle: true),
          SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OcSkeletonBox(width: 140, height: 15),
              SizedBox(height: 8),
              OcSkeletonBox(width: 220, height: 13),
            ]),
          ),
        ]),
      );
}
