import 'package:flutter/material.dart';

import '../../../utils/format.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';

/// What something is made of: a still bar cut in parts, and under it each part's name and size. The parts are shades
/// of the action colour, the biggest the strongest, so it reads without knowing colours.
class OcShareBar extends StatelessWidget {
  const OcShareBar({super.key, required this.parts});

  /// name and bytes; empty ones are left out
  final List<(String, int)> parts;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final list = [for (final x in parts) if (x.$2 > 0) x]..sort((a, b) => b.$2.compareTo(a.$2));
    final total = list.fold(0, (n, x) => n + x.$2);
    Color shade(int i) => Color.lerp(p.action, p.card, (i * .17).clamp(0, .8))!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            height: 10,
            child: total == 0
                ? ColoredBox(color: p.line, child: const SizedBox.expand())
                : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (var i = 0; i < list.length; i++) ...[
                      if (i > 0) const SizedBox(width: 2),
                      // (at least a sliver, so a small part is still seen)
                      Expanded(flex: (list[i].$2 / total * 1000).round().clamp(12, 1000), child: ColoredBox(color: shade(i))),
                    ],
                  ]),
          ),
        ),
      ),
      if (list.isNotEmpty) ...[
        const SizedBox(height: OcSpace.m),
        Wrap(spacing: OcSpace.l, runSpacing: OcSpace.xs, children: [
          for (var i = 0; i < list.length; i++)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: shade(i), borderRadius: BorderRadius.circular(3))),
              const SizedBox(width: 6),
              Flexible(child: Text('${list[i].$1} ${OcFormat.size(list[i].$2)}', style: OcType.meta.copyWith(color: p.inkSoft))),
            ]),
        ]),
      ],
    ]);
  }
}
