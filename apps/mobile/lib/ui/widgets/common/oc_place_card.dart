import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'widgets.dart';

/// A place in a bubble: a pin, its name, and where exactly. What a tap does is under it ([OcBubble.foot]).
class OcPlaceCard extends StatelessWidget {
  const OcPlaceCard({super.key, required this.title, required this.lines, this.mine = false, this.onTap});

  final String title;

  /// "-1.95012, 30.06124", "Accurate to about 12 m"
  final List<String> lines;
  final bool mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return _Card(
      onTap: onTap,
      leading: Icon(Icons.location_on_outlined, size: 28, color: mine ? p.myText : p.action),
      title: title,
      lines: lines,
      mine: mine,
    );
  }
}

/// Someone on TalkBie in a bubble: their picture, name and @username.
class OcContactCard extends StatelessWidget {
  const OcContactCard({super.key, required this.name, this.handle, this.gradient, this.photo, this.mine = false, this.onTap});

  final String name;
  final String? handle, gradient, photo;
  final bool mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _Card(
        onTap: onTap,
        leading: OcAvatar(name: name, gradient: gradient, photo: photo, size: 44),
        title: name,
        lines: [?handle],
        mine: mine,
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.leading, required this.title, required this.lines, required this.mine, this.onTap});

  final Widget leading;
  final String title;
  final List<String> lines;
  final bool mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.oc, fg = mine ? p.myText : p.ink, soft = mine ? p.myText.withValues(alpha: .75) : p.inkSoft;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Row(children: [
        leading,
        const SizedBox(width: OcSpace.m),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: OcType.name.copyWith(color: fg)),
            for (final x in lines) Padding(padding: const EdgeInsets.only(top: 2), child: Text(x, style: OcType.meta.copyWith(color: soft))),
          ]),
        ),
      ]),
    );
  }
}
