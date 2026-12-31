import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';
import '../../common/theme/oc_surfaces.dart';

/// The quick actions under the name of a person or a group, side by side: Message, Voice, Video, Search.
class OcPageActions extends StatelessWidget {
  const OcPageActions(this.actions, {super.key});
  final List<OcPageAction> actions;

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, a) in actions.indexed) ...[if (i > 0) const SizedBox(width: OcSpace.s), Expanded(child: a)],
      ]);
}

/// One of them: the icon over its name, on a card.
class OcPageAction extends StatelessWidget {
  const OcPageAction({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcPressable(
      onTap: onTap,
      label: label,
      child: OcSurface(
        kind: OcSurfaceKind.card,
        radius: 18,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
        child: Column(children: [
          Icon(icon, size: 24, color: p.action),
          const SizedBox(height: 6),
          ExcludeSemantics(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: OcType.label.copyWith(color: p.ink)))),
        ]),
      ),
    );
  }
}
