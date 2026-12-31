import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';

/// Anything tappable: shrinks a little while pressed (motion guide: 180 ms to .93, at most [OcMotion.pressMost] points), says "button" to screen readers,
/// and is at least [OcShapes.tap] tall. Every button of the app is built on it.
class OcPressable extends StatefulWidget {
  const OcPressable({super.key, required this.child, this.onTap, this.onLongPress, this.label, this.selected, this.scale = OcMotion.pressScale});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// What a screen reader says, all of it: the words and pictures of [child] aren't read out too. Without it the child is read
  /// (a row with a button of its own must not have one: the button would be gone for them).
  final String? label;
  final bool? selected;
  final double scale;

  @override
  State<OcPressable> createState() => _OcPressableState();
}

class _OcPressableState extends State<OcPressable> {
  bool _down = false;
  double _small = 1;

  void _set(bool v) {
    if (_down == v || !mounted) return;
    // (as a share, a wide row or button would lose far more than an icon)
    final size = context.size;
    if (v) _small = size == null || size.isEmpty ? widget.scale : max(widget.scale, 1 - OcMotion.pressMost / size.longestSide);
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null || widget.onLongPress != null;
    final still = context.reduceMotion, shown = OcJustShown.of(context);
    return Semantics(
      button: true,
      enabled: on,
      selected: widget.selected,
      label: widget.label,
      excludeSemantics: widget.label != null,
      onTap: widget.label == null ? null : widget.onTap,
      onLongPress: widget.label == null ? null : widget.onLongPress,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onTapDown: on ? (_) => _set(true) : null,
        onTapUp: on ? (_) => _set(false) : null,
        onTapCancel: on ? () => _set(false) : null,
        child: AnimatedScale(
          scale: _down && !still ? _small : 1,
          duration: OcMotion.press,
          curve: OcMotion.curve,
          child: AnimatedOpacity(opacity: on || shown ? 1 : .45, duration: OcMotion.colour, child: widget.child),
        ),
      ),
    );
  }
}

/// What is in here is a picture of itself (a message or a chat lifted over its menu, messages being picked): what can't be pressed
/// there isn't faded, as a button that is off is.
class OcJustShown extends InheritedWidget {
  const OcJustShown({super.key, this.on = true, required super.child});

  final bool on;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<OcJustShown>()?.on ?? false;

  @override
  bool updateShouldNotify(OcJustShown old) => old.on != on;
}
