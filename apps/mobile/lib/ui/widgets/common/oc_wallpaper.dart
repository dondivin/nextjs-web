import 'package:flutter/material.dart';

import '../../common/theme/oc_chat_look.dart';
import '../../common/theme/oc_palette.dart';
import '../../common/theme/oc_theme.dart';

/// The wallpaper behind a conversation (F7), drawn from the theme's colours; darker at night when asked.
class OcWallpaperView extends StatelessWidget {
  const OcWallpaperView({super.key, required this.child, this.wallpaper, this.dim});

  final Widget child;

  /// default: the one chosen in Appearance
  final OcWallpaper? wallpaper;
  final bool? dim;

  @override
  Widget build(BuildContext context) {
    final look = context.ocLook, p = context.oc;
    final w = wallpaper ?? look.wallpaper;
    final night = (dim ?? look.dimAtNight) && (p.dark || DateTime.now().hour >= 21 || DateTime.now().hour < 6);
    if (w == OcWallpaper.plain) return child;
    return CustomPaint(painter: _Paper(w, p, dim: night), child: child);
  }
}

class _Paper extends CustomPainter {
  _Paper(this.w, this.p, {required this.dim});
  final OcWallpaper w;
  final OcPalette p;

  /// darker (at night, when asked)
  final bool dim;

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
    }
    if (dim && w != OcWallpaper.floodlit) canvas.drawRect(rect, Paint()..color = Colors.black.withValues(alpha: .25));
  }

  @override
  bool shouldRepaint(_Paper old) => old.w != w || old.p != p || old.dim != dim;
}

/// A wallpaper swatch for the picker (F7).
class OcWallpaperSwatch extends StatelessWidget {
  const OcWallpaperSwatch(this.wallpaper, {super.key});
  final OcWallpaper wallpaper;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: OcWallpaperView(
          wallpaper: wallpaper,
          dim: false,
          child: SizedBox.expand(child: wallpaper == OcWallpaper.plain ? ColoredBox(color: context.oc.soft) : null),
        ),
      );
}
