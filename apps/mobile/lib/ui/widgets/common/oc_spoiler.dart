import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';

/// J3 a message or match moment hidden by the spoiler shield: a blurred line with "Tap to see score" over it.
/// Nothing of the hidden text is drawn (the blur is over grey bars), so it can't be read by squinting.
class OcSpoilerPill extends StatelessWidget {
  const OcSpoilerPill({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcPressable(
      onTap: onTap,
      label: label,
      child: Container(
        height: 38,
        constraints: const BoxConstraints(minWidth: 200, maxWidth: 240),
        decoration: BoxDecoration(color: p.theirBubble, borderRadius: OcShapes.r(19)),
        clipBehavior: Clip.antiAlias,
        child: Stack(alignment: Alignment.center, children: [
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (final w in const [46.0, 70.0, 38.0, 54.0]) Container(width: w, height: 10, decoration: BoxDecoration(color: p.inkSoft.withValues(alpha: .35), borderRadius: OcShapes.r(5))),
            ]),
          ),
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.visibility_outlined, size: 16, color: p.action),
                const SizedBox(width: 6),
                Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.label.copyWith(color: p.action))),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
