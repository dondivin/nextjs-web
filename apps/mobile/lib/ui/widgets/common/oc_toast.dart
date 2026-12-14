import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';

enum OcToastKind { info, ok, bad }

/// A toast (G2): a dark card with an icon, the message and maybe one action ("Undo", "Retry").
/// Shown by ToastService; slides down from the top and stays 4 seconds.
class OcToast extends StatelessWidget {
  const OcToast({super.key, required this.message, this.kind = OcToastKind.info, this.action, this.onAction});

  final String message;
  final OcToastKind kind;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final bg = p.dark ? p.card : p.ink, fg = p.dark ? p.ink : p.ground;
    final (icon, color) = switch (kind) {
      OcToastKind.ok => (Icons.check_rounded, p.ok),
      OcToastKind.bad => (Icons.error_outline_rounded, p.bad),
      OcToastKind.info => (Icons.info_outline_rounded, fg),
    };
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: bg, borderRadius: OcShapes.r(20), boxShadow: const [BoxShadow(offset: Offset(0, 10), blurRadius: 30, color: Color(0x33000000))]),
        child: Row(children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: OcType.body.copyWith(fontWeight: FontWeight.w400, color: fg))),
          if (action != null) ...[
            const SizedBox(width: 12),
            OcPressable(onTap: onAction, child: Text(action!, style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: p.dark ? p.action : p.wash))),
          ],
        ]),
      ),
    );
  }
}
