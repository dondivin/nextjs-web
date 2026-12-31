import 'dart:math';

import 'package:flutter/material.dart';

import '../../common/theme/oc_chat_look.dart';
import '../../common/theme/oc_palette.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';

/// The wallpaper behind a conversation (F7): a pattern drawn from the theme's colours, one colour or a picture; darker
/// at night when asked. What is written straight on it sits on a small card ([OcOnWall]).
class OcWallpaperView extends StatefulWidget {
  const OcWallpaperView({super.key, required this.child, this.wall, this.picture, this.night, this.steady = false});

  final Widget child;

  /// what is drawn, never [OcWall.own] (default: the look's)
  final OcWall? wall;

  /// the picture of [wall], when it is one (WallpaperService.picture)
  final ImageProvider? picture;

  /// darker at night (default: as chosen in Appearance)
  final bool? night;

  /// it keeps its size when the room gets smaller (the keyboard, the tray): the picture doesn't shrink with it
  final bool steady;

  @override
  State<OcWallpaperView> createState() => _OcWallpaperViewState();
}

class _OcWallpaperViewState extends State<OcWallpaperView> {
  double _wide = 0, _tall = 0;

  @override
  Widget build(BuildContext context) {
    final look = context.ocLook, p = context.oc, wall = widget.wall ?? look.paper, picture = widget.picture;
    final hour = DateTime.now().hour, dark = (widget.night ?? look.dimAtNight) && (p.dark || hour >= 21 || hour < 6);
    final Widget paper = wall.file != null
        ? (picture == null ? const SizedBox.expand() : _Picture(picture, tile: wall.tile))
        : wall.colour != null
        ? ColoredBox(color: Color(wall.colour!))
        : wall.isPlain
        ? const SizedBox.expand()
        : CustomPaint(painter: _Paper(wall.pattern!, p));
    // (what comes with a chat theme is as light or as dark as that theme already)
    final asMade = wall.pattern == OcWallpaper.floodlit || (look.chat.palette != null && wall.pattern == look.chat.wallpaper);
    final shade = wall.isPlain ? 0.0 : 1 - (1 - wall.dim) * (dark && !asMade ? .75 : 1);
    Widget layer = Stack(fit: StackFit.expand, children: [
      // (another one: the new one fades in over it)
      AnimatedSwitcher(
        duration: context.motion(OcMotion.fade),
        layoutBuilder: (now, before) => Stack(fit: StackFit.expand, children: [...before, ?now]),
        child: KeyedSubtree(key: ValueKey(wall.darker(0)), child: paper),
      ),
      if (shade > 0) ColoredBox(color: Colors.black.withValues(alpha: shade)),
    ]);
    if (widget.steady) {
      final inner = layer;
      layer = LayoutBuilder(builder: (context, box) {
        // (with the keyboard up already: as tall as it is once the keyboard leaves)
        final view = View.of(context), room = box.maxHeight + view.viewInsets.bottom / view.devicePixelRatio;
        _tall = _wide == box.maxWidth ? max(_tall, room) : room;
        _wide = box.maxWidth;
        return ClipRect(child: OverflowBox(alignment: Alignment.topCenter, minHeight: _tall, maxHeight: _tall, child: inner));
      });
    }
    // (always the same widgets around the chat, so another wallpaper doesn't move it)
    return Stack(fit: StackFit.passthrough, children: [
      Positioned.fill(child: ExcludeSemantics(child: IgnorePointer(child: RepaintBoundary(child: layer)))),
      OcOnWall(on: !wall.isPlain, child: widget.child),
    ]);
  }
}

/// Whether there is something behind the chat. What is written straight on it, outside a bubble, asks for a [plate].
class OcOnWall extends InheritedWidget {
  const OcOnWall({super.key, required this.on, required super.child});

  final bool on;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<OcOnWall>()?.on ?? false;

  /// [child] on a small card when there is a wallpaper, as it is otherwise
  static Widget plate(BuildContext context, Widget child, {EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 3), double radius = 11}) =>
      of(context) ? OcSurface(kind: OcSurfaceKind.sheet, radius: radius, padding: padding, child: child) : child;

  @override
  bool updateShouldNotify(OcOnWall old) => old.on != on;
}

class _Picture extends StatelessWidget {
  const _Picture(this.image, {required this.tile});
  final ImageProvider image;
  final bool tile;

  @override
  Widget build(BuildContext context) => Image(
        image: image,
        fit: tile ? BoxFit.none : BoxFit.cover,
        repeat: tile ? ImageRepeat.repeat : ImageRepeat.noRepeat,
        alignment: tile ? Alignment.topLeft : Alignment.center,
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, atOnce) =>
            atOnce ? child : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: context.motion(OcMotion.swap), child: child),
        errorBuilder: (_, _, _) => const SizedBox.expand(),
      );
}

