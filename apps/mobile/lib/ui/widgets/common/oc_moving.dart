import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../services/transfer_service.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import 'oc_change.dart';
import 'oc_quick_tap.dart';

/// A file on its way, for the piece that shows it: where it is ([on]; null: it isn't moving), what to say about it, and what
/// a tap on its ring does.
class OcMoving {
  const OcMoving({required this.on, required this.text, this.waiting = false, this.onStop, this.stopLabel, this.onRetry, this.retryLabel});

  final ValueListenable<OcTransfer?> on;

  /// "1.2 MB of 3.4 MB", "Preparing 40%"; null: it waits its turn
  final String Function(OcTransfer? now) text;

  /// a message of mine that hasn't gone yet (its ring shows even before its file moves)
  final bool waiting;
  final VoidCallback? onStop;
  final String? stopLabel;

  /// it was refused: a tap tries again
  final VoidCallback? onRetry;
  final String? retryLabel;

  static final _never = ValueNotifier<OcTransfer?>(null);
  static ValueListenable<OcTransfer?> get never => _never;
}

/// The mark on a photo, a video, a document or a voice message: [idle] when nothing moves; while its file goes or comes a ring
/// that fills, with a cross in it to stop; a turned arrow when it was refused. One becomes the other softly.
class OcMovingMark extends StatelessWidget {
  const OcMovingMark({super.key, required this.moving, this.idle, this.size = 52, this.color = Colors.white, this.back = Colors.black54});

  final OcMoving? moving;
  final Widget? idle;
  final double size;
  final Color color, back;

  @override
  Widget build(BuildContext context) {
    final m = moving;
    if (m == null) return idle ?? const SizedBox.shrink();
    return ValueListenableBuilder<OcTransfer?>(
      valueListenable: m.on,
      builder: (context, now, _) {
        final goes = now != null || m.waiting, again = !goes && m.onRetry != null;
        final stop = goes && (now?.canStop ?? true) ? m.onStop : null;
        return OcChange.pop(
          value: goes ? 'goes' : again ? 'again' : 'idle',
          child: goes
              ? _tap(stop, m.text(now), stop == null ? null : m.stopLabel, OcRing(part: now?.part, size: size, color: color, back: back, child: stop == null ? null : Icon(Icons.close_rounded, size: size * .46, color: color)))
              : again
              ? _tap(m.onRetry, m.retryLabel, null, OcRing.still(size: size, color: color, back: back, child: Icon(Icons.refresh_rounded, size: size * .54, color: color)))
              : idle ?? const SizedBox.shrink(),
        );
      },
    );
  }

  Widget _tap(VoidCallback? onTap, String? says, String? hint, Widget child) => Semantics(
        button: onTap != null,
        label: [?says, ?hint].join('. '),
        excludeSemantics: true,
        onTap: onTap,
        // (a small ring is still easy to hit)
        child: OcQuickTap(key: const Key('moving-ring'), onTap: onTap, child: child),
      );
}

/// What is said about a file: [idle] ("0:12 · 3.4 MB"), or how far it is while it moves.
class OcMovingText extends StatelessWidget {
  const OcMovingText({super.key, required this.moving, required this.style, this.idle});

  final OcMoving? moving;
  final String? idle;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final s = style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]), m = moving;
    if (m == null) return Text(idle ?? '', style: s);
    return ValueListenableBuilder<OcTransfer?>(valueListenable: m.on, builder: (context, now, _) => Text(now != null || m.waiting ? m.text(now) : idle ?? '', style: s));
  }
}

/// A ring that fills: [part] 0–1; null: how much isn't known, a piece of it goes round. It glides from one amount to the next.
class OcRing extends StatefulWidget {
  const OcRing({super.key, required this.part, this.size = 52, this.color = Colors.white, this.back = Colors.black54, this.child}) : _empty = false;

  /// only the round behind an icon
  const OcRing.still({super.key, this.size = 52, this.color = Colors.white, this.back = Colors.black54, this.child})
      : part = 0,
        _empty = true;

  final double? part;
  final double size;
  final Color color, back;
  final Widget? child;
  final bool _empty;

  @override
  State<OcRing> createState() => _OcRingState();
}

class _OcRingState extends State<OcRing> with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(vsync: this, duration: OcMotion.ringTurn);

  void _look() {
    if (widget.part == null && !context.reduceMotion) {
      if (!_turn.isAnimating) _turn.repeat();
    } else {
      _turn.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _look();
  }

  @override
  void didUpdateWidget(OcRing old) {
    super.didUpdateWidget(old);
    _look();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.size,
        child: DecoratedBox(
          decoration: BoxDecoration(color: widget.back, shape: BoxShape.circle),
          child: widget._empty
              ? Center(child: widget.child)
              : RepaintBoundary(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: widget.part ?? .25),
                    duration: context.motion(OcMotion.ring),
                    curve: Curves.easeOut,
                    builder: (context, part, child) => CustomPaint(painter: _RingPainter(_turn, part, widget.color, widget.size), child: child),
                    child: Center(child: widget.child),
                  ),
                ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.turn, this.part, this.color, this.size) : super(repaint: turn);
  final Animation<double> turn;
  final double part, size;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final width = math.max(2.0, size * .06), r = Offset.zero & s;
    final box = r.deflate(width / 2 + size * .06);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(box, 0, math.pi * 2, false, pen..color = color.withValues(alpha: color.a * .28));
    if (part > 0) canvas.drawArc(box, -math.pi / 2 + turn.value * math.pi * 2, math.pi * 2 * part, false, pen..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.part != part || old.color != color;
}
