import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'oc_hue.dart';
import 'oc_palette.dart';
import 'oc_style.dart';
import 'oc_theme.dart';
import 'oc_tokens.dart';

/// The kinds of surface the design styles (design/mobile/styles.css targets them by their background token).
enum OcSurfaceKind {
  /// --c cards, lists, fields' containers
  card,

  /// a card over other content: sheets, dialogs, menus, what is written on a wallpaper or a map. As a card, but what is behind it
  /// never makes its words hard to read
  sheet,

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
  const OcSurfaceLook({this.color, this.gradient, this.shadows = const [], this.insets = const [], this.rim, this.blur = 0});

  final Color? color;
  final Gradient? gradient;
  final List<BoxShadow> shadows;

  /// inner shadows (CSS `inset`): drawn by [OcSurface] over the background
  final List<BoxShadow> insets;

  /// the light on the edge of glass: strong at the top, almost gone at the bottom
  final Gradient? rim;

  /// it can be seen through: its shadow is drawn around it only, never under it
  bool get seeThrough => gradient == null && (color == null || color!.a < 1);

  /// frosted glass: blur of what is behind
  final double blur;
}

Color _mix(Color a, double share, Color b) => Color.lerp(b, a, share)!;   // CSS color-mix(in srgb, a share, b)

LinearGradient _rim(double top, double bottom) =>
    LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.fromRGBO(255, 255, 255, top), Color.fromRGBO(255, 255, 255, bottom)]);

