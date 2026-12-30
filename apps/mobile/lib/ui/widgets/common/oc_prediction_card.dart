import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';

/// One choice of a prediction poll.
class OcPollOption {
  const OcPollOption({required this.id, required this.label, this.share = 0, this.mine = false, this.right = false});

  final String id;
  final String label;

  /// 0–1 of the votes
  final double share;
  final bool mine;

  /// the outcome that came true
  final bool right;
}

/// I2 Prediction poll: "Prediction · closes at kick-off", the question, a row per choice (filled to its share once I
/// voted or it closed; mine outlined), and a line under it ("1,207 votes · +10 if you're right").
class OcPredictionCard extends StatelessWidget {
  const OcPredictionCard({
    super.key,
    required this.caption,
    required this.question,
    required this.options,
    required this.footer,
    required this.showShares,
    this.onPick,
    this.onMore,
    this.moreLabel,
    this.onClose,
    this.closeLabel = 'Close',
  });

  final String caption, question, footer;
  final List<OcPollOption> options;

  /// the bars and percentages (after my vote, or once it closed)
  final bool showShares;

  /// null = closed
  final ValueChanged<String>? onPick;

  /// "My predictions"
  final VoidCallback? onMore;
  final String? moreLabel;
  final VoidCallback? onClose;
  final String closeLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    Widget option(OcPollOption o) {
      final pct = '${(o.share * 100).round()}%';
      return Padding(
        padding: const EdgeInsets.only(top: OcSpace.s),
        child: OcPressable(
          onTap: onPick == null ? null : () => onPick!(o.id),
          selected: o.mine,
          scale: .99,
          label: showShares ? '${o.label}, $pct' : o.label,
          child: Container(
            height: 48,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: p.soft,
              borderRadius: OcShapes.r(OcShapes.softRadius),
              border: Border.all(color: o.mine ? p.action : (o.right ? p.ok : Colors.transparent), width: 2),
            ),
            child: Stack(fit: StackFit.expand, children: [
              if (showShares)
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: o.share.clamp(0.0, 1.0),
                  child: Container(color: (o.right ? p.ok : p.action).withValues(alpha: .22)),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: OcSpace.l),
                child: Row(children: [
                  Expanded(child: Text(o.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontWeight: o.mine ? FontWeight.w700 : FontWeight.w500, color: p.ink))),
                  if (o.right) ...[Icon(Icons.check_rounded, size: 18, color: p.ok), const SizedBox(width: 6)],
                  if (showShares) Text(pct, style: OcType.score(20).copyWith(color: p.ink)),
                ]),
              ),
            ]),
          ),
        ),
      );
    }

    return OcSurface(
      kind: OcSurfaceKind.card,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.m, OcSpace.xs, OcSpace.m),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(Icons.bar_chart_rounded, size: 18, color: p.action),
          const SizedBox(width: 6),
          Expanded(child: Text(caption, style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: p.action))),
          if (onClose != null) IconButton(tooltip: closeLabel, onPressed: onClose, visualDensity: VisualDensity.compact, icon: Icon(Icons.close_rounded, size: 18, color: p.inkSoft)),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: OcSpace.m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(question, style: OcType.heading.copyWith(color: p.ink)),
            for (final o in options) option(o),
            const SizedBox(height: OcSpace.s),
            Row(children: [
              Expanded(child: Text(footer, style: OcType.tiny.copyWith(color: p.inkSoft))),
              if (onMore != null && moreLabel != null)
                TextButton(key: const Key('poll-more'), onPressed: onMore, child: Text(moreLabel!, style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: p.action))),
            ]),
          ]),
        ),
      ]),
    );
  }
}
