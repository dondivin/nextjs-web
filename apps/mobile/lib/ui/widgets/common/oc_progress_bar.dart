import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';

/// A thin bar with a part that slides while something loads (A1 "Connecting"; still when the phone asks for less
/// motion). [value] between 0 and 1 shows real progress instead.
class OcProgressBar extends StatefulWidget {
  const OcProgressBar({super.key, required this.color, required this.track, this.width = 120, this.value, required this.label});

  final Color color;
  final Color track;
  final double width;
  final double? value;
  final String label;

  @override
  State<OcProgressBar> createState() => _OcProgressBarState();
}

class _OcProgressBarState extends State<OcProgressBar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.value == null && !context.reduceMotion ? _c.repeat() : _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: widget.label,
        value: widget.value == null ? null : '${(widget.value! * 100).round()}%',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: SizedBox(
            width: widget.width,
            height: 4,
            child: ColoredBox(
              color: widget.track,
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) {
                  final w = widget.width;
                  final part = widget.value == null ? w * .4 : w * widget.value!.clamp(0, 1);
                  final left = widget.value == null ? (_c.value * (w + part)) - part : 0.0;
                  return Stack(children: [Positioned(left: left, top: 0, bottom: 0, width: part, child: ColoredBox(color: widget.color))]);
                },
              ),
            ),
          ),
        ),
      );
}