/// The design's rules (styles.css), one function: palette + style + kind → look. The design draws its styles by day; at night light
/// and shadow are its own here (a white glow or a black slab is no light at night).
/// [bar]: it goes from one side of the screen to the other (the message bar): only its top edge is drawn.
OcSurfaceLook ocSurfaceLook(OcPalette p, OcStyle style, OcSurfaceKind kind, {bool bar = false}) {
  final night = p.dark;
  Color base() => switch (kind) {
        OcSurfaceKind.card || OcSurfaceKind.sheet => p.card,
        OcSurfaceKind.soft => p.soft,
        OcSurfaceKind.theirBubble => p.theirBubble,
        OcSurfaceKind.myBubble => p.myBubble.solid,
        OcSurfaceKind.dock => p.dock,
        OcSurfaceKind.action => p.action,
      };
  final mine = kind == OcSurfaceKind.myBubble ? p.myBubble : null;
  OcSurfaceLook plain() => OcSurfaceLook(color: mine?.color ?? (mine == null ? base() : null), gradient: mine?.gradient);
  const white = Color(0xFFFFFFFF), black = Color(0xFF000000);
  Color light(double a) => white.withValues(alpha: a);
  Color shade(double a) => black.withValues(alpha: a);

  switch (style) {
    case OcStyle.flat:
      // the design's base markup: cards and the dock carry a 1 px line; the dock is frosted
      switch (kind) {
        case OcSurfaceKind.card:
        case OcSurfaceKind.sheet:
          return OcSurfaceLook(color: p.card, insets: [BoxShadow(spreadRadius: 1, color: p.line)]);
        case OcSurfaceKind.dock:
          return OcSurfaceLook(
            color: p.dock,
            blur: 18,
            shadows: bar ? const [] : [BoxShadow(offset: const Offset(0, 4), blurRadius: 20, color: shade(night ? .3 : .08))],   // (a soft lift, not a slab under it)
            insets: [BoxShadow(spreadRadius: 1, color: p.line)],
          );
        case OcSurfaceKind.theirBubble:
          // (almost the colour of the top of the page in many themes: a thin edge, around the tail too)
          return OcSurfaceLook(color: p.theirBubble, insets: [BoxShadow(spreadRadius: 1, color: p.ink.withValues(alpha: night ? .13 : .1))]);
        default:
          return plain();
      }
    case OcStyle.glass:
    case OcStyle.aurora:
      // (a card lies on the page's own soft colours: blurring those changes nothing and costs a lot, so only what lies over
      // other content is frosted)
      switch (kind) {
        case OcSurfaceKind.card:
          return OcSurfaceLook(
            color: night ? light(.045) : p.card.withValues(alpha: .6),
            shadows: [BoxShadow(offset: const Offset(0, 10), blurRadius: 28, color: shade(night ? .22 : .07))],
            insets: [if (!night) BoxShadow(spreadRadius: 1, color: p.ink.withValues(alpha: .05))],
            rim: night ? _rim(.2, .05) : _rim(.95, .35),
          );
        case OcSurfaceKind.sheet:
          return OcSurfaceLook(
            color: p.card.withValues(alpha: night ? .84 : .86),
            blur: 40,
            shadows: [BoxShadow(offset: const Offset(0, 12), blurRadius: 36, color: shade(night ? .4 : .14))],
            rim: night ? _rim(.24, .06) : _rim(1, .5),
          );
        case OcSurfaceKind.soft:
          return OcSurfaceLook(color: night ? light(.1) : p.ink.withValues(alpha: .07));
        case OcSurfaceKind.theirBubble:
          return OcSurfaceLook(color: night ? light(.085) : p.theirBubble.withValues(alpha: .72), rim: night ? _rim(.16, .04) : _rim(.9, .4));
        case OcSurfaceKind.dock:
          return OcSurfaceLook(
            color: p.card.withValues(alpha: night ? .66 : .7),
            blur: 32,
            shadows: bar ? const [] : [BoxShadow(offset: const Offset(0, 8), blurRadius: 26, color: shade(night ? .35 : .1))],
            rim: night ? _rim(.2, .05) : _rim(1, .4),
          );
        case OcSurfaceKind.action when style == OcStyle.aurora:
          final hue = ocHue(p.action);
          return OcSurfaceLook(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [p.action, ocOfHue((l: hue.l, c: hue.c, h: ocNextHue(hue, 50)))]));
        default:
          return plain();
      }
    case OcStyle.clay:
      switch (kind) {
        case OcSurfaceKind.dock when bar:
          return OcSurfaceLook(color: base().withValues(alpha: 1), insets: [BoxShadow(spreadRadius: 1, color: p.line)]);
        case OcSurfaceKind.card:
        case OcSurfaceKind.sheet:
        case OcSurfaceKind.dock:
          return OcSurfaceLook(
            color: kind == OcSurfaceKind.dock ? base().withValues(alpha: 1) : base(),
            shadows: [BoxShadow(offset: const Offset(0, 16), blurRadius: 30, spreadRadius: -10, color: night ? shade(.6) : p.ink.withValues(alpha: .24))],
            insets: night
                ? [BoxShadow(offset: const Offset(-5, -7), blurRadius: 14, color: shade(.26)), BoxShadow(offset: const Offset(3, 4), blurRadius: 9, color: light(.085))]
                : [BoxShadow(offset: const Offset(-6, -8), blurRadius: 14, color: p.ink.withValues(alpha: .07)), BoxShadow(offset: const Offset(6, 6), blurRadius: 12, color: light(.6))],
          );
        case OcSurfaceKind.action:
          return OcSurfaceLook(
            color: p.action,
            shadows: [BoxShadow(offset: const Offset(0, 12), blurRadius: 22, spreadRadius: -8, color: night ? shade(.55) : p.action.withValues(alpha: .7))],
            insets: [BoxShadow(offset: const Offset(-4, -6), blurRadius: 10, color: shade(night ? .16 : .22)), BoxShadow(offset: const Offset(4, 4), blurRadius: 8, color: light(.35))],
          );
        case OcSurfaceKind.theirBubble:
        case OcSurfaceKind.myBubble:
          final l = plain();
          return OcSurfaceLook(
            color: l.color,
            gradient: l.gradient,
            shadows: [BoxShadow(offset: const Offset(0, 8), blurRadius: 16, spreadRadius: -8, color: shade(night ? .5 : .25))],
            insets: [BoxShadow(offset: const Offset(-3, -4), blurRadius: 8, color: shade(night ? .2 : .08)), BoxShadow(offset: const Offset(3, 3), blurRadius: 6, color: light(night ? .1 : .45))],
          );
        default:
          return plain();
      }
    case OcStyle.soft:
      // pressed out of the ground: light from the top left, shadow at the bottom right (at night a hint of light is enough)
      final dark = _mix(p.ground, night ? .4 : .8, black), lit = _mix(p.ground, night ? .925 : .55, white), up = night ? _mix(p.ground, .975, white) : p.ground;
      switch (kind) {
        case OcSurfaceKind.dock when bar:
          return OcSurfaceLook(color: up, insets: [BoxShadow(spreadRadius: 1, color: p.line)]);
        case OcSurfaceKind.sheet:
          // (over a darkened page there is no ground to shine on)
          return OcSurfaceLook(color: up, shadows: [BoxShadow(offset: const Offset(0, 8), blurRadius: 28, color: shade(.3))], insets: [BoxShadow(offset: const Offset(1, 1), blurRadius: 1, color: light(night ? .08 : .7))]);
        case OcSurfaceKind.card:
        case OcSurfaceKind.dock:
        case OcSurfaceKind.theirBubble:
          return OcSurfaceLook(color: up, shadows: [BoxShadow(offset: const Offset(8, 8), blurRadius: 18, color: dark), BoxShadow(offset: const Offset(-5, -5), blurRadius: 10, color: lit)]);
        case OcSurfaceKind.action:
        case OcSurfaceKind.myBubble:
          final l = plain();
          return OcSurfaceLook(
            color: l.color,
            gradient: l.gradient,
            shadows: [BoxShadow(offset: const Offset(6, 6), blurRadius: 14, color: _mix(p.ground, night ? .4 : .75, black)), BoxShadow(offset: const Offset(-4, -4), blurRadius: 9, color: lit)],
            insets: [BoxShadow(offset: const Offset(2, 2), blurRadius: 4, color: light(night ? .16 : .25))],
          );
        case OcSurfaceKind.soft:
          return OcSurfaceLook(color: p.ground, insets: [BoxShadow(offset: const Offset(4, 4), blurRadius: 8, color: dark), BoxShadow(offset: const Offset(-4, -4), blurRadius: 8, color: lit)]);
      }
    case OcStyle.bold:
      // (at night the edge is light and the hard shadow takes the theme's colour: a white slab under everything dazzles)
      final edge = night ? _mix(p.ink, .82, p.ground) : p.ink, slab = night ? _mix(p.action, .42, p.ground) : p.ink;
      switch (kind) {
        case OcSurfaceKind.dock when bar:
          return OcSurfaceLook(color: p.card, insets: [BoxShadow(spreadRadius: 2, color: edge)]);
        case OcSurfaceKind.card:
        case OcSurfaceKind.sheet:
        case OcSurfaceKind.dock:
        case OcSurfaceKind.action:
          return OcSurfaceLook(color: kind == OcSurfaceKind.dock ? p.card : base(), shadows: [BoxShadow(offset: const Offset(5, 5), color: slab)], insets: [BoxShadow(spreadRadius: 2, color: edge)]);
        case OcSurfaceKind.theirBubble:
        case OcSurfaceKind.myBubble:
          final l = plain();
          return OcSurfaceLook(color: l.color, gradient: l.gradient, shadows: [BoxShadow(offset: const Offset(3, 3), color: slab)], insets: [BoxShadow(spreadRadius: 2, color: edge)]);
        default:
          return plain();
      }
  }
}

