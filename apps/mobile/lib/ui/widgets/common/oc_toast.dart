import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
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
          Expanded(child: Text(message, style: OcType.body.copyWith(color: fg))),
          if (action != null) ...[
            const SizedBox(width: 12),
            OcPressable(onTap: onAction, child: Text(action!, style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: p.dark ? p.action : p.wash))),
          ],
        ]),
      ),
    );
  }
}

/// What has to be known in a chat, as a line of the page over the message box (no toast there): a file too big, no
/// microphone. A tap closes it; it also goes by itself.
class OcChatNote extends StatelessWidget {
  const OcChatNote(this.text, {super.key, this.onClose, this.closeLabel});

  final String text;
  final VoidCallback? onClose;
  final String? closeLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Semantics(
      liveRegion: true,
      container: true,
      child: OcPressable(
        onTap: onClose,
        label: closeLabel == null ? null : '$text. $closeLabel',
        child: OcSurface(
          kind: OcSurfaceKind.card,
          radius: 18,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(children: [
            Icon(Icons.info_outline_rounded, size: 20, color: p.bad),
            const SizedBox(width: OcSpace.s),
            Expanded(child: Text(text, style: OcType.meta.copyWith(color: p.ink))),
            const SizedBox(width: OcSpace.s),
            Icon(Icons.close_rounded, size: 18, color: p.inkSoft),
          ]),
        ),
      ),
    );
  }
}
