import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'widgets.dart';

typedef OcLangRow = ({Key key, String name, String? detail, bool on, VoidCallback onTap});

/// A page to pick one language: what happens with the message in words ([about]), then the languages in a card.
class OcLangPage extends StatelessWidget {
  const OcLangPage({super.key, required this.title, required this.backLabel, required this.about, required this.rows, this.top});

  final String title, backLabel, about;
  final List<OcLangRow> rows;

  /// a setting over the languages
  final Widget? top;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: backLabel,
      title: title,
      children: [
        OcInset(Text(about, style: OcType.body.copyWith(color: p.inkSoft))),
        if (top != null) OcInset(OcSurface(kind: OcSurfaceKind.card, radius: 22, child: top!), margin: OcSpace.l),
        OcInset(OcSurface(
          kind: OcSurfaceKind.card,
          radius: 22,
          child: Column(children: [
            for (final (i, l) in rows.indexed) ...[
              if (i > 0) Divider(height: 1, indent: 16, color: p.line),
              Semantics(
                inMutuallyExclusiveGroup: true,
                checked: l.on,
                child: OcListRow(key: l.key, title: l.name, subtitleLines: 2, subtitle: l.detail, trailing: OcMark(l.on), onTap: l.onTap),
              ),
            ],
          ]),
        ), margin: OcSpace.l),
      ],
    );
  }
}
