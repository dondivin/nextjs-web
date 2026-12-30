import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_skeleton.dart';

/// Groups of digits two people (or two phones) compare: a chat's security code, a new device's code.
class OcCodeCard extends StatelessWidget {
  const OcCodeCard({super.key, required this.groups, this.columns, this.label});

  final List<String> groups;

  /// so many groups in each line, bigger (null: as many as fit)
  final int? columns;

  /// what a screen reader says before the digits
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.oc, n = columns;
    Widget group(String g) => Text(
          g,
          style: (n == null ? OcType.name : OcType.title).copyWith(letterSpacing: 1.5, fontFeatures: const [FontFeature.tabularFigures()], color: p.ink),
        );
    return Semantics(
      label: label == null ? null : '$label ${groups.join(', ')}',
      excludeSemantics: label != null,
      child: OcSurface(
        kind: OcSurfaceKind.card,
        radius: 22,
        padding: const EdgeInsets.all(OcSpace.l),
        child: n == null
            ? Wrap(alignment: WrapAlignment.center, spacing: OcSpace.m, runSpacing: OcSpace.s, children: [for (final g in groups) group(g)])
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < groups.length; i += n)
                    Padding(
                      padding: EdgeInsets.only(top: i == 0 ? 0 : OcSpace.m),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        for (final (at, g) in groups.skip(i).take(n).indexed) Padding(padding: EdgeInsets.only(left: at == 0 ? 0 : OcSpace.l), child: group(g)),
                      ]),
                    ),
                ]),
              ),
      ),
    );
  }
}

/// The place of an [OcCodeCard] while its code is made or fetched: what is going on, over shimmering digits.
class OcCodeWaiting extends StatelessWidget {
  const OcCodeWaiting({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        liveRegion: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(text, style: OcType.row.copyWith(color: context.oc.ink)),
          const SizedBox(height: OcSpace.m),
          ExcludeSemantics(
            child: OcSkeleton(
              child: Column(children: [
                for (var line = 0; line < 2; line++)
                  Padding(
                    padding: EdgeInsets.only(top: line == 0 ? 0 : OcSpace.m),
                    child: Row(children: [
                      for (var i = 0; i < 3; i++) Expanded(child: Padding(padding: EdgeInsets.only(left: i == 0 ? 0 : OcSpace.m), child: const OcSkeletonBox(height: 32, radius: 10))),
                    ]),
                  ),
              ]),
            ),
          ),
        ]),
      );
}
