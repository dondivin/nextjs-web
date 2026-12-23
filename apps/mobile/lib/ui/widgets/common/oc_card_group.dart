import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';

/// Rows grouped on one white card (radius 22), a hairline between them that starts under the text: the settings
/// groups, the actions at the top of a home tab ("New group", "Find groups").
class OcCardGroup extends StatelessWidget {
  const OcCardGroup({super.key, required this.children, this.indent = 64, this.margin = OcSpace.screen});

  final List<Widget> children;

  /// where the hairline starts (under the rows' text, past the icon)
  final double indent;

  /// from the screen's sides
  final double margin;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: margin),
      child: OcSurface(
        kind: OcSurfaceKind.card,
        radius: 22,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) Divider(height: 1, indent: indent, color: p.line), children[i]],
          ],
        ),
      ),
    );
  }
}
