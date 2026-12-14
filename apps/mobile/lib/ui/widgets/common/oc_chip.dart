import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';

/// A chip (38 tall, radius 19, 14.5 / 500; design filter row). [selected] uses the action colour.
class OcChip extends StatelessWidget {
  const OcChip({super.key, required this.label, this.selected = false, this.onTap, this.onLongPress, this.icon});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  /// (a folder tab: rename / delete)
  final VoidCallback? onLongPress;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final fg = selected ? p.onAction : p.ink;
    final body = SizedBox(
      height: 38,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 17, color: fg), const SizedBox(width: 6)],
          Text(label, style: OcType.body.copyWith(fontSize: 14.5, color: fg)),
        ]),
      ),
    );
    return OcPressable(
      onTap: onTap,
      onLongPress: onLongPress,
      selected: selected,
      child: AnimatedSwitcher(
        duration: OcMotion.colour,
        child: OcSurface(key: ValueKey(selected), kind: selected ? OcSurfaceKind.action : OcSurfaceKind.card, radius: 19, child: body),
      ),
    );
  }
}

/// A row of chips where one is picked (the filter tabs: All · Groups · Matches · Live 2). Scrolls sideways.
class OcFilterTabs<T> extends StatelessWidget {
  const OcFilterTabs({super.key, required this.items, required this.selected, required this.onSelect, required this.labelOf, this.onLongPress});

  /// a tab held down (the chat list: a folder's rename / delete)
  final ValueChanged<T>? onLongPress;

  final List<T> items;
  final T selected;
  final ValueChanged<T> onSelect;
  final String Function(T) labelOf;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: OcShapes.tap,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(width: OcSpace.s),
          itemBuilder: (_, i) => Center(child: OcChip(label: labelOf(items[i]), selected: items[i] == selected, onTap: () => onSelect(items[i]), onLongPress: onLongPress == null ? null : () => onLongPress!(items[i]))),
        ),
      );
}
