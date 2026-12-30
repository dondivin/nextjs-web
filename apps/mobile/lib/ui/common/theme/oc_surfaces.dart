import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'oc_palette.dart';
import 'oc_style.dart';
import 'oc_theme.dart';
import 'oc_tokens.dart';

/// The kinds of surface the design styles (design/mobile/styles.css targets them by their background token).
enum OcSurfaceKind {
  /// --c cards, lists, fields' containers
  card,

  /// --c2 chips, inputs, secondary fills
  soft,

  /// --tb the other person's bubble
  theirBubble,

  /// --mb my bubble
  myBubble,

  /// --dk the bottom bar and overlays
  dock,

  /// --a the one filled action
  action,
}

/// How one surface looks in one style. Built only here: screens ask for "a card", never for "a glass card".
@immutable
class OcSurfaceLook {
  const OcSurfaceLook({this.color, this.gradient, this.shadows = const [], this.insets = const [], this.blur = 0});

  final Color? color;
  final Gradient? gradient;
  final List<BoxShadow> shadows;

  /// inner shadows (CSS `inset`): drawn by [OcSurface] over the background
  final List<BoxShadow> insets;

  /// frosted glass: blur of what is behind
  final double blur;
}

Color _mix(Color a, double share, Color b) => Color.lerp(b, a, share)!;   // CSS color-mix(in srgb, a share, b)

/// The design's rules (styles.css), one function: palette + style + kind → look.
OcSurfaceLook ocSurfaceLook(OcPalette p, OcStyle style, OcSurfaceKind kind) {
  Color base() => switch (kind) {
        OcSurfaceKind.card => p.card,
        OcSurfaceKind.soft => p.soft,
        OcSurfaceKind.theirBubble => p.theirBubble,
        OcSurfaceKind.myBubble => p.myBubble.solid,
        OcSurfaceKind.dock => p.dock,
        OcSurfaceKind.action => p.action,
      };
  final mine = kind == OcSurfaceKind.myBubble ? p.myBubble : null;
  OcSurfaceLook plain() => OcSurfaceLook(color: mine?.color ?? (mine == null ? base() : null), gradient: mine?.gradient);
  const white = Color(0xFFFFFFFF), black = Color(0xFF000000);

  switch (style) {
    case OcStyle.flat:
      // the design's base markup: cards and the dock carry a 1 px line; the dock is frosted
      switch (kind) {
        case OcSurfaceKind.card:
          return OcSurfaceLook(color: p.card, insets: [BoxShadow(spreadRadius: 1, color: p.line)]);
        case OcSurfaceKind.dock:
          return OcSurfaceLook(
            color: p.dock,
            blur: 18,
            shadows: const [BoxShadow(offset: Offset(0, 4), blurRadius: 20, color: Color(0x14000000))],   // (a soft lift, not a slab under it)
            insets: [BoxShadow(spreadRadius: 1, color: p.line)],
          );
        default:
          return plain();
      }
    case OcStyle.glass:
    case OcStyle.aurora:
      switch (kind) {
        case OcSurfaceKind.card:
          return OcSurfaceLook(
            color: p.card.withValues(alpha: .52),
            blur: 22,
            shadows: const [BoxShadow(offset: Offset(0, 14), blurRadius: 34, color: Color(0x1A000000))],
            insets: [const BoxShadow(offset: Offset(0, 1), color: Color(0x80FFFFFF)), BoxShadow(spreadRadius: 1, color: p.ink.withValues(alpha: .09))],
          );
        case OcSurfaceKind.theirBubble:
          return OcSurfaceLook(color: p.theirBubble.withValues(alpha: .55), blur: 16, insets: const [BoxShadow(spreadRadius: 1, color: Color(0x59FFFFFF))]);
        case OcSurfaceKind.dock:
          return OcSurfaceLook(color: p.card.withValues(alpha: .38), blur: 30);
        case OcSurfaceKind.action when style == OcStyle.aurora:
          return OcSurfaceLook(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [p.action, _mix(p.action, .6, const Color(0xFFF472B6))]));
        default:
          return plain();
      }
    case OcStyle.clay:
      switch (kind) {
        case OcSurfaceKind.card:
        case OcSurfaceKind.dock:
          return OcSurfaceLook(
            color: base(),
            shadows: [BoxShadow(offset: const Offset(0, 16), blurRadius: 30, spreadRadius: -10, color: p.ink.withValues(alpha: .24))],
            insets: [BoxShadow(offset: const Offset(-6, -8), blurRadius: 14, color: p.ink.withValues(alpha: .07)), const BoxShadow(offset: Offset(6, 6), blurRadius: 12, color: Color(0x99FFFFFF))],
          );
        case OcSurfaceKind.action:
          return OcSurfaceLook(
            color: p.action,
            shadows: [BoxShadow(offset: const Offset(0, 12), blurRadius: 22, spreadRadius: -8, color: p.action.withValues(alpha: .7))],
            insets: const [BoxShadow(offset: Offset(-4, -6), blurRadius: 10, color: Color(0x38000000)), BoxShadow(offset: Offset(4, 4), blurRadius: 8, color: Color(0x59FFFFFF))],
          );
        case OcSurfaceKind.theirBubble:
        case OcSurfaceKind.myBubble:
          final l = plain();
          return OcSurfaceLook(
            color: l.color,
            gradient: l.gradient,
            shadows: const [BoxShadow(offset: Offset(0, 8), blurRadius: 16, spreadRadius: -8, color: Color(0x40000000))],
            insets: const [BoxShadow(offset: Offset(-3, -4), blurRadius: 8, color: Color(0x14000000)), BoxShadow(offset: Offset(3, 3), blurRadius: 6, color: Color(0x73FFFFFF))],
          );
        default:
          return plain();
      }
    case OcStyle.soft:
      final dark = _mix(p.ground, .8, black), lit = _mix(p.ground, .55, white);
      switch (kind) {
        case OcSurfaceKind.card:
        case OcSurfaceKind.dock:
        case OcSurfaceKind.theirBubble:
          return OcSurfaceLook(color: p.ground, shadows: [BoxShadow(offset: const Offset(8, 8), blurRadius: 18, color: dark), BoxShadow(offset: const Offset(-8, -8), blurRadius: 18, color: lit)]);
        case OcSurfaceKind.action:
        case OcSurfaceKind.myBubble:
          final l = plain();
          return OcSurfaceLook(
            color: l.color,
            gradient: l.gradient,
            shadows: [BoxShadow(offset: const Offset(6, 6), blurRadius: 14, color: _mix(p.ground, .75, black)), BoxShadow(offset: const Offset(-6, -6), blurRadius: 14, color: lit)],
            insets: const [BoxShadow(offset: Offset(2, 2), blurRadius: 4, color: Color(0x40FFFFFF))],
          );
        case OcSurfaceKind.soft:
          return OcSurfaceLook(color: p.ground, insets: [BoxShadow(offset: const Offset(4, 4), blurRadius: 8, color: dark), BoxShadow(offset: const Offset(-4, -4), blurRadius: 8, color: lit)]);
      }
    case OcStyle.bold:
      switch (kind) {
        case OcSurfaceKind.card:
        case OcSurfaceKind.dock:
        case OcSurfaceKind.action:
          return OcSurfaceLook(color: kind == OcSurfaceKind.dock ? p.card : base(), shadows: [BoxShadow(offset: const Offset(5, 5), color: p.ink)], insets: [BoxShadow(spreadRadius: 2, color: p.ink)]);
        case OcSurfaceKind.theirBubble:
        case OcSurfaceKind.myBubble:
          final l = plain();
          return OcSurfaceLook(color: l.color, gradient: l.gradient, shadows: [BoxShadow(offset: const Offset(3, 3), color: p.ink)], insets: [BoxShadow(spreadRadius: 2, color: p.ink)]);
        default:
          return plain();
      }
  }
}

