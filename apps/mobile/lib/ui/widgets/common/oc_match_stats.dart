import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';

/// The pieces of C12 Match stats: tabs with an underline, a statistic with its two bars, the pitch with both
/// line-ups, a moment of the timeline, and an odds cell.

/// Tabs sharing the width (a long word shrinks rather than hiding the last tab), the picked one underlined in the action colour, a hairline under all of them (C12 "Stats · Line-ups").
class OcTabBar extends StatelessWidget {
  const OcTabBar({super.key, required this.items, required this.selected, required this.onSelect});

  final List<String> items;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Container(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
      padding: const EdgeInsets.symmetric(horizontal: OcSpace.l),
      child: Row(children: [
        for (var i = 0; i < items.length; i++)
          Expanded(
            child: OcPressable(
              onTap: () => onSelect(i),
              selected: i == selected,
              label: items[i],
              scale: 1,
              child: Container(
                constraints: const BoxConstraints(minHeight: OcShapes.tap),
                alignment: Alignment.center,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: i == selected ? p.action : Colors.transparent, width: 2.5))),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(items[i], maxLines: 1, style: OcType.body.copyWith(fontWeight: i == selected ? FontWeight.w700 : FontWeight.w500, color: i == selected ? p.ink : p.inkSoft)),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// One statistic: "58%  Possession  42%", then each team's bar growing from the middle (the bigger value in bold).
class OcStatRow extends StatelessWidget {
  const OcStatRow({super.key, required this.label, required this.home, required this.away, required this.homeShare});

  final String label;
  final String home, away;

  /// the home team's part, 0–1
  final double homeShare;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final share = homeShare.clamp(0.0, 1.0);
    Widget value(String v, bool lead) => Text(v, style: OcType.meta.copyWith(color: p.ink, fontWeight: lead ? FontWeight.w700 : FontWeight.w500));
    Widget bar(double part, Color c, {required bool right}) => Expanded(
          child: Container(
            height: 5,
            decoration: BoxDecoration(color: p.soft, borderRadius: OcShapes.r(3)),
            alignment: right ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(widthFactor: part, child: Container(decoration: BoxDecoration(color: c, borderRadius: OcShapes.r(3)))),
          ),
        );
    return Semantics(
      label: '$label: $home, $away',
      excludeSemantics: true,
      child: Column(children: [
        Row(children: [
          value(home, share > .5),
          Expanded(child: Text(label, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: p.inkSoft))),
          value(away, share < .5),
        ]),
        const SizedBox(height: 6),
        Row(children: [bar(share, p.action, right: false), const SizedBox(width: 4), bar(1 - share, p.inkSoft, right: true)]),
      ]),
    );
  }
}

/// A player on the pitch: the shirt number in a disc and the name under it.
class OcPitchPlayer {
  const OcPitchPlayer({required this.name, this.number, this.captain = false});
  final String name;
  final int? number;
  final bool captain;
}

/// The pitch (C12l): the away team at the top attacking down, the home team at the bottom attacking up; each team
/// in rows from its goal out (keeper, defence, midfield, attack), drawn as shirt numbers with the names under them.
class OcPitch extends StatelessWidget {
  const OcPitch({super.key, required this.home, required this.away});

  /// rows from the goal out
  final List<List<OcPitchPlayer>> home, away;

  static const _grass = Color(0xFF2B6A45), _stripe = Color(0xFF27613F), _chalk = Color(0xBFFFFFFF);

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final awayColour = p.ink.computeLuminance() < .5 ? const Color(0xFF1C3460) : const Color(0xFF3B5B95);
    Widget disc(OcPitchPlayer x, Color c) => SizedBox(
          width: 64,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
              child: Text(x.number?.toString() ?? '', style: OcType.badge.copyWith(color: Colors.white)),
            ),
            const SizedBox(height: 2),
            Text(
              (x.name.split(' ').last) + (x.captain ? ' (C)' : ''),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: OcType.badge.copyWith(color: Colors.white),
            ),
          ]),
        );
    Widget half(List<List<OcPitchPlayer>> rows, Color c, {required bool top}) {
      final ordered = top ? rows : rows.reversed.toList();
      return Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          for (final r in ordered)
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (final x in r) Flexible(child: disc(x, c))]),
        ]),
      );
    }

    final names = [for (final r in [...home, ...away]) for (final x in r) x.name].join(', ');
    return Semantics(
      label: names,
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: .68,
        child: ClipRRect(
          borderRadius: OcShapes.r(OcShapes.cardRadius),
          child: CustomPaint(
            painter: _PitchPainter(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              child: Column(children: [
                if (away.isNotEmpty) half(away, awayColour, top: true) else const Spacer(),
                if (home.isNotEmpty) half(home, p.action, top: false) else const Spacer(),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _PitchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = OcPitch._grass);
    final band = s.height / 10;
    for (var i = 1; i < 10; i += 2) {
      canvas.drawRect(Rect.fromLTWH(0, band * i, s.width, band), Paint()..color = OcPitch._stripe);
    }
    final line = Paint()
      ..color = OcPitch._chalk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    const m = 10.0;
    canvas.drawRect(Rect.fromLTWH(m, m, s.width - 2 * m, s.height - 2 * m), line);
    canvas.drawLine(Offset(m, s.height / 2), Offset(s.width - m, s.height / 2), line);
    canvas.drawCircle(Offset(s.width / 2, s.height / 2), s.width * .13, line);
    final bw = s.width * .46, bh = s.height * .13;
    canvas.drawRect(Rect.fromLTWH((s.width - bw) / 2, m, bw, bh), line);
    canvas.drawRect(Rect.fromLTWH((s.width - bw) / 2, s.height - m - bh, bw, bh), line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// One moment of the timeline (C12t): the minute in a disc on the centre line, the home team's moments on the
/// left and the away team's on the right; goals get a target mark over the minute.
class OcTimelineRow extends StatelessWidget {
  const OcTimelineRow({super.key, required this.clock, required this.title, this.text, this.right = false, this.goal = false, this.centre = false, this.tint});

  final String clock, title;
  final String? text;

  /// the away team's side
  final bool right;
  final bool goal;

  /// a moment of the match itself (half-time): the text on the left, as in the design
  final bool centre;

  /// the title's colour (cards)
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final words = Column(
      crossAxisAlignment: right ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, textAlign: right ? TextAlign.start : TextAlign.end, style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: tint ?? p.ink)),
        if (text != null && text!.isNotEmpty) Text(text!, textAlign: right ? TextAlign.start : TextAlign.end, style: OcType.tiny.copyWith(color: p.inkSoft)),
      ],
    );
    return Semantics(
      label: [clock, title, ?text].join(', '),
      excludeSemantics: true,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: Align(alignment: Alignment.centerRight, child: right ? null : words)),
          SizedBox(
            width: 70,
            child: Stack(alignment: Alignment.center, children: [
              Center(child: Container(width: 1, color: p.line)),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: p.card, shape: BoxShape.circle, border: Border.all(color: p.line)),
                  // ("90+3'" and big system text: it gets smaller to stay in the circle)
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (goal) Icon(Icons.adjust_rounded, size: 13, color: p.action),
                    Text(clock, style: OcType.badge.copyWith(color: p.ink)),
                  ])),
                  ),
                ),
              ),
            ]),
          ),
          Expanded(child: Align(alignment: Alignment.centerLeft, child: right ? words : null)),
        ]),
      ),
    );
  }
}

/// One price (C12o): what it is for ("Home", "Draw") over the price; the outcome that came true is filled.
class OcOddCell extends StatelessWidget {
  const OcOddCell({super.key, required this.label, required this.odd, this.won = false});

  final String label, odd;
  final bool won;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final ink = won ? p.onAction : p.ink;
    return Semantics(
      label: '$label $odd',
      selected: won,
      excludeSemantics: true,
      child: Container(
        height: 64,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: won ? p.action : p.soft, borderRadius: OcShapes.r(OcShapes.softRadius)),
        padding: const EdgeInsets.all(4),
        child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: OcType.tiny.copyWith(color: ink)),
          const SizedBox(height: 2),
          Text(odd, style: OcType.score(20).copyWith(color: ink)),
        ])),
      ),
    );
  }
}
