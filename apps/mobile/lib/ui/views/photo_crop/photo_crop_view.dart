import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../app/app.locator.dart';
import '../../../models/photo_edit.dart';
import '../../../services/config_service.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// C7c Crop: Cancel · Crop · Done; the whole picture with the frame (drag it, or a corner); Free · Square · 4:5 · 16:9;
/// turn left / right. Gives back the new OcCrop (Navigator result), or nothing on Cancel.
class PhotoCropView extends StatefulWidget {
  const PhotoCropView({super.key, required this.image, required this.crop, this.square = false});

  final ui.Image image;
  final OcCrop crop;

  /// a profile photo: the frame stays square and the shape buttons are hidden
  final bool square;

  @override
  State<PhotoCropView> createState() => _PhotoCropViewState();
}

class _PhotoCropViewState extends State<PhotoCropView> {
  late Rect _rect = widget.crop.rect;
  late int _turns = widget.crop.turns;

  /// width / height in pixels; null = free
  double? _aspect;

  @override
  void initState() {
    super.initState();
    if (widget.square) _fit(1);
  }

  static const _min = .08;
  String t(String k) => locator<ConfigService>().t(k);

  /// the turned picture's size
  Size get _px {
    final odd = _turns.isOdd;
    return Size((odd ? widget.image.height : widget.image.width).toDouble(), (odd ? widget.image.width : widget.image.height).toDouble());
  }

  /// the frame's width / height in 0–1 units for a pixel aspect
  double _norm(double aspect) => aspect * _px.height / _px.width;

  void _setAspect(double? a) => setState(() => _fit(a));

  void _fit(double? a) {
    {
      _aspect = a;
      if (a == null) return;
      // the biggest frame of that shape, centred on the current one
      final n = _norm(a);
      var w = 1.0, h = w / n;
      if (h > 1) {
        h = 1;
        w = h * n;
      }
      final c = _rect.center;
      _rect = Rect.fromCenter(center: c, width: w, height: h);
      _rect = _rect.shift(Offset(-(_rect.left.clamp(-1, 0)) - (_rect.right - 1).clamp(0, 1), -(_rect.top.clamp(-1, 0)) - (_rect.bottom - 1).clamp(0, 1)));
    }
  }

  void _turn(int by) => setState(() {
    _turns = (_turns + by) % 4;
    _rect = const Rect.fromLTWH(0, 0, 1, 1);
    if (_aspect != null) _setAspect(_aspect);
  });

  /// which corner a drag started on (null = the whole frame)
  Alignment? _corner;

  void _start(Offset local, Size box) {
    final r = Rect.fromLTRB(_rect.left * box.width, _rect.top * box.height, _rect.right * box.width, _rect.bottom * box.height);
    const reach = 36.0;
    _corner = null;
    for (final (a, p) in [(Alignment.topLeft, r.topLeft), (Alignment.topRight, r.topRight), (Alignment.bottomLeft, r.bottomLeft), (Alignment.bottomRight, r.bottomRight)]) {
      if ((p - local).distance < reach) _corner = a;
    }
  }

