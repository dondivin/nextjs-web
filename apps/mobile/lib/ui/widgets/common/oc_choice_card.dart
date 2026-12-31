import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_change.dart';
import 'oc_pressable.dart';
import 'oc_switch.dart';

/// One choice of a list where one is picked (E3 Group / Channel, "Who can join", E9 Archive / Delete): a card with a
/// title and a hint; the picked one has an action-coloured edge and a tick.
class OcChoiceCard extends StatelessWidget {
  const OcChoiceCard({
    super.key,
    required this.title,
    this.hint,
    required this.selected,
    required this.onTap,
    this.danger = false,
  });

  final String title;
  final String? hint;
  final bool selected;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final edge = danger ? p.bad : p.action;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: OcPressable(
        onTap: onTap,
        scale: .98,
        child: AnimatedContainer(
          duration: context.reduceMotion ? Duration.zero : OcMotion.colour,
          // (around it and over its shadow, not under it: glass would show it)
          foregroundDecoration: BoxDecoration(
            borderRadius: OcShapes.r(20),
            border: Border.all(color: edge.withValues(alpha: selected ? 1 : 0), width: 2, strokeAlign: BorderSide.strokeAlignOutside),
          ),
          child: OcSurface(
            kind: OcSurfaceKind.card,
            radius: 20,
            padding: const EdgeInsets.fromLTRB(OcSpace.l, 12, OcSpace.m, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: OcType.name.copyWith(
                          color: danger ? p.bad : p.ink,
                        ),
                      ),
                      if (hint != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          hint!,
                          style: OcType.meta.copyWith(color: p.inkSoft),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: OcSpace.s),
                AnimatedContainer(
                  duration: context.motion(OcMotion.colour),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? edge : null,
                    border: selected
                        ? null
                        : Border.all(color: p.line, width: 2),
                  ),
                  child: OcChange.pop(
                    value: selected,
                    child: selected ? Icon(Icons.check_rounded, size: 16, color: p.onAction) : const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row with a label, a hint and a switch (E4 "Can read before joining").
class OcSwitchRow extends StatelessWidget {
  const OcSwitchRow({
    super.key,
    required this.title,
    this.hint,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String? hint;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    // the whole row flips it (as in the usual apps); screen readers use the switch itself
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Padding(
        padding: EdgeInsets.fromLTRB(OcSpace.l, hint == null ? 6 : 10, OcSpace.m, hint == null ? 6 : 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: OcType.row.copyWith(color: p.ink),
                  ),
                  if (hint != null)
                    Padding(padding: const EdgeInsets.only(top: 2), child: Text(hint!, style: OcType.meta.copyWith(color: p.inkSoft))),
                ],
              ),
            ),
            const SizedBox(width: OcSpace.m),
            OcSwitch(value: value, onChanged: onChanged, label: title),
          ],
        ),
      ),
    );
  }
}
