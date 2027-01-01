import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_inset.dart';

/// Which group or channel a page is about: its [picture], its name, a [line] under it ("Group · 24 members") and, when it is end-to-end
/// encrypted, a line that says so. Its own page and the page of an invite link show it the same way.
class OcGroupHead extends StatelessWidget {
  const OcGroupHead({super.key, required this.picture, required this.name, required this.line, this.over, this.encrypted, this.role, this.under, this.busy = false});

  final Widget picture;
  final String name, line;

  /// right under the picture ("Change photo", for its admins)
  final Widget? under;

  /// a new picture is on its way
  final bool busy;

  /// a few words over the name ("You're invited to join")
  final String? over;

  /// "Encrypted group"; null: it isn't
  final String? encrypted;

  /// what I am in it ("You own this group")
  final String? role;

  @override
  Widget build(BuildContext context) {
    final p = context.oc, quiet = OcType.meta.copyWith(color: p.inkSoft);
    return Column(children: [
      Stack(children: [picture, if (busy) const Positioned.fill(child: Center(child: CircularProgressIndicator.adaptive()))]),
      ?under,
      SizedBox(height: under == null ? OcSpace.l : OcSpace.s),
      if (over != null) ...[
        OcInset(Text(over!, textAlign: TextAlign.center, style: OcType.body.copyWith(color: p.inkSoft))),
        const SizedBox(height: 4),
      ],
      OcInset(Semantics(header: true, child: Text(name, textAlign: TextAlign.center, style: OcType.title.copyWith(color: p.ink)))),
      const SizedBox(height: 4),
      OcInset(Text(line, textAlign: TextAlign.center, style: quiet)),
      if (encrypted != null) ...[
        const SizedBox(height: 6),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.lock_outline_rounded, size: 14, color: p.inkSoft),
          const SizedBox(width: 4),
          Text(encrypted!, style: quiet),
        ]),
      ],
      if (role != null) ...[const SizedBox(height: 6), Text(role!, style: OcType.label.copyWith(color: p.action))],
    ]);
  }
}

/// What a group says about itself: its description, then its rules. Not to be shown when both are empty.
class OcGroupWords extends StatelessWidget {
  const OcGroupWords({super.key, required this.description, required this.rules, required this.rulesTitle});

  final String description, rules, rulesTitle;

  @override
  Widget build(BuildContext context) {
    final p = context.oc, words = OcType.body.copyWith(height: 1.45, color: p.ink);
    return OcInset(OcSurface(
      kind: OcSurfaceKind.card,
      radius: OcShapes.cardRadius,
      padding: const EdgeInsets.all(OcSpace.l),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (description.isNotEmpty) Text(description, style: words),
        if (description.isNotEmpty && rules.isNotEmpty) const SizedBox(height: OcSpace.m),
        if (rules.isNotEmpty) ...[
          Text(rulesTitle, style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: p.inkSoft)),
          const SizedBox(height: 4),
          Text(rules, style: words),
        ],
      ]),
    ));
  }
}
