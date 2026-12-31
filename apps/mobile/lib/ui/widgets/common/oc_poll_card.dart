import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_change.dart';

/// One answer of a poll: how many chose it, and whether I did.
typedef OcPollRow = ({String label, int count, bool mine, String semantics});

/// A poll in a bubble: the question, "Choose one", an answer per row with its count and a bar as long as its share.
/// How many voted is under it, next to the time ([OcBubbleAction]).
class OcPollCard extends StatelessWidget {
  const OcPollCard({super.key, required this.question, required this.hint, required this.rows, required this.people, this.multi = false, this.mine = false, this.onPick});

  final String question, hint;
  final List<OcPollRow> rows;

  /// how many voted: a full bar is everyone
  final int people;
  final bool multi, mine;

  /// null: no voting here
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final fg = mine ? p.myText : p.ink, soft = mine ? p.myText.withValues(alpha: .75) : p.inkSoft, strong = mine ? p.myText : p.action;
    return SizedBox(
      width: 270,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(question, style: OcType.name.copyWith(color: fg)),
        const SizedBox(height: 2),
        Text(hint, style: OcType.meta.copyWith(color: soft)),
        const SizedBox(height: OcSpace.xs),
        for (final (i, r) in rows.indexed)
          Semantics(
            label: r.semantics,
            checked: r.mine,
            inMutuallyExclusiveGroup: !multi,
            button: onPick != null,
            excludeSemantics: true,
            onTap: onPick == null ? null : () => onPick!(i),
            child: GestureDetector(
              key: Key('poll-pick-$i'),
              behavior: HitTestBehavior.opaque,
              onTap: onPick == null ? null : () => onPick!(i),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: OcShapes.tap),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    OcMark(r.mine, square: multi, color: strong, offColor: soft),
                    const SizedBox(width: OcSpace.s),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(child: Text(r.label, style: OcType.body.copyWith(fontWeight: r.mine ? FontWeight.w700 : FontWeight.w500, color: fg))),
                          if (r.count > 0) Padding(padding: const EdgeInsets.only(left: OcSpace.s), child: OcChange(value: r.count, child: Text('${r.count}', style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: fg)))),
                        ]),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: ColoredBox(
                            color: fg.withValues(alpha: .14),
                            child: SizedBox(
                              height: 6,
                              child: AnimatedFractionallySizedBox(duration: context.motion(OcMotion.page), curve: OcMotion.pageCurve, alignment: AlignmentDirectional.centerStart, widthFactor: people == 0 ? 0 : (r.count / people).clamp(0.0, 1.0), child: ColoredBox(color: strong)),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
