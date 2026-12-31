import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';

/// The bar under a chat's header with its pinned message: tap to go to it (with several, each tap goes to the next).
class OcPinnedBar extends StatelessWidget {
  const OcPinnedBar({super.key, required this.title, required this.text, required this.onTap, this.at = 0, this.count = 1});

  /// "Pinned message", "Pinned message 1 of 3"
  final String title;
  final String text;
  final VoidCallback onTap;

  /// which one of how many: the marks at the start of the bar
  final int at, count;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcPressable(
      onTap: onTap,
      label: '$title, $text',
      scale: 1,
      child: Container(
        color: p.card,
        padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.s, OcSpace.l, OcSpace.s),
        child: Row(
          children: [
            SizedBox(
              width: 3,
              height: 38,
              child: Column(
                children: [
                  for (var i = 0; i < count; i++) ...[
                    if (i > 0) const SizedBox(height: 3),
                    Expanded(child: Container(decoration: BoxDecoration(color: i == at ? p.action : p.off, borderRadius: OcShapes.r(2)))),
                  ],
                ],
              ),
            ),
            const SizedBox(width: OcSpace.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: p.action)),
                  Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.small.copyWith(color: p.ink)),
                ],
              ),
            ),
            const SizedBox(width: OcSpace.s),
            Icon(Icons.push_pin_outlined, size: 20, color: p.inkSoft),
          ],
        ),
      ),
    );
  }
}

/// One action of [OcSelectBar]; [onTap] null: not for the messages picked.
class OcSelectAction {
  const OcSelectAction({required this.id, required this.label, required this.icon, required this.onTap, this.danger = false});
  final String id, label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool danger;
}

/// In place of the composer while messages are picked: what to do with them.
class OcSelectBar extends StatelessWidget {
  const OcSelectBar({super.key, required this.actions});
  final List<OcSelectAction> actions;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcSurface(
      kind: OcSurfaceKind.dock,
      bar: true,
      radius: 0,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: OcSpace.s),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.s, vertical: OcSpace.xs),
          child: Row(
            children: [
              for (final a in actions)
                Expanded(
                  child: OcPressable(
                    key: Key('select-${a.id}'),
                    onTap: a.onTap,
                    label: a.label,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(a.icon, size: 24, color: a.onTap == null ? p.inkSoft : (a.danger ? p.bad : p.action)),
                          const SizedBox(height: 3),
                          Text(
                            a.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: OcType.meta.copyWith(color: a.onTap == null ? p.inkSoft : (a.danger ? p.bad : p.ink)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