  void _drag(Offset delta, Size box) {
    final d = Offset(delta.dx / box.width, delta.dy / box.height);
    setState(() {
      final c = _corner;
      if (c == null) {
        final dx = d.dx.clamp(-_rect.left, 1 - _rect.right), dy = d.dy.clamp(-_rect.top, 1 - _rect.bottom);
        _rect = _rect.shift(Offset(dx, dy));
        return;
      }
      var l = _rect.left, tp = _rect.top, r = _rect.right, b = _rect.bottom;
      if (c.x < 0) {
        l = (l + d.dx).clamp(0, r - _min);
      } else {
        r = (r + d.dx).clamp(l + _min, 1);
      }
      if (c.y < 0) {
        tp = (tp + d.dy).clamp(0, b - _min);
      } else {
        b = (b + d.dy).clamp(tp + _min, 1);
      }
      if (_aspect != null) {
        // keep the shape: the height follows the width
        final n = _norm(_aspect!);
        final h = (r - l) / n;
        if (c.y < 0) {
          tp = (b - h).clamp(0, b - _min);
        } else {
          b = (tp + h).clamp(tp + _min, 1);
        }
        final w = (b - tp) * n;
        if (c.x < 0) {
          l = r - w;
        } else {
          r = l + w;
        }
      }
      _rect = Rect.fromLTRB(l, tp, r, b);
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, double? a) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: OcPressable(
        onTap: () => _setAspect(a),
        selected: _aspect == a,
        label: label,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: _aspect == a ? const Color(0xFFB8E2FF) : Colors.white12, borderRadius: OcShapes.r(18)),
          child: Text(label, style: OcType.label.copyWith(fontSize: 13, color: _aspect == a ? const Color(0xFF14202B) : Colors.white)),
        ),
      ),
    );
    Widget round(IconData icon, String label, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: OcPressable(
        onTap: onTap,
        label: label,
        child: Container(
          width: 52,
          height: 52,
          decoration: const BoxDecoration(color: Colors.white12, shape: BoxShape.circle),
          child: Icon(icon, color: Colors.white),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: OcSpace.s),
              child: Row(
                children: [
                  TextButton(
                    key: const Key('crop-cancel'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(t('search.cancel'), style: OcType.body.copyWith(color: Colors.white70)),
                  ),
                  Expanded(
                    child: Text(
                      t('app.edit.crop'),
                      textAlign: TextAlign.center,
                      style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                  ),
                  TextButton(
                    key: const Key('crop-done'),
                    onPressed: () => Navigator.of(context).pop(OcCrop(rect: _rect, turns: _turns)),
                    child: Text(
                      t('app.done'),
                      style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: const Color(0xFFB8E2FF)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(OcSpace.xl),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: _px.width / _px.height,
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final size = box.biggest;
                        return GestureDetector(
                          onPanStart: (d) => _start(d.localPosition, size),
                          onPanUpdate: (d) => _drag(d.delta, size),
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: OcPhotoCanvas(
                                  image: widget.image,
                                  crop: OcCrop(turns: _turns),
                                  layers: const [],
                                ),
                              ),
                              Positioned.fill(child: CustomPaint(painter: _FramePainter(_rect))),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            if (!widget.square)
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [chip(t('app.edit.free'), null), chip(t('app.edit.square'), 1), chip('4:5', 4 / 5), chip('16:9', 16 / 9)]),
            const SizedBox(height: OcSpace.l),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [round(Icons.rotate_left_rounded, t('app.edit.turnLeft'), () => _turn(3)), round(Icons.rotate_right_rounded, t('app.edit.turnRight'), () => _turn(1))],
            ),
            const SizedBox(height: OcSpace.xl),
          ],
        ),
      ),
    );
  }
}

/// the dimmed outside, the frame, its thirds and corners
class _FramePainter extends CustomPainter {
  _FramePainter(this.rect);
  final Rect rect;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTRB(rect.left * size.width, rect.top * size.height, rect.right * size.width, rect.bottom * size.height);
    canvas.drawPath(Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), Path()..addRect(r)), Paint()..color = Colors.black54);
    final line = Paint()
      ..color = Colors.white70
      ..strokeWidth = .8;
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(Offset(r.left + r.width * i / 3, r.top), Offset(r.left + r.width * i / 3, r.bottom), line);
      canvas.drawLine(Offset(r.left, r.top + r.height * i / 3), Offset(r.right, r.top + r.height * i / 3), line);
    }
    canvas.drawRect(
      r,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final corner = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;
    const l = 20.0;
    for (final (p, dx, dy) in [(r.topLeft, 1.0, 1.0), (r.topRight, -1.0, 1.0), (r.bottomLeft, 1.0, -1.0), (r.bottomRight, -1.0, -1.0)]) {
      canvas.drawLine(p, p + Offset(dx * l, 0), corner);
      canvas.drawLine(p, p + Offset(0, dy * l), corner);
    }
  }

  @override
  bool shouldRepaint(covariant _FramePainter old) => old.rect != rect;
}
