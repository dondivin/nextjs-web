import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_change.dart';
import 'oc_pressable.dart';

/// The dark ground of a call screen, and the green of "answer".
const ocCallGround = Color(0xFF0E1512), ocCallGreen = Color(0xFF1FA855), ocCallRed = Color(0xFFE5383B);

/// A round call button with its name under it. [on]: switched on (light fill); [color]: end / accept.
class OcCallButton extends StatelessWidget {
  const OcCallButton({super.key, required this.icon, required this.label, required this.onTap, this.color, this.on = false, this.big = false});

  final IconData icon;
  final String label;

  /// null: not yet (before the call is under way), shown dimmed
  final VoidCallback? onTap;
  final Color? color;
  final bool on, big;

  @override
  Widget build(BuildContext context) {
    final size = big ? 72.0 : 58.0;
    final fill = color ?? (on ? Colors.white : Colors.white.withValues(alpha: .16));
    final ink = color != null ? Colors.white : (on ? const Color(0xFF0E1512) : Colors.white);
    return OcPressable(
      onTap: onTap,
      label: label,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: context.motion(OcMotion.colour),
            width: size,
            height: size,
            decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
            child: OcChange.pop(value: icon, child: Icon(icon, color: ink, size: big ? 32 : 26)),
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: OcType.tiny.copyWith(color: Colors.white.withValues(alpha: .85), height: 1.2)),
          ),
        ],
      ),
    );
  }
}

/// "Add people" at the top right of a call: a bare icon, white on the dark page, dimmed until it can be used.
class OcCallAdd extends StatelessWidget {
  const OcCallAdd({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => OcPressable(
        onTap: onTap,
        label: label,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedOpacity(
              duration: context.motion(OcMotion.swap),
              opacity: onTap == null ? .4 : 1,
              child: const Icon(Icons.person_add_alt_1_outlined, color: Colors.white, size: 26),
            ),
          ),
        ),
      );
}

/// A quiet line over the call: an icon and what is happening.
class OcCallPill extends StatelessWidget {
  const OcCallPill({super.key, required this.icon, required this.text, this.iconColor});

  final IconData icon;
  final String text;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    return Padding(
      padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.s, OcSpace.l, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: .5), borderRadius: BorderRadius.circular(22)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: iconColor ?? white),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: OcType.meta.copyWith(color: white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The call's buttons side by side, each with an equal share of the width (their names wrap instead of overflowing).
class OcCallButtons extends StatelessWidget {
  const OcCallButtons({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final c in children) Expanded(child: c)]);
}
