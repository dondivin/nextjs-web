import 'package:flutter/painting.dart';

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
}
