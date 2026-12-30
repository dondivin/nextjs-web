import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../app/app.locator.dart';
import '../../../models/photo_edit.dart';
import '../../../services/config_service.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// C7c Crop: Cancel · Crop · Done; the whole picture with the frame (drag it, or a corner); Free · Square · 4:5 · 16:9;
/// turn left / right. The frame glides to a new shape, the picture turns, and the thirds brighten under a finger (the
/// photo editor's motion). Gives back the new OcCrop (Navigator result), or nothing on Cancel.
class PhotoCropView extends StatefulWidget {
  const PhotoCropView({super.key, required this.image, required this.crop, this.square = false});

  final ui.Image image;
  final OcCrop crop;

  /// a profile photo: the frame stays square and the shape buttons are hidden
  final bool square;

  @override
  State<PhotoCropView> createState() => _PhotoCropViewState();
}

class _PhotoCropViewState extends State<PhotoCropView> with TickerProviderStateMixin {
  late Rect _rect = widget.crop.rect;
  late int _turns = widget.crop.turns;

  /// width / height in pixels; null = free
  double? _aspect;

  /// the frame on its way from [_from] to [_rect]
  late final AnimationController _glide = AnimationController(vsync: this, duration: OcMotion.pop, value: 1);
  Rect _from = Rect.zero;
  Rect get _frame => _glide.value == 1 ? _rect : Rect.lerp(_from, _rect, OcMotion.curve.transform(_glide.value))!;

  /// the picture on its way round: it still has [_angle] to go (radians), fading to none
  late final AnimationController _spin = AnimationController(vsync: this, duration: OcMotion.turn, value: 1);
  double _start0 = 0;
  double get _angle => _spin.value == 1 ? 0 : _start0 * (1 - Curves.easeInOutCubic.transform(_spin.value));

  /// a finger is on the frame
  bool _touching = false;
  void _touch(bool on) => setState(() => _touching = on);

  @override
  void dispose() {
    _glide.dispose();
    _spin.dispose();
    super.dispose();
  }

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

  void _setAspect(double? a) => setState(() {
        final from = _frame;
        _fit(a);
        if (context.reduceMotion || from == _rect) return;
        _from = from;
        _glide.forward(from: 0);
      });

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
    final left = _angle;
    _turns = (_turns + by) % 4;
    _rect = const Rect.fromLTWH(0, 0, 1, 1);
    if (_aspect != null) _fit(_aspect);
    _glide.value = 1;
    if (context.reduceMotion) return;
    _start0 = left - (by == 3 ? -1 : by) * math.pi / 2;
    _spin.forward(from: 0);
  });

  /// which corner a drag started on (null = the whole frame)
  Alignment? _corner;

  void _start(Offset local, Size box) {
    final r = Rect.fromLTRB(_rect.left * box.width, _rect.top * box.height, _rect.right * box.width, _rect.bottom * box.height);
    const reach = 36.0;
    _rect = _frame;   // (caught on its way: it stays under the finger)
    _glide.value = 1;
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
        child: AnimatedContainer(
          duration: context.motion(OcMotion.swap),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: _aspect == a ? const Color(0xFFB8E2FF) : Colors.white12, borderRadius: OcShapes.r(18)),
          child: AnimatedDefaultTextStyle(duration: context.motion(OcMotion.swap), style: OcType.label.copyWith(color: _aspect == a ? const Color(0xFF14202B) : Colors.white), child: Text(label)),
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
                      style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: Colors.white),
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
                child: LayoutBuilder(builder: (context, room) => Center(child: _picture(room.biggest))),
              ),
            ),
            if (!widget.square)
              OcArrive(child: Wrap(alignment: WrapAlignment.center, runSpacing: OcSpace.s, children: [chip(t('app.edit.free'), null), chip(t('app.edit.square'), 1), chip('4:5', 4 / 5), chip('16:9', 16 / 9)])),
            const SizedBox(height: OcSpace.l),
            OcArrive(
              index: 1,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [round(Icons.rotate_left_rounded, t('app.edit.turnLeft'), () => _turn(3)), round(Icons.rotate_right_rounded, t('app.edit.turnRight'), () => _turn(1))],
              ),
            ),
            const SizedBox(height: OcSpace.xl),
          ],
        ),
      ),
    );
  }

  /// the picture and its frame in [room]
  Widget _picture(Size room) {
    final shape = _px.width / _px.height;
    final size = _fitIn(shape, room);
    // on its side it was as big as the room allowed there: while it turns it grows or shrinks between the two
    final onSide = _fitIn(1 / shape, room).height / size.width;
    return AnimatedBuilder(
      animation: Listenable.merge([_glide, _spin]),
      builder: (context, picture) {
        final a = _angle, side = math.pow(math.sin(a), 2).toDouble();
        return Transform.rotate(
          angle: a,
          child: Transform.scale(
            scale: 1 + (onSide - 1) * side,
            child: SizedBox.fromSize(
              size: size,
              child: GestureDetector(
                key: const Key('crop-frame'),
                onPanDown: (_) => _touch(true),
                onPanStart: (d) => _start(d.localPosition, size),
                onPanUpdate: (d) => _drag(d.delta, size),
                onPanEnd: (_) => _touch(false),
                onPanCancel: () => _touch(false),
                child: Stack(children: [
                  Positioned.fill(child: picture!),
                  Positioned.fill(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: _touching ? 1 : 0),
                      duration: context.motion(OcMotion.swap),
                      builder: (_, touch, _) => CustomPaint(painter: _FramePainter(_frame, touch: touch, shown: 1 - side)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        );
      },
      child: OcPhotoCanvas(image: widget.image, crop: OcCrop(turns: _turns), layers: const [], still: true),
    );
  }

  static Size _fitIn(double shape, Size room) => room.width / room.height > shape ? Size(room.height * shape, room.height) : Size(room.width, room.width / shape);
}

/// the dimmed outside, the frame, its thirds and corners
class _FramePainter extends CustomPainter {
  _FramePainter(this.rect, {required this.touch, required this.shown});
  final Rect rect;

  /// 0–1: under a finger the thirds brighten and the outside clears a little, to see what is cut off
  final double touch;

  /// 0–1: the frame is away while the picture turns
  final double shown;

  Color _of(Color c, [double k = 1]) => c.withValues(alpha: c.a * shown * k);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTRB(rect.left * size.width, rect.top * size.height, rect.right * size.width, rect.bottom * size.height);
    canvas.drawPath(Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), Path()..addRect(r)), Paint()..color = _of(Colors.black54, 1 - .35 * touch));
    final line = Paint()
      ..color = _of(Colors.white70, .5 + .5 * touch)
      ..strokeWidth = .8;
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(Offset(r.left + r.width * i / 3, r.top), Offset(r.left + r.width * i / 3, r.bottom), line);
      canvas.drawLine(Offset(r.left, r.top + r.height * i / 3), Offset(r.right, r.top + r.height * i / 3), line);
    }
    canvas.drawRect(
      r,
      Paint()
        ..color = _of(Colors.white)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final corner = Paint()
      ..color = _of(Colors.white)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;
    const l = 20.0;
    for (final (p, dx, dy) in [(r.topLeft, 1.0, 1.0), (r.topRight, -1.0, 1.0), (r.bottomLeft, 1.0, -1.0), (r.bottomRight, -1.0, -1.0)]) {
      canvas.drawLine(p, p + Offset(dx * l, 0), corner);
      canvas.drawLine(p, p + Offset(0, dy * l), corner);
    }
  }

  @override
  bool shouldRepaint(covariant _FramePainter old) => old.rect != rect || old.touch != touch || old.shown != shown;
}
