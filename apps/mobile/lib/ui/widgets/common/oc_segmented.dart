import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';

/// Two or three choices side by side (D3 "Received 3 · Sent 1"): a soft track, the picked one in the action colour.
class OcSegmented extends StatelessWidget {
  const OcSegmented({super.key, required this.items, required this.selected, required this.onSelect});

  final List<String> items;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p.soft, borderRadius: OcShapes.r(23)),
      child: Row(children: [
        for (var i = 0; i < items.length; i++)
          Expanded(
            child: OcPressable(
              onTap: () => onSelect(i),
              selected: i == selected,
              scale: .97,
              child: AnimatedContainer(
                duration: context.reduceMotion ? Duration.zero : OcMotion.colour,
                curve: OcMotion.curve,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: i == selected ? p.action : Colors.transparent, borderRadius: OcShapes.r(19)),
                child: Text(items[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontSize: 14.5, fontWeight: FontWeight.w600, color: i == selected ? p.onAction : p.ink)),
              ),
            ),
          ),
      ]),
    );
  }
}