/// A surface of the design: decorates [child] the way the chosen style says for [kind].
class OcSurface extends StatelessWidget {
  const OcSurface({super.key, required this.kind, required this.child, this.radius = OcShapes.cardRadius, this.borderRadius, this.padding, this.look, this.shape});

  final OcSurfaceKind kind;
  final Widget child;
  final double radius;

  /// a shape other than equal corners (bubbles)
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;

  /// a look other than the style's for [kind], and an outline that isn't only corners (oc_bubble_style.dart)
  final OcSurfaceLook? look;
  final ShapeBorder? shape;

  @override
  Widget build(BuildContext context) {
    final t = OcTheme.of(context);
    final look = this.look ?? ocSurfaceLook(t.palette, t.style, kind);
    final br = borderRadius ?? OcShapes.r(radius);
    final shape = this.shape;
    Widget body = padding == null ? child : Padding(padding: padding!, child: child);
    if (look.insets.isNotEmpty) body = CustomPaint(foregroundPainter: _InsetShadows(look.insets, br, shape), child: body);
    if (shape != null) {
      Widget box = DecoratedBox(decoration: ShapeDecoration(shape: shape, color: look.color, gradient: look.gradient), child: body);
      if (look.blur > 0) {
        box = ClipPath(clipper: ShapeBorderClipper(shape: shape), child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: look.blur / 2, sigmaY: look.blur / 2), child: box));
      }
      return look.shadows.isEmpty ? box : DecoratedBox(decoration: ShapeDecoration(shape: shape, shadows: look.shadows), child: box);
    }
    Widget box = DecoratedBox(decoration: BoxDecoration(color: look.color, gradient: look.gradient, borderRadius: br), child: body);
    if (look.blur > 0) {
      box = ClipRRect(borderRadius: br, child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: look.blur / 2, sigmaY: look.blur / 2), child: box));
    }
    if (look.shadows.isEmpty) return box;
    return DecoratedBox(decoration: BoxDecoration(borderRadius: br, boxShadow: look.shadows), child: box);
  }
}

