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
  static const tailWidth = 12.0;
  static const _tailed = {OcBubbleShape.classic, OcBubbleShape.curl, OcBubbleShape.outline, OcBubbleShape.comic};
  bool get _hasTail => _tailed.contains(shape);

  /// from the picture of who wrote it to the bubble (the room of a tail is already there: it points at the picture)
  static double besideFace(OcBubbleShape shape) => _tailed.contains(shape) ? 0 : 6;

  EdgeInsets get room => _hasTail
      ? EdgeInsets.only(left: mine ? 0 : tailWidth, right: mine ? tailWidth : 0, bottom: shape == OcBubbleShape.comic ? 3 : 0)
      : EdgeInsets.zero;

  /// on the right: mine, except in lines, which all start on the same side
  bool get end => mine && shape != OcBubbleShape.lines;

  /// from the bubble's side to its words
  double get inset => switch (shape) { OcBubbleShape.lines => 4, OcBubbleShape.pill => 20, _ => 14 };

  /// from its words to the other side (a capsule needs room for its round ends)
  double get outset => shape == OcBubbleShape.pill ? 18 : 12;

  OcBubbleTail? get tail => switch (shape) {
        OcBubbleShape.classic || OcBubbleShape.outline when first => OcBubbleTail.top,
        OcBubbleShape.curl || OcBubbleShape.comic when last => OcBubbleTail.bottom,
        _ => null,
      };

  /// room inside, for the stripe of a card
  EdgeInsets get padding => shape == OcBubbleShape.lines ? EdgeInsets.zero : shape == OcBubbleShape.card ? EdgeInsets.only(left: mine ? 0 : stripe, right: mine ? stripe : 0) : EdgeInsets.zero;
  static const stripe = 5.0;

  /// the corners: every shape is told from the others on a message of one line, not only on a long one (owner, 2026-12-31:
  /// "why do bubbles have almost one shape"; bubble_style_test.dart measures it). "near" is the speaker's side; [_run] is the corner between two messages of the same run
  BorderRadius get corners => switch (shape) {
        OcBubbleShape.rounded => _of(16, last: last ? 4 : 16),
        OcBubbleShape.soft => _of(14),
        OcBubbleShape.pill => _of(24),
        OcBubbleShape.square => _of(0),
        OcBubbleShape.classic => _of(9, first: first ? 0 : 9),
        OcBubbleShape.curl => _of(18, first: first ? 18 : 6, last: last ? 18 : 6),
        OcBubbleShape.card => _of(5),
        OcBubbleShape.outline => _of(14, first: first ? 0 : 5, last: last ? 14 : 5),
        OcBubbleShape.comic => _of(16),
        OcBubbleShape.lines => _of(8),
        OcBubbleShape.leaf => mine ? _four(28, 2, 28, 2) : _four(2, 28, 2, 28),
      };

  /// [r] everywhere, [first] at the top and [last] at the bottom of the speaker's side
  BorderRadius _of(double r, {double? first, double? last}) => mine ? _four(r, first ?? r, last ?? r, r) : _four(first ?? r, r, r, last ?? r);

  /// clockwise from the top left, as CSS writes them
  static BorderRadius _four(double tl, double tr, double br, double bl) =>
      BorderRadius.only(topLeft: Radius.circular(tl), topRight: Radius.circular(tr), bottomRight: Radius.circular(br), bottomLeft: Radius.circular(bl));

  /// the bubble's colour around a photo, a video, a GIF or a map: it holds the picture, and the tail stays part of the bubble
  static const frame = 4.0;

  /// the corner of a picture where no corner of the bubble is next to it
  static double edge(OcBubbleShape shape) => shape == OcBubbleShape.square ? 0 : 4;

  /// the corners of a picture inside [frame]: they follow the bubble's, except on a side with words ([above], [below])
  BorderRadius picture({bool above = false, bool below = false}) {
    final least = Radius.circular(edge(shape)), c = corners;
    Radius near(Radius r, bool words) => words || r.x - frame < least.x ? least : Radius.circular(r.x - frame);
    return BorderRadius.only(topLeft: near(c.topLeft, above), topRight: near(c.topRight, above), bottomLeft: near(c.bottomLeft, below), bottomRight: near(c.bottomRight, below));
  }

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
        return OcSurfaceLook(color: base.gradient != null ? null : (mine ? p.myBubble.solid : p.theirBubble).withValues(alpha: 1), gradient: base.gradient, shadows: [BoxShadow(offset: Offset(mine ? -3 : 3, 3), color: ink)], insets: [BoxShadow(spreadRadius: 2, color: ink)]);
      default:
        // (on a wallpaper glass is frosted and denser: the words come first)
        return onWall && base.color != null && base.seeThrough ? OcSurfaceLook(color: p.theirBubble.withValues(alpha: .84), rim: base.rim, blur: 20) : base;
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
    final h = math.min(tail == OcBubbleTail.top ? 17.0 : 19.0, r.height);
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
        ..cubicTo(x(0), r.bottom - h * .4, x(_w * .35), r.bottom - h * .1, x(_w), r.bottom)
        // (back under the round corner, like a hook)
        ..cubicTo(x(_w * .3), r.bottom + .6, x(-5), r.bottom - .4, x(-13), r.bottom - 1)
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
