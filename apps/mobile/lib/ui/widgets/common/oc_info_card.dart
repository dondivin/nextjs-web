import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';

/// One line of an [OcInfoCard].
class OcInfoLine {
  const OcInfoLine(this.label, this.value, {this.highlight = false});

  final String label;
  final String value;

  /// in the action colour (a status)
  final bool highlight;
}

/// A card of "label … value" lines (A7 "Asked at 20:14 / Status Waiting for the team").
class OcInfoCard extends StatelessWidget {
  const OcInfoCard({super.key, required this.lines});

  final List<OcInfoLine> lines;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcSurface(
      kind: OcSurfaceKind.card,
      radius: 24,
      padding: const EdgeInsets.all(OcSpace.l),
      child: Column(children: [
        for (var i = 0; i < lines.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
            child: Row(children: [
              Expanded(child: Text(lines[i].label, style: OcType.body.copyWith(fontWeight: FontWeight.w400, color: p.inkSoft))),
              Text(lines[i].value, style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: lines[i].highlight ? p.action : p.ink, fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
          ),
      ]),
    );
  }
}
