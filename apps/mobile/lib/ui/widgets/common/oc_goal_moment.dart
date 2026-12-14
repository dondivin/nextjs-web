import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_match_card.dart';
import 'oc_pressable.dart';

/// The goal moment: over the match room for a few seconds, the scoring team's crest, "GOAL", who and when, the
/// score, four quick reactions and the way back. Grows in once (still when the phone asks for less motion).
class OcGoalMoment extends StatelessWidget {
  const OcGoalMoment({
    super.key,
    required this.team,
    this.teamLogo,
    required this.title,
    required this.who,
    required this.line,
    required this.reactions,
    required this.onReact,
    required this.onClose,
    required this.closeLabel,
  });

  final String team;
  final String? teamLogo;

  /// "GOAL"
  final String title;

  /// "Dahl, 58'"
  final String who;

  /// "Harbour City 2–1"
  final String line;
  final List<({String key, String emoji, bool mine})> reactions;
  final ValueChanged<String> onReact;
  final VoidCallback onClose;
  final String closeLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final dark = Color.lerp(p.action, Colors.black, .55)!;
    final content = Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 132,
        height: 132,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: Colors.white24, width: 10)),
        child: OcCrest(team: team, logo: teamLogo, size: 76),
      ),
      const SizedBox(height: OcSpace.xl),
      Text(title, style: OcType.score(84).copyWith(color: Colors.white, height: 1)),
      const SizedBox(height: OcSpace.m),
      Text(who, style: OcType.heading.copyWith(color: Colors.white)),
      const SizedBox(height: OcSpace.s),
      Text(line, textAlign: TextAlign.center, style: OcType.score(34).copyWith(color: const Color(0xFFB8E2FF))),
      const SizedBox(height: OcSpace.xxl),
      Row(mainAxisSize: MainAxisSize.min, children: [
        for (final r in reactions)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: OcPressable(
              onTap: () => onReact(r.key),
              label: r.key,
              selected: r.mine,
              child: Container(
                width: 58,
                height: 58,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: r.mine ? .32 : .16), shape: BoxShape.circle),
                child: Text(r.emoji, style: const TextStyle(fontSize: 28)),
              ),
            ),
          ),
      ]),
      const SizedBox(height: OcSpace.xl),
      TextButton(key: const Key('goal-close'), onPressed: onClose, child: Text(closeLabel, style: OcType.body.copyWith(color: const Color(0xFFB8E2FF)))),
    ]);
    return Semantics(
      liveRegion: true,
      label: '$title. $who. $line',
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -.2), radius: 1.1, colors: [p.action, dark])),
          alignment: Alignment.center,
          child: SafeArea(
            child: context.reduceMotion
                ? content
                : TweenAnimationBuilder<double>(
                    tween: Tween(begin: .6, end: 1),
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.elasticOut,
                    builder: (context, v, child) => Transform.scale(scale: v, child: child),
                    child: content,
                  ),
          ),
        ),
      ),
    );
  }
}
