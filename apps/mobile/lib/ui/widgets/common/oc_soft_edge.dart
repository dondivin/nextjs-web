import 'package:flutter/material.dart';

/// A list that goes under a header that stays: its first line fades out there, not cut through. Nothing is faded while the list is
/// at its start.
class OcSoftEdge extends StatefulWidget {
  const OcSoftEdge({super.key, required this.child, this.height = 18, this.foot = 0});

  /// the list (or something with the list in it)
  final Widget child;
  final double height;

  /// how much fades at the bottom, where the list goes under buttons that stay
  final double foot;

  @override
  State<OcSoftEdge> createState() => _OcSoftEdgeState();
}

class _OcSoftEdgeState extends State<OcSoftEdge> {
  /// how much of the edge is faded: as far as the list has gone, up to its whole height
  final _under = ValueNotifier(0.0);

  bool _heard(ScrollMetrics m, int depth) {
    if (depth == 0 && m.axis == Axis.vertical) _under.value = m.extentBefore.clamp(0.0, widget.height);
    return false;
  }

  @override
  void dispose() {
    _under.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _heard(n.metrics, n.depth),
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) => _heard(n.metrics, n.depth),
          child: ValueListenableBuilder(
            valueListenable: _under,
            // (the same widgets with and without it: the list keeps its state)
            builder: (_, under, list) => ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black.withValues(alpha: 1 - under / widget.height), Colors.black, Colors.black, Colors.black.withValues(alpha: widget.foot > 0 ? 0 : 1)],
                stops: [0, r.height <= 0 ? .5 : (widget.height / r.height).clamp(0.0, .5), r.height <= 0 ? .5 : (1 - widget.foot / r.height).clamp(.5, 1.0), 1],
              ).createShader(r),
              child: list,
            ),
            child: widget.child,
          ),
        ),
      );
}