/// A surface of the design: decorates [child] the way the chosen style says for [kind].
class OcSurface extends StatelessWidget {
  const OcSurface({super.key, required this.kind, required this.child, this.radius = OcShapes.cardRadius, this.borderRadius, this.padding, this.look, this.shape, this.bar = false});

  final OcSurfaceKind kind;
  final Widget child;
  final double radius;

  /// a shape other than equal corners (bubbles)
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;

  /// a look other than the style's for [kind], and an outline that isn't only corners (oc_bubble_style.dart)
  final OcSurfaceLook? look;
  final ShapeBorder? shape;

  /// from one side of the screen to the other: only its top edge is drawn
  final bool bar;

  @override
  Widget build(BuildContext context) {
    final t = OcTheme.of(context);
    final look = this.look ?? ocSurfaceLook(t.palette, t.style, kind, bar: bar);
    final br = borderRadius ?? OcShapes.r(radius);
    final shape = this.shape;
    Widget body = padding == null ? child : Padding(padding: padding!, child: child);
    if (look.insets.isNotEmpty || look.rim != null) body = CustomPaint(foregroundPainter: _InsetShadows(look.insets, br, shape, look.rim, bar), child: body);
    // (under glass a shadow would only make it dirty)
    Widget lifted(Widget box) => CustomPaint(painter: _AroundShadows(look.shadows, br, shape), child: box);
    if (shape != null) {
      Widget box = DecoratedBox(decoration: ShapeDecoration(shape: shape, color: look.color, gradient: look.gradient), child: body);
      if (look.blur > 0) {
        box = ClipPath(clipper: ShapeBorderClipper(shape: shape), child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: look.blur / 2, sigmaY: look.blur / 2), child: box));
      }
      return look.shadows.isEmpty ? box : look.seeThrough ? lifted(box) : DecoratedBox(decoration: ShapeDecoration(shape: shape, shadows: look.shadows), child: box);
    }
    Widget box = DecoratedBox(decoration: BoxDecoration(color: look.color, gradient: look.gradient, borderRadius: br), child: body);
    if (look.blur > 0) {
      box = ClipRRect(borderRadius: br, child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: look.blur / 2, sigmaY: look.blur / 2), child: box));
    }
    if (look.shadows.isEmpty) return box;
    if (look.seeThrough) return lifted(box);
    return DecoratedBox(decoration: BoxDecoration(borderRadius: br, boxShadow: look.shadows), child: box);
  }
}