/// CSS `box-shadow: inset …`, which Flutter's BoxShadow can't do.
class _InsetShadows extends CustomPainter {
  _InsetShadows(this.shadows, this.radius, [this.shape]);
  final List<BoxShadow> shadows;
  final BorderRadius radius;
  final ShapeBorder? shape;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = radius.toRRect(Offset.zero & size);
    final outline = shape?.getOuterPath(Offset.zero & size);
    canvas.save();
    outline == null ? canvas.clipRRect(rrect) : canvas.clipPath(outline);
    for (final s in shadows) {
      if (s.blurRadius == 0 && s.offset == Offset.zero) {
        // a ring: inset 0 0 0 <spread> colour
        final w = s.spreadRadius;
        if (outline != null) {
          canvas.drawPath(outline, Paint()..style = PaintingStyle.stroke..strokeWidth = w * 2..color = s.color);   // (half of it is cut off)
          continue;
        }
        canvas.drawRRect(rrect.deflate(w / 2), Paint()..style = PaintingStyle.stroke..strokeWidth = w..color = s.color);
        continue;
      }
      final hole = rrect.shift(s.offset).deflate(s.spreadRadius);
      final outer = Path()..addRect((Offset.zero & size).inflate(s.blurRadius * 2 + s.offset.distance + 20));
      final path = Path.combine(PathOperation.difference, outer, outline == null ? (Path()..addRRect(hole)) : outline.shift(s.offset));
      final paint = Paint()..color = s.color;
      if (s.blurRadius > 0) paint.maskFilter = MaskFilter.blur(BlurStyle.normal, s.blurSigma);
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_InsetShadows old) => old.shadows != shadows || old.radius != radius || old.shape != shape;
}

/// The screen background of the chosen style: Glass and Aurora float colour blobs behind the glass (Aurora moves them),
/// Clay a soft wash, Bold the wash, Soft and Flat the ground. Night themes always use the ground.
class OcBackground extends StatefulWidget {
  const OcBackground({super.key, required this.child});
  final Widget child;

  @override
  State<OcBackground> createState() => _OcBackgroundState();
}

class _OcBackgroundState extends State<OcBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _aurora = AnimationController(vsync: this, duration: OcMotion.auroraLoop);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final t = OcTheme.of(context);
    final move = t.style == OcStyle.aurora && !t.palette.dark && !context.reduceMotion;
    if (move && !_aurora.isAnimating) _aurora.repeat(reverse: true);
    if (!move && _aurora.isAnimating) _aurora.stop();
  }

  @override
  void dispose() {
    _aurora.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = OcTheme.of(context);
    final p = t.palette;
    if (p.dark) return ColoredBox(color: p.ground, child: widget.child);
    switch (t.style) {
      case OcStyle.glass:
      case OcStyle.aurora:
        return AnimatedBuilder(
          animation: _aurora,
          builder: (context, child) => CustomPaint(painter: _Blobs(p, OcMotion.curve.transform(_aurora.value)), child: child),
          child: widget.child,
        );
      case OcStyle.clay:
        return DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.wash, _mix(p.wash, .55, p.ground)], stops: const [0, .7])),
          child: widget.child,
        );
      case OcStyle.bold:
        return ColoredBox(color: p.wash, child: widget.child);
      case OcStyle.flat:
        // the screens' base: linear-gradient(180deg, wash 0, ground 260px)
        return LayoutBuilder(
          builder: (context, c) => DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [p.wash, p.ground],
                stops: [0, c.maxHeight.isFinite && c.maxHeight > 260 ? 260 / c.maxHeight : 1],
              ),
            ),
            child: widget.child,
          ),
        );
      case OcStyle.soft:
        return ColoredBox(color: p.ground, child: widget.child);
    }
  }
}

/// The three radial blobs of styles.css (`radial-gradient(55% 38% at 12% 8%, …)` …), moved a little by Aurora.
class _Blobs extends CustomPainter {
  _Blobs(this.p, this.t);
  final OcPalette p;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = p.ground);
    final blobs = [
      (rx: .55, ry: .38, x: .12 + .18 * t, y: .08 + .12 * t, color: p.action.withValues(alpha: .5)),
      (rx: .50, ry: .36, x: .95 - .25 * t, y: .38 - .05 * t, color: _mix(p.action, .45, const Color(0xFF38BDF8))),
      (rx: .60, ry: .40, x: .25 + .10 * t, y: .92 - .2 * t, color: _mix(p.action, .35, const Color(0xFFF472B6))),
    ];
    for (final b in blobs) {
      canvas.save();
      canvas.translate(b.x * size.width, b.y * size.height);
      canvas.scale(b.rx * size.width, b.ry * size.height);
      final shader = RadialGradient(colors: [b.color, b.color.withValues(alpha: 0)], stops: const [0, .7]).createShader(Rect.fromCircle(center: Offset.zero, radius: 1));
      canvas.drawCircle(Offset.zero, 1, Paint()..shader = shader);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Blobs old) => old.t != t || old.p != p;
}

/// the CSS color-mix the styles use
Color ocMix(Color a, double share, Color b) => _mix(a, share, b);
