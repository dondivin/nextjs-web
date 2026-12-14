import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';

enum OcNoticeKind { bad, ok, info }

/// A message in a card with a coloured edge (A4e "That password doesn't match"). Read out at once by screen readers.
class OcNotice extends StatelessWidget {
  const OcNotice({super.key, required this.text, this.kind = OcNoticeKind.bad, this.icon});

  final String text;
  final OcNoticeKind kind;

  /// in place of the kind's icon (J3 shield)
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final (color, kindIcon) = switch (kind) {
      OcNoticeKind.bad => (p.bad, Icons.error_outline_rounded),
      OcNoticeKind.ok => (p.ok, Icons.check_circle_outline_rounded),
      OcNoticeKind.info => (p.action, Icons.info_outline_rounded),
    };
    return Semantics(
      liveRegion: true,
      container: true,
      child: ClipRRect(
        borderRadius: OcShapes.r(OcShapes.softRadius),
        child: OcSurface(
          kind: OcSurfaceKind.card,
          radius: OcShapes.softRadius,
          child: DecoratedBox(
            decoration: BoxDecoration(border: Border(left: BorderSide(color: color, width: 3))),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon ?? kindIcon, size: 20, color: color),
                const SizedBox(width: 10),
                Expanded(child: Text(text, style: OcType.body.copyWith(fontSize: 14.5, fontWeight: FontWeight.w400, height: 1.4, color: p.ink))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A dark bar over the list (B1x "No connection. Showing chats from 20:05" · Retry).
class OcBanner extends StatelessWidget {
  const OcBanner({super.key, required this.text, this.icon = Icons.wifi_off_rounded, this.action, this.onAction});

  final String text;
  final IconData icon;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final bg = p.dark ? p.card : p.ink, fg = p.dark ? p.ink : p.ground;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        decoration: BoxDecoration(color: bg, borderRadius: OcShapes.r(18)),
        child: Row(children: [
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: OcType.body.copyWith(fontSize: 14, fontWeight: FontWeight.w400, color: fg))),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action!, style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: p.dark ? p.action : p.wash))),
        ]),
      ),
    );
  }
}