/// CSS `box-shadow: inset …`, which Flutter's BoxShadow can't do.
class _InsetShadows extends CustomPainter {
  _InsetShadows(this.shadows, this.radius, [this.shape, this.rim, this.bar = false]);
  final List<BoxShadow> shadows;
  final BorderRadius radius;
  final ShapeBorder? shape;
  final Gradient? rim;
  final bool bar;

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
        if (bar) {
          canvas.drawRect(Rect.fromLTWH(0, 0, size.width, w), Paint()..color = s.color);
          continue;
        }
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
    if (rim case final rim?) {
      final paint = Paint()..shader = rim.createShader(Offset.zero & size);
      if (bar) {
        canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 1), paint);
      } else {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;   // (half of it is cut off)
        outline == null ? canvas.drawRRect(rrect, paint) : canvas.drawPath(outline, paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_InsetShadows old) => old.shadows != shadows || old.radius != radius || old.shape != shape || old.rim != rim || old.bar != bar;
}

/// The shadows of something that can be seen through: around it, not under it.
class _AroundShadows extends CustomPainter {
  _AroundShadows(this.shadows, this.radius, this.shape);
  final List<BoxShadow> shadows;
  final BorderRadius radius;
  final ShapeBorder? shape;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size, own = shape?.getOuterPath(box) ?? (Path()..addRRect(radius.toRRect(box)));
    canvas.save();
    canvas.clipPath(Path.combine(PathOperation.difference, Path()..addRect(box.inflate(120)), own));
    for (final s in shadows) {
      canvas.drawPath(own.shift(s.offset), s.toPaint());
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AroundShadows old) => old.shadows != shadows || old.radius != radius || old.shape != shape;
}

/// The screen background of the chosen style: Glass and Aurora float soft colours behind the glass (Aurora moves them), Clay a wash,
/// Bold the wash, Flat the wash that turns into the ground, Soft the ground; the same at night, in the night's colours.
///
/// It is as high as the screen and stays where it is: the keyboard comes over it, it doesn't get smaller for it.
class OcBackground extends StatefulWidget {
  const OcBackground({super.key, required this.child, this.still = false});
  final Widget child;

  /// Aurora's colours stand still (a small picture of a page, among others)
  final bool still;

  @override
  State<OcBackground> createState() => _OcBackgroundState();
}

