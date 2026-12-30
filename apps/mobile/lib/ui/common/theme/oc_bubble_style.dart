import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'oc_chat_look.dart';
import 'oc_palette.dart';
import 'oc_style.dart';
import 'oc_surfaces.dart';

/// The tail of a bubble, drawn beside it on the speaker's side.
enum OcBubbleTail {
  /// a point next to the top corner, on the first message of a run
  top,

  /// a curved tail next to the bottom corner, on the last message of a run
  bottom,
}

/// How one bubble is drawn: the shape a member chose (F6) for a message that is [mine] or not, [first] and / or [last] of
/// a run by the same person. Built only here: [OcBubble] asks for it, nothing else knows the shapes.
@immutable
class OcBubbleStyle {
  const OcBubbleStyle({required this.shape, required this.mine, this.first = true, this.last = true});

  final OcBubbleShape shape;
  final bool mine, first, last;

  /// how far a tail reaches out; every bubble of a shape with a tail keeps this room, so a run stays in line. (A comic
  /// bubble keeps room for its shadow.)
  static const tailWidth = 8.0;
  bool get _hasTail => shape == OcBubbleShape.classic || shape == OcBubbleShape.curl;
  EdgeInsets get room => _hasTail
      ? EdgeInsets.only(left: mine ? 0 : tailWidth, right: mine ? tailWidth : 0)
      : shape == OcBubbleShape.comic
          ? const EdgeInsets.only(bottom: 3)
          : EdgeInsets.zero;

  /// on the right: mine, except in lines, which all start on the same side
  bool get end => mine && shape != OcBubbleShape.lines;

  /// from the bubble's side to its words
  double get inset => shape == OcBubbleShape.lines ? 4 : 14;

  OcBubbleTail? get tail => switch (shape) {
        OcBubbleShape.classic when first => OcBubbleTail.top,
        OcBubbleShape.curl when last => OcBubbleTail.bottom,
        _ => null,
      };

  /// room inside, for the stripe of a card
  EdgeInsets get padding => shape == OcBubbleShape.lines ? EdgeInsets.zero : shape == OcBubbleShape.card ? EdgeInsets.only(left: mine ? 0 : stripe, right: mine ? stripe : 0) : EdgeInsets.zero;
  static const stripe = 4.0;

  /// the corners. "near" is the speaker's side; [_run] is the corner between two messages of the same run
  BorderRadius get corners => switch (shape) {
        OcBubbleShape.rounded => _of(20, last: last ? 6 : 20),
        OcBubbleShape.soft => _of(14),
        OcBubbleShape.pill => _of(24),
        OcBubbleShape.square => _of(6, last: last ? 2 : 6),
        OcBubbleShape.classic => _of(8, first: first ? 0 : 8),
        OcBubbleShape.curl => _of(18, first: first ? 18 : 6, last: last ? 0 : 6),
        OcBubbleShape.card => _of(2),
        OcBubbleShape.outline => _of(14, first: first ? 14 : 5, last: last ? 14 : 5),
        OcBubbleShape.comic => _of(16),
        OcBubbleShape.lines => _of(8),
        OcBubbleShape.leaf => mine ? _four(18, 3, 18, 3) : _four(3, 18, 3, 18),
      };

  /// [r] everywhere, [first] at the top and [last] at the bottom of the speaker's side
  BorderRadius _of(double r, {double? first, double? last}) => mine ? _four(r, first ?? r, last ?? r, r) : _four(first ?? r, r, r, last ?? r);

  /// clockwise from the top left, as CSS writes them
  static BorderRadius _four(double tl, double tr, double br, double bl) =>
      BorderRadius.only(topLeft: Radius.circular(tl), topRight: Radius.circular(tr), bottomRight: Radius.circular(br), bottomLeft: Radius.circular(bl));

  /// the border of the whole bubble, tail included, with a line inside it when [side] has a width
  OutlinedBorder border([BorderSide side = BorderSide.none]) =>
      tail == null ? RoundedRectangleBorder(borderRadius: corners, side: side) : OcBubbleBorder(corners: corners, tail: tail!, onRight: mine, side: side);

