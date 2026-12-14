import 'package:flutter/material.dart';

import '../../../utils/format.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_badge.dart';
import 'oc_pressable.dart';

/// A team's crest: its logo, else a shield with its initials.
class OcCrest extends StatelessWidget {
  const OcCrest({super.key, required this.team, this.logo, this.size = 26});

  final String team;
  final String? logo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final fallback = Container(
      width: size,
      height: size * 1.1,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: p.soft, borderRadius: BorderRadius.vertical(top: Radius.circular(size * .15), bottom: Radius.circular(size * .5))),
      child: Text(OcFormat.initials(team), style: OcType.label.copyWith(fontSize: size * .34, color: p.inkSoft)),
    );
    return ExcludeSemantics(
      child: logo == null || logo!.isEmpty
          ? fallback
          : Image.network(logo!, width: size, height: size * 1.1, fit: BoxFit.contain, errorBuilder: (_, _, _) => fallback),
    );
  }
}

/// A match room in the list (B1m): the live minute (or FT / kick-off), the competition and how many are here, the
/// unread count, both teams with crests and scores, and the last line of the room.
class OcMatchCard extends StatelessWidget {
  const OcMatchCard({
    super.key,
    required this.home,
    required this.away,
    this.homeLogo,
    this.awayLogo,
    this.homeScore,
    this.awayScore,
    required this.status,
    required this.info,
    this.live = false,
    this.finished = false,
    this.unread = 0,
    this.preview,
    this.onTap,
    this.onLongPress,
    this.semanticsLabel,
  });

  final String home, away;
  final String? homeLogo, awayLogo;
  final int? homeScore, awayScore;

  /// "67'", "FT", "20:45"
  final String status;

  /// "Premier Division · 2,184 here"
  final String info;
  final bool live;
  final bool finished;
  final int unread;
  final String? preview;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    Widget team(String name, String? logo, int? score) => Row(children: [
          OcCrest(team: name, logo: logo),
          const SizedBox(width: 10),
          Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontSize: 16, fontWeight: FontWeight.w600, color: p.ink))),
          if (score != null) Text('$score', style: OcType.score(28).copyWith(color: p.ink, height: .9)),
        ]);
    final statusTag = live
        ? Container(
            height: 22,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(color: p.bad, borderRadius: OcShapes.r(7)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const OcLiveDot(size: 6, color: Colors.white),
              const SizedBox(width: 5),
              Text(status, style: OcType.label.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
            ]),
          )
        : Container(
            height: 22,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.soft, borderRadius: OcShapes.r(7)),
            child: Text(status, style: OcType.label.copyWith(fontSize: 12.5, color: p.inkSoft)),
          );
    final card = OcSurface(
      kind: OcSurfaceKind.card,
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          statusTag,
          const SizedBox(width: 8),
          Expanded(child: Text(info, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: p.inkSoft))),
          if (unread > 0) OcBadge(count: unread),
        ]),
        const SizedBox(height: 8),
        team(home, homeLogo, homeScore),
        const SizedBox(height: 8),
        team(away, awayLogo, awayScore),
        if (preview != null && preview!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(preview!, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontSize: 14, fontWeight: FontWeight.w400, color: p.inkSoft)),
        ],
      ]),
    );
    return Semantics(
      label: semanticsLabel,
      child: OcPressable(onTap: onTap, onLongPress: onLongPress, scale: .98, child: Padding(padding: const EdgeInsets.symmetric(horizontal: OcSpace.l), child: card)),
    );
  }
}
