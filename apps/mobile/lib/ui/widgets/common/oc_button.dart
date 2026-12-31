import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_change.dart';
import 'oc_pressable.dart';

enum OcButtonKind {
  /// the action colour: the one main action of a screen
  main,

  /// a soft surface: second actions
  soft,

  /// text only
  plain,

  /// red text on a soft surface: leave, delete, block
  danger,

  /// red text only
  plainDanger,
}

/// The pill button (54 tall, radius 27; design V2-Foundations "Actions"). Shows a spinner while [busy].
class OcButton extends StatelessWidget {
  const OcButton({super.key, required this.label, this.onTap, this.kind = OcButtonKind.main, this.icon, this.busy = false, this.expand = false});

  final String label;
  final VoidCallback? onTap;
  final OcButtonKind kind;
  final IconData? icon;
  final bool busy;

  /// take the whole width
  final bool expand;

  /// (a number counting in it doesn't make it another button)
  String get _said => label.replaceAll(RegExp(r'\d+'), '');

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final fg = switch (kind) { OcButtonKind.main => p.onAction, OcButtonKind.danger || OcButtonKind.plainDanger => p.bad, OcButtonKind.soft => p.ink, OcButtonKind.plain => p.action };
    final inner = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: fg))
        else ...[
          if (icon != null) ...[Icon(icon, size: 20, color: fg), const SizedBox(width: OcSpace.s)],
          // (words too long for a small phone get a little smaller: a button is never cut)
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: OcType.button.copyWith(color: fg), maxLines: 1))),
        ],
      ],
    );
    final padded = SizedBox(height: OcShapes.buttonHeight, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 26), child: Center(widthFactor: expand ? null : 1, child: OcChange(value: (busy, icon, _said), child: inner))));
    final body = switch (kind) {
      OcButtonKind.main => OcSurface(kind: OcSurfaceKind.action, radius: OcShapes.buttonRadius, child: padded),
      OcButtonKind.soft || OcButtonKind.danger => OcSurface(kind: OcSurfaceKind.soft, radius: OcShapes.buttonRadius, child: padded),
      OcButtonKind.plain || OcButtonKind.plainDanger => padded,
    };
    return OcPressable(onTap: busy ? null : onTap, label: busy ? label : null, child: body);
  }
}

/// The round icon button (44, a card with a line; design "Search" button). [filled] uses the action colour.
class OcIconButton extends StatelessWidget {
  const OcIconButton({super.key, required this.icon, required this.label, this.onTap, this.filled = false, this.bare = false, this.over = false, this.size = OcShapes.tap, this.badge});

  final IconData icon;

  /// for screen readers: every icon button says what it does
  final String label;
  final VoidCallback? onTap;
  final bool filled;

  /// just the icon, no card behind it (a row of actions in a header, WhatsApp's way)
  final bool bare;

  /// it lies over a picture or a map: what is behind it must not show through
  final bool over;
  final double size;

  /// a small count or dot on the corner
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    Widget b = bare
        ? SizedBox.square(dimension: size, child: Icon(icon, size: 24, color: p.ink))
        : OcSurface(
            kind: filled ? OcSurfaceKind.action : over ? OcSurfaceKind.sheet : OcSurfaceKind.card,
            radius: size / 2,
            child: SizedBox.square(dimension: size, child: Icon(icon, size: 21, color: filled ? p.onAction : p.ink)),
          );
    // (the badge is drawn only: say its meaning in [label])
    if (badge != null) b = Stack(clipBehavior: Clip.none, children: [b, Positioned(top: -4, right: -4, child: ExcludeSemantics(child: badge!))]);
    return OcPressable(onTap: onTap, label: label, child: b);
  }
}

/// A link in the action colour (16 / 600); [muted]: soft ink, for a way out ("Continue as guest").
class OcTextLink extends StatelessWidget {
  const OcTextLink({super.key, required this.label, this.onTap, this.muted = false});

  final String label;
  final VoidCallback? onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,   // (its own place, not that of the row it stands in)
        child: OcPressable(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: OcShapes.tap),
            child: Align(widthFactor: 1, child: Text(label, textAlign: TextAlign.center, style: OcType.button.copyWith(color: muted ? context.oc.inkSoft : context.oc.action, fontWeight: muted ? FontWeight.w500 : null))),
          ),
        ),
      );
}
