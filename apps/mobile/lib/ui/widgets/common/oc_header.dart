import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_back_button.dart';

/// The top of a screen: a back button (when [onBack]), the title (24 / 600, or 34 when [large]) and actions.
class OcHeader extends StatelessWidget {
  const OcHeader({super.key, required this.title, this.subtitle, this.onBack, this.backLabel = 'Back', this.actions = const [], this.large = false, this.leading});

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final String backLabel;
  final List<Widget> actions;
  final bool large;

  /// in place of the back button (an avatar in a chat header)
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Padding(
      padding: EdgeInsets.fromLTRB(onBack == null ? OcSpace.screen : OcSpace.s, OcSpace.s, OcSpace.screen - 4, OcSpace.s),
      child: Row(children: [
        if (onBack != null) ...[OcBackButton(label: backLabel, onTap: onBack), const SizedBox(width: OcSpace.xs)],
        if (leading != null) ...[leading!, const SizedBox(width: OcSpace.m)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Semantics(
              header: true,
              child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: (large ? OcType.display : onBack != null || leading != null ? OcType.heading.copyWith(fontSize: 17) : OcType.title).copyWith(color: p.ink)),
            ),
            if (subtitle != null) Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: p.inkSoft)),
          ]),
        ),
        for (final a in actions) ...[const SizedBox(width: OcSpace.s), a],
      ]),
    );
  }
}
