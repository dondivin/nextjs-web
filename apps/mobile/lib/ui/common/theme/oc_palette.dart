import 'package:flutter/painting.dart';

/// [c] as it is when it can be read on [on] (4.5 to 1), else as little closer to [ink] as it takes: a name in the colour
/// its owner picked, on any theme.
Color ocLegible(Color c, {required Color on, required Color ink}) {
  final back = on.computeLuminance();
  bool reads(Color x) {
    final l = x.computeLuminance();
    return (l > back ? (l + .05) / (back + .05) : (back + .05) / (l + .05)) >= 4.5;
  }

  for (var t = 0.0; t < 1; t += .1) {
    final x = Color.lerp(c, ink, t)!;
    if (reads(x)) return x;
  }
  return ink;
}

/// "My bubble" can be a plain colour or a gradient (the Dusk theme): one paint for both.
class OcPaint {
  const OcPaint.color(Color this.color)
      : gradient = null;
  const OcPaint.gradient(LinearGradient this.gradient)
      : color = null;

  final Color? color;
  final LinearGradient? gradient;

  /// The colour to use where only one colour fits (borders, icons): the gradient's first stop.
  Color get solid => color ?? gradient!.colors.first;

  /// between two paints (a colour and a gradient: at the half)
  static OcPaint lerp(OcPaint a, OcPaint b, double t) => a.color != null && b.color != null
      ? OcPaint.color(Color.lerp(a.color, b.color, t)!)
      : a.gradient != null && b.gradient != null
      ? OcPaint.gradient(LinearGradient.lerp(a.gradient, b.gradient, t)!)
      : t < .5 ? a : b;

  BoxDecoration decoration({BorderRadiusGeometry? borderRadius}) => BoxDecoration(color: color, gradient: gradient, borderRadius: borderRadius);
}

/// One colour theme of the design: the 17 tokens of design/mobile/tokens.json (docs/MOBILE-APP-DESIGN.md §4.1).
/// The values come from lib/ui/common/theme/oc_palettes.g.dart (generated: `dart run tool/gen_tokens.dart`).
class OcPalette {
  const OcPalette({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.dark,
    required this.nightId,
    required this.ground,
    required this.wash,
    required this.card,
    required this.soft,
    required this.ink,
    required this.inkSoft,
    required this.action,
    required this.onAction,
    required this.line,
    required this.off,
    required this.bad,
    required this.ok,
    required this.myBubble,
    required this.myText,
    required this.myMeta,
    required this.theirBubble,
    required this.dock,
    this.tick,
    this.paper,
  });

  final String id;
  final String label;
  final String subtitle;

  /// A night theme (dark surfaces, light ink).
  final bool dark;

  /// Its night version (null when this one has none, or is itself the night version).
  final String? nightId;

  /// --g page background
  final Color ground;

  /// --w top-of-screen tint, gradient start
  final Color wash;

  /// --c card / surface
  final Color card;

  /// --c2 soft surface (chips, inputs, secondary fills)
  final Color soft;

  /// --i main text, icons
  final Color ink;

  /// --i2 secondary text
  final Color inkSoft;

  /// --a the one filled button, links, active tab
  final Color action;

  /// --oa text / icon on [action]
  final Color onAction;

  /// --ln hairline (borders, dividers)
  final Color line;

  /// --off disabled, switch track off
  final Color off;

  /// --bad danger / error
  final Color bad;

  /// --ok success / online
  final Color ok;

  /// --mb my bubble background (a colour or a gradient)
  final OcPaint myBubble;

  /// --mt my bubble text
  final Color myText;

  /// --mm my bubble meta (time, ticks)
  final Color myMeta;

  /// --tb their bubble background
  final Color theirBubble;

  /// --dk dock / bar glass (bottom tab bar, overlays)
  final Color dock;

  /// --tk (chat themes) the ticks of a message that was read; null: [myText]
  final Color? tick;

  /// --wp (chat themes) behind the drawings of the doodle wallpaper; null: [ground]
  final OcPaint? paper;

  /// on the way from [a] to [b]: the colours only, the rest is [b]'s
  static OcPalette lerp(OcPalette a, OcPalette b, double t) {
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    return OcPalette(
      id: b.id,
      label: b.label,
      subtitle: b.subtitle,
      dark: b.dark,
      nightId: b.nightId,
      ground: c(a.ground, b.ground),
      wash: c(a.wash, b.wash),
      card: c(a.card, b.card),
      soft: c(a.soft, b.soft),
      ink: c(a.ink, b.ink),
      inkSoft: c(a.inkSoft, b.inkSoft),
      action: c(a.action, b.action),
      onAction: c(a.onAction, b.onAction),
      line: c(a.line, b.line),
      off: c(a.off, b.off),
      bad: c(a.bad, b.bad),
      ok: c(a.ok, b.ok),
      myBubble: OcPaint.lerp(a.myBubble, b.myBubble, t),
      myText: c(a.myText, b.myText),
      myMeta: c(a.myMeta, b.myMeta),
      theirBubble: c(a.theirBubble, b.theirBubble),
      dock: c(a.dock, b.dock),
      tick: b.tick,
      paper: b.paper,
    );
  }

  /// the same theme with other colours for what is written in my bubble (one that isn't filled)
  OcPalette withMine({required Color text, required Color meta}) => OcPalette(
        id: id,
        label: label,
        subtitle: subtitle,
        dark: dark,
        nightId: nightId,
        ground: ground,
        wash: wash,
        card: card,
        soft: soft,
        ink: ink,
        inkSoft: inkSoft,
        action: action,
        onAction: onAction,
        line: line,
        off: off,
        bad: bad,
        ok: ok,
        myBubble: myBubble,
        myText: text,
        myMeta: meta,
        theirBubble: theirBubble,
        dock: dock,
        tick: tick == null ? null : ok,   // (made for the filled bubble)
        paper: paper,
      );
}