  /// what is painted: the surface of the chosen style (Flat, Glass, Clay…), except the shapes that are a look of their own.
  /// [onWall]: there is a wallpaper behind it (OcOnWall)
  OcSurfaceLook surface(OcPalette p, OcStyle style, {bool onWall = false}) {
    final base = ocSurfaceLook(p, style, mine ? OcSurfaceKind.myBubble : OcSurfaceKind.theirBubble);
    switch (shape) {
      case OcBubbleShape.outline:
        // see-through, but never so much that a wallpaper makes the words hard to read
        final tint = mine ? p.myBubble.solid : p.theirBubble;
        return OcSurfaceLook(
          color: ocMix(tint, mine ? .3 : .14, p.ground).withValues(alpha: .78),
          insets: [BoxShadow(spreadRadius: 1.5, color: mine ? ocMix(tint, .5, p.ink) : p.ink.withValues(alpha: .34))],
        );
      case OcBubbleShape.lines:
        // nothing behind the words, except when they would be on a wallpaper
        return OcSurfaceLook(color: onWall ? p.card.withValues(alpha: .9) : Colors.transparent);
      case OcBubbleShape.comic:
        final ink = ocMix(p.ink, .88, p.ground);
        return OcSurfaceLook(color: base.color?.withValues(alpha: 1), gradient: base.gradient, shadows: [BoxShadow(offset: Offset(mine ? -3 : 3, 3), color: ink)], insets: [BoxShadow(spreadRadius: 2, color: ink)]);
      default:
        return base;
    }
  }

  /// the colours of what is written inside: an outlined bubble of mine (or a line) isn't filled, so it is written in the
  /// page's ink
  OcPalette inside(OcPalette p) => mine && (shape == OcBubbleShape.outline || shape == OcBubbleShape.lines) ? p.withMine(text: p.ink, meta: p.inkSoft) : p;

  /// the message text (comics are written a little heavier)
  TextStyle text(TextStyle base) => shape == OcBubbleShape.comic ? base.copyWith(fontWeight: _heavier(base.fontWeight)) : base;

  static FontWeight _heavier(FontWeight? w) => (w ?? FontWeight.w400).value >= 600 ? w! : FontWeight.w600;

  @override
  bool operator ==(Object other) => other is OcBubbleStyle && other.shape == shape && other.mine == mine && other.first == first && other.last == last;

  @override
  int get hashCode => Object.hash(shape, mine, first, last);
}

/// Rounded corners with a tail beside one of them, as one outline: colour, shadow and line go around both.
class OcBubbleBorder extends OutlinedBorder {
  const OcBubbleBorder({required this.corners, required this.tail, required this.onRight, super.side});

  final BorderRadius corners;
  final OcBubbleTail tail;
  final bool onRight;

  static const _w = OcBubbleStyle.tailWidth;

  @override
  Path getOuterPath(Rect r, {TextDirection? textDirection}) {
    // (the tail goes 1 px into the bubble: no hairline between the two)
    final t = Path();
    final h = math.min(tail == OcBubbleTail.top ? 12.0 : 15.0, r.height);
    double x(double out) => onRight ? r.right + out : r.left - out;
    if (tail == OcBubbleTail.top) {
      t
        ..moveTo(x(-1), r.top)
        ..lineTo(x(_w - 1.5), r.top)
        ..quadraticBezierTo(x(_w + .5), r.top + .2, x(_w - 1), r.top + 1.8)
        ..lineTo(x(0), r.top + h)
        ..lineTo(x(-1), r.top + h)
        ..close();
    } else {
      t
        ..moveTo(x(-1), r.bottom - h)
        ..lineTo(x(0), r.bottom - h)
        ..cubicTo(x(0), r.bottom - h * .44, x(_w * .4), r.bottom - h * .12, x(_w), r.bottom)
        ..lineTo(x(-1), r.bottom)
        ..close();
    }
    return Path.combine(PathOperation.union, Path()..addRRect(corners.toRRect(r)), t);
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width == 0) return;
    // twice the line, cut at the edge: it stays inside, also around the tail
    final path = getOuterPath(rect);
    canvas
      ..save()
      ..clipPath(path)
      ..drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = side.width * 2..color = side.color)
      ..restore();
  }

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  OcBubbleBorder copyWith({BorderSide? side}) => OcBubbleBorder(corners: corners, tail: tail, onRight: onRight, side: side ?? this.side);

  @override
  OcBubbleBorder scale(double t) => OcBubbleBorder(corners: corners * t, tail: tail, onRight: onRight, side: side.scale(t));

  @override
  bool operator ==(Object other) => other is OcBubbleBorder && other.corners == corners && other.tail == tail && other.onRight == onRight && other.side == side;

  @override
  int get hashCode => Object.hash(corners, tail, onRight, side);
}