/// The website's drawings, one square that repeats: a ball, a star, a message, a rosette, a heart, a cross, a card, a
/// wave, a whistle.
const _doodleSize = 180.0;
final Path _doodles = () {
  final p = Path();
  void ring(double x, double y, double r) => p.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
  void line(List<double> xy, {bool close = false}) {
    p.moveTo(xy[0], xy[1]);
    for (var i = 2; i < xy.length; i += 2) {
      p.lineTo(xy[i], xy[i + 1]);
    }
    if (close) p.close();
  }

  ring(24, 26, 9);
  line([20, 26, 28, 26]);
  line([24, 22, 24, 30]);
  line([70, 14, 74, 22, 83, 23, 76, 29, 78, 38, 70, 33, 62, 38, 64, 29, 57, 23, 66, 22], close: true);
  p
    ..moveTo(128, 18)
    ..lineTo(154, 18)
    ..relativeArcToPoint(const Offset(6, 6), radius: const Radius.circular(6))
    ..relativeLineTo(0, 12)
    ..relativeArcToPoint(const Offset(-6, 6), radius: const Radius.circular(6))
    ..relativeLineTo(-16, 0)
    ..relativeLineTo(-8, 6)
    ..relativeLineTo(0, -6)
    ..relativeLineTo(-2, 0)
    ..relativeArcToPoint(const Offset(-6, -6), radius: const Radius.circular(6))
    ..lineTo(122, 24)
    ..relativeArcToPoint(const Offset(6, -6), radius: const Radius.circular(6))
    ..close();
  ring(40, 92, 12);
  line([40, 80, 45, 88, 42, 97, 38, 97, 35, 88], close: true);
  p
    ..moveTo(96, 78)
    ..relativeCubicTo(6, -8, 18, -8, 22, 0)
    ..relativeCubicTo(4, 8, -4, 16, -11, 22)
    ..relativeCubicTo(-7, -6, -15, -14, -11, -22)
    ..close();
  line([150, 86, 160, 96]);
  line([160, 86, 150, 96]);
  p.addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(18, 140, 22, 16), const Radius.circular(3)));
  line([18, 146, 40, 146]);
  p
    ..moveTo(80, 150)
    ..relativeCubicTo(8, -10, 16, 10, 24, 0)
    ..relativeCubicTo(8, -10, 16, 10, 24, 0);
  ring(160, 148, 6);
  line([154, 148, 146, 148]);
  line([166, 148, 174, 148]);
  line([118, 124, 124, 118]);
  line([124, 124, 118, 118]);
  ring(72, 120, 6);
  return p;
}();

class _Paper extends CustomPainter {
  _Paper(this.w, this.p);
  final OcWallpaper w;
  final OcPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final night = p.dark;
    switch (w) {
      case OcWallpaper.plain:
        return;
      case OcWallpaper.pitch:
        final a = night ? const Color(0xFF16351F) : const Color(0xFFDCEFD9), b = night ? const Color(0xFF1B3F25) : const Color(0xFFE7F5E4);
        const band = 56.0;
        for (var y = 0.0, i = 0; y < size.height; y += band, i++) {
          canvas.drawRect(Rect.fromLTWH(0, y, size.width, band), Paint()..color = i.isEven ? a : b);
        }
        final line = Paint()
          ..color = Colors.white.withValues(alpha: night ? .08 : .5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        canvas.drawCircle(size.center(Offset.zero), size.width * .22, line);
        canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), line);
      case OcWallpaper.stripes:
        canvas.drawRect(rect, Paint()..color = p.ground);
        final s = Paint()..color = p.action.withValues(alpha: night ? .10 : .06);
        for (var x = -size.height; x < size.width; x += 28) {
          canvas.drawPath(Path()..moveTo(x, size.height)..lineTo(x + 12, size.height)..lineTo(x + 12 + size.height, 0)..lineTo(x + size.height, 0)..close(), s);
        }
      case OcWallpaper.floodlit:
        canvas.drawRect(rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(p.action, Colors.black, .55)!, Color.lerp(p.action, Colors.black, .8)!]).createShader(rect));
        for (final x in [.15, .85]) {
          canvas.drawCircle(Offset(size.width * x, 0), size.width * .5, Paint()..shader = RadialGradient(colors: [Colors.white.withValues(alpha: .18), Colors.transparent]).createShader(Rect.fromCircle(center: Offset(size.width * x, 0), radius: size.width * .5)));
        }
      case OcWallpaper.sky:
        canvas.drawRect(rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: night ? const [Color(0xFF0E2238), Color(0xFF16314F)] : const [Color(0xFFCFE9FA), Color(0xFFF3FAFF)]).createShader(rect));
      case OcWallpaper.dots:
        canvas.drawRect(rect, Paint()..color = p.ground);
        final d = Paint()..color = p.inkSoft.withValues(alpha: .22);
        for (var y = 10.0; y < size.height; y += 22) {
          for (var x = (y ~/ 22).isEven ? 10.0 : 21.0; x < size.width; x += 22) {
            canvas.drawCircle(Offset(x, y), 1.6, d);
          }
        }
      case OcWallpaper.doodle:
        final paper = p.paper;
        canvas.drawRect(rect, paper?.gradient == null ? (Paint()..color = paper?.color ?? p.ground) : (Paint()..shader = paper!.gradient!.createShader(rect)));
        final pen = Paint()
          ..color = p.ink.withValues(alpha: night ? .09 : .14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        for (var y = 0.0; y < size.height; y += _doodleSize) {
          for (var x = 0.0; x < size.width; x += _doodleSize) {
            canvas.drawPath(_doodles.shift(Offset(x, y)), pen);
          }
        }
    }
  }

  @override
  bool shouldRepaint(_Paper old) => old.w != w || old.p != p;
}

/// A small picture of a wallpaper, for the pickers (F7).
class OcWallpaperSwatch extends StatelessWidget {
  const OcWallpaperSwatch(this.wall, {super.key, this.picture});
  final OcWall wall;
  final ImageProvider? picture;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: OcWallpaperView(
          wall: wall.darker(0),
          picture: picture,
          night: false,
          child: SizedBox.expand(child: wall.isPlain ? ColoredBox(color: context.oc.soft) : null),
        ),
      );
}
