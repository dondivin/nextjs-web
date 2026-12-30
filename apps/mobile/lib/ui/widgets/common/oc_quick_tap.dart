import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// A tap that answers when the finger leaves, also inside something that waits for a double tap (a photo in a bubble: the bubble's
/// double tap is a heart, and every tap in it would wait 0.3 s to see whether a second one comes).
class OcQuickTap extends StatelessWidget {
  const OcQuickTap({super.key, required this.onTap, required this.child});

  /// null: the taps go to what is behind
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => onTap == null
      ? child
      : RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {_Quick: GestureRecognizerFactoryWithHandlers<_Quick>(() => _Quick(debugOwner: this), (r) => r..onTap = onTap)},
          child: child,
        );
}

class _Quick extends TapGestureRecognizer {
  _Quick({super.debugOwner});

  @override
  void handlePrimaryPointer(PointerEvent event) {
    super.handlePrimaryPointer(event);
    if (event is PointerUpEvent) resolve(GestureDisposition.accepted);
  }
}
