import 'package:flutter/material.dart';

import '../../../utils/format.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';

/// The unread count (action colour, "99+" over 99). [muted] greys it (muted chats).
class OcBadge extends StatelessWidget {
  const OcBadge({super.key, required this.count, this.muted = false, this.inverted = false, this.dot = false, this.small = false});

  /// on the corner of an icon (the dock): 17 tall, and it stays so, or it would hide the icon
  final bool small;

  /// marked as unread by me: a dot when there is no number
  final bool dot;

  final int count;
  final bool muted;

  /// on an action-coloured background (the picked dock item): swap the colours
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    if (count <= 0) {
      return dot ? Container(width: 13, height: 13, decoration: BoxDecoration(color: muted ? p.off : (inverted ? p.onAction : p.action), shape: BoxShape.circle)) : const SizedBox.shrink();
    }
    return Container(
      // (22 tall, taller with the phone's bigger text; no `alignment`, which would stretch it)
      constraints: BoxConstraints(minWidth: small ? 17 : 22, minHeight: small ? 17 : 22),
      padding: EdgeInsets.symmetric(horizontal: small ? 4 : 6),
      decoration: BoxDecoration(color: muted ? p.off : (inverted ? p.onAction : p.action), borderRadius: OcShapes.r(11)),
      child: Center(widthFactor: 1, heightFactor: 1, child: Text(count > 99 ? '99+' : OcFormat.compact(count), textScaler: small ? TextScaler.noScaling : null, style: (small ? OcType.badge : OcType.label).copyWith(color: muted ? p.ink : (inverted ? p.action : p.onAction)))),
    );
  }
}

/// The red "live" dot that breathes (still when the phone asks for less motion).
class OcLiveDot extends StatefulWidget {
  const OcLiveDot({super.key, this.size = 8, this.color});

  final double size;

  /// default: the "bad" red
  final Color? color;

  @override
  State<OcLiveDot> createState() => _OcLiveDotState();
}

class _OcLiveDotState extends State<OcLiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: OcMotion.live);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.reduceMotion ? _c.stop() : _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 1.0, end: .35).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
        child: Container(width: widget.size, height: widget.size, decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color ?? context.oc.bad)),
      );
}

/// "LIVE 67'": the live label of a match.
class OcLiveTag extends StatelessWidget {
  const OcLiveTag({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        const OcLiveDot(),
        const SizedBox(width: 6),
        Text(text, style: OcType.label.copyWith(color: context.oc.bad)),
      ]);
}
