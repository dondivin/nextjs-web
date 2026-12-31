import 'package:flutter/material.dart';

import '../../common/theme/oc_chat_look.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_bubble.dart';
import 'oc_pressable.dart';

/// A picture of a choice (a bubble shape, a wallpaper) with an action-coloured edge when it is the one picked, and its
/// name under it.
class OcPickTile extends StatelessWidget {
  const OcPickTile({super.key, required this.selected, required this.label, required this.onTap, required this.child});
  final bool selected;
  final String label;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: label,
      child: OcPressable(
        onTap: onTap,
        child: Column(children: [
          Expanded(
            child: AnimatedContainer(
              duration: context.motion(OcMotion.colour),
              curve: OcMotion.curve,
              width: double.infinity,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(borderRadius: OcShapes.r(18), border: Border.all(color: selected ? p.action : p.line, width: 2)),
              child: ExcludeSemantics(child: ClipRRect(borderRadius: OcShapes.r(14), child: child)),
            ),
          ),
          const SizedBox(height: 4),
          ExcludeSemantics(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: selected ? p.action : p.ink))),
        ]),
      ),
    );
  }
}

/// Two bubbles in the chosen look, or ([small]) two short ones as large as they are in a chat, so that a choice shows its shape: a small picture of a chat, not text to read (the phone's text size doesn't change it).
class OcChatPreview extends StatelessWidget {
  const OcChatPreview({super.key, required this.theirs, required this.mine, this.them, this.me, this.small = false});
  final String theirs, mine;

  /// who wrote them: shown where messages are lines, all on the same side
  final String? them, me;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final lines = context.ocLook.shape == OcBubbleShape.lines;
    return FittedBox(
        fit: BoxFit.scaleDown,
        child: MediaQuery.withNoTextScaling(child: Container(
          width: small ? 156 : 246,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            OcBubble(mine: false, author: lines ? them : null, text: theirs, time: small ? null : '20:05'),
            const SizedBox(height: 6),
            OcBubble(mine: true, author: lines ? me : null, text: mine, time: small ? null : '20:16'),
          ]),
        )),
      );
  }
}
