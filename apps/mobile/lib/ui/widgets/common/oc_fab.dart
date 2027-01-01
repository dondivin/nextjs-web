import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import 'oc_pressable.dart';

/// The home screen's floating button (like WhatsApp's): one main action for the tab on screen, in the brand colour,
/// above the dock at the right. When the tab changes, its icon turns into the new one.
class OcFab extends StatelessWidget {
  const OcFab({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final still = context.reduceMotion;
    return OcPressable(
      onTap: onTap,
      label: label,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: p.action,
          borderRadius: OcShapes.r(18),
          boxShadow: const [BoxShadow(color: Color(0x29000000), blurRadius: 18, offset: Offset(0, 6))],
        ),
        child: AnimatedSwitcher(
          duration: still ? Duration.zero : OcMotion.pop,
          transitionBuilder: (child, a) => ScaleTransition(
            scale: Tween(begin: .6, end: 1.0).animate(CurvedAnimation(parent: a, curve: OcMotion.curve, reverseCurve: OcMotion.curve.flipped)),
            child: RotationTransition(turns: Tween(begin: -.12, end: 0.0).animate(a), child: child),
          ),
          child: Icon(icon, key: ValueKey(icon), color: p.onAction, size: 26),
        ),
      ),
    );
  }
}