class _OcBackgroundState extends State<OcBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _aurora = AnimationController(vsync: this, duration: OcMotion.auroraLoop);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final move = OcTheme.of(context).style == OcStyle.aurora && !widget.still && !context.reduceMotion;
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
    // (a layer of its own: Aurora's colours move without drawing the page again)
    return Stack(fit: StackFit.passthrough, children: [
      Positioned.fill(
        child: ExcludeSemantics(
          child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _Ground(t.palette, t.style, _aurora, View.of(context), MediaQuery.sizeOf(context).height)))),
        ),
      ),
      widget.child,
    ]);
  }
}

class _Ground extends CustomPainter {
  _Ground(this.p, this.style, this.move, this.view, this.screen) : super(repaint: move);
  final OcPalette p;
  final OcStyle style;
  final Animation<double> move;
  final ui.FlutterView view;
  final double screen;

  @override
  void paint(Canvas canvas, Size size) {
    // a page that made room for the keyboard: drawn as if it had not (what is too much is under the keyboard)
    final keys = view.viewInsets.bottom / view.devicePixelRatio, whole = keys > 0 && (size.height + keys - screen).abs() < 2;
    final all = Offset.zero & Size(size.width, whole ? screen : size.height);
    void down(Color top, Color bottom, double end) =>
        canvas.drawRect(all, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom], stops: [0, end]).createShader(all));
    switch (style) {
      case OcStyle.glass || OcStyle.aurora:
        canvas.drawRect(all, Paint()..color = p.ground);
        _colours(canvas, all.size, OcMotion.curve.transform(move.value));
      case OcStyle.clay:
        p.dark ? down(_mix(p.wash, .6, p.ground), p.ground, .7) : down(p.wash, _mix(p.wash, .55, p.ground), .7);
      case OcStyle.bold:
        canvas.drawRect(all, Paint()..color = p.dark ? p.ground : p.wash);
      case OcStyle.flat:
        // the screens' base: linear-gradient(180deg, wash 0, ground 260px)
        down(p.dark ? _mix(p.wash, .6, p.ground) : p.wash, p.ground, all.height > 260 ? 260 / all.height : 1);
      case OcStyle.soft:
        canvas.drawRect(all, Paint()..color = p.ground);
    }
  }

  /// three soft lights: the theme's own colour and the two that follow it; [t]: how far Aurora has moved them
  void _colours(Canvas canvas, Size size, double t) {
    for (final (i, b) in ocGlassLights(p).indexed) {
      final (x, y, rx, ry) = switch (i) {
        0 => (.08 + .2 * t, .04 + .12 * t, .95, .46),
        1 => (1.0 - .25 * t, .42 - .06 * t, .85, .44),
        _ => (.12 + .22 * t, .98 - .16 * t, .95, .44),
      };
      canvas.save();
      canvas.translate(x * size.width, y * size.height);
      canvas.scale(rx * size.width, ry * size.height);
      // (fades like light does: no edge to be seen)
      final shader = RadialGradient(
        colors: [for (final a in const [1.0, .8, .45, .15, 0.0]) b.withValues(alpha: b.a * a)],
        stops: const [0, .25, .5, .76, 1],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1));
      canvas.drawCircle(Offset.zero, 1, Paint()..shader = shader);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Ground old) => old.p != p || old.style != style || old.screen != screen;
}

/// The colours behind the glass of a theme, from its action colour.
List<Color> ocGlassLights(OcPalette p) {
  final own = ocHue(p.action), c = own.c.clamp(.04, .13);
  return [
    for (final (by, l, share) in p.dark ? const [(0.0, .34, .8), (45.0, .315, .8), (90.0, .3, .8)] : const [(0.0, .92, .66), (45.0, .92, .66), (90.0, .92, .64)])
      ocOfHue((l: l, c: c * (p.dark ? .8 : .6), h: ocNextHue(own, by))).withValues(alpha: share),
  ];
}

/// the CSS color-mix the styles use
Color ocMix(Color a, double share, Color b) => _mix(a, share, b);
