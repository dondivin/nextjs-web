import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_badge.dart';
import 'oc_match_card.dart';
import 'oc_pressable.dart';

/// The top of a match room (C11): both teams with crests, the score, and the minute (live), "FT" or the kick-off.
class OcMatchHeader extends StatelessWidget {
  const OcMatchHeader({super.key, required this.home, required this.away, this.homeLogo, this.awayLogo, this.homeScore, this.awayScore, required this.status, this.live = false, this.onTap, this.tapLabel});

  final String home, away;
  final String? homeLogo, awayLogo;
  final int? homeScore, awayScore;

  /// "67'", "FT", "20:45"
  final String status;
  final bool live;

  /// opens the match stats (C12); [tapLabel] says so to screen readers
  final VoidCallback? onTap;
  final String? tapLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final score = homeScore == null && awayScore == null ? '–' : '${homeScore ?? 0}–${awayScore ?? 0}';
    Widget team(String name, String? logo, {required bool right}) => Expanded(
          child: Row(mainAxisAlignment: right ? MainAxisAlignment.end : MainAxisAlignment.start, children: [
            if (!right) ...[OcCrest(team: name, logo: logo, size: 30), const SizedBox(width: 8)],
            Flexible(child: Text(name, maxLines: 2, textAlign: right ? TextAlign.end : TextAlign.start, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: p.ink))),
            if (right) ...[const SizedBox(width: 8), OcCrest(team: name, logo: logo, size: 30)],
          ]),
        );
    final card = Semantics(
      label: ['$home $score $away, $status', ?tapLabel].join(', '),
      button: onTap != null,
      excludeSemantics: true,
      child: OcSurface(
        kind: OcSurfaceKind.card,
        radius: 24,
        padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.m, OcSpace.l, OcSpace.m),
        child: Row(children: [
          team(home, homeLogo, right: false),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: OcSpace.m),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(score, style: OcType.score(36).copyWith(color: p.ink)),
              const SizedBox(height: 4),
              Container(
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 7),
                decoration: BoxDecoration(color: live ? p.bad : p.soft, borderRadius: OcShapes.r(6)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (live) ...[const OcLiveDot(size: 5, color: Colors.white), const SizedBox(width: 4)],
                  Text(status, style: OcType.label.copyWith(fontSize: 11.5, color: live ? Colors.white : p.inkSoft)),
                ]),
              ),
            ]),
          ),
          team(away, awayLogo, right: true),
        ]),
      ),
    );
    return onTap == null ? card : OcPressable(onTap: onTap, scale: .98, child: card);
  }
}
