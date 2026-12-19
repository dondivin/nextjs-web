import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../models/chat_room.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_type.dart';
import 'oc_message_parts.dart';
import 'oc_pressable.dart';

/// A message bubble (C1): mine on the right in my colour, theirs on the left. Inside, top to bottom: the sender's name
/// (shared rooms, first of a run), "Forwarded", a quoted message, a photo / voice message, the text with the time and
/// ticks. Reactions sit under it. A message that didn't send has a red edge and "Tap to try again".
class OcBubble extends StatelessWidget {
  const OcBubble({
    super.key,
    required this.mine,
    this.text,
    this.time,
    this.author,
    this.authorColor,
    this.badge,
    this.forwarded,
    this.quote,
    this.media,
    this.child,
    this.tail = true,
    this.tick,
    this.reactions,
    this.failed,
    this.onRetry,
    this.flag,
    this.onLongPress,
    this.onDoubleTap,
    this.semanticsLabel,
    this.mentions = const [],
    this.highlight,
    this.focused = false,
  });

  /// J8: words to mark (search), any case
  final String? highlight;

  /// J8: the search result on screen (an outline)
  final bool focused;

  /// names to show in colour when written as "@Name" (I8)
  final List<String> mentions;

  final bool mine;
  final String? text;

  /// "20:14"
  final String? time;

  /// the sender's name (groups, lounge, matches), on the first of their messages in a row
  final String? author;
  final Color? authorColor;

  /// next to the name: "Mod", a role
  final Widget? badge;

  /// "Forwarded"
  final String? forwarded;

  /// the message this one answers (OcReplyQuote)
  final Widget? quote;

  /// a photo or voice message (edge to edge for photos)
  final Widget? media;

  /// anything else above the text
  final Widget? child;

  /// the small corner next to the sender: last of a run
  final bool tail;
  final OcTick? tick;

  /// OcReactions, under the bubble
  final Widget? reactions;

  /// didn't send: the text under the bubble ("Didn't send this one · Tap to try again")
  final String? failed;
  final VoidCallback? onRetry;

  /// the team: "Reported by 3" (red, under the bubble)
  final String? flag;
  final VoidCallback? onLongPress;
  final VoidCallback? onDoubleTap;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final look = context.ocLook;
    final r = Radius.circular(look.radii.r), t = Radius.circular(look.radii.tail);
    final shape = BorderRadius.only(topLeft: r, topRight: r, bottomLeft: !mine && tail ? t : r, bottomRight: mine && tail ? t : r);
    final ink = mine ? p.myText : p.ink, meta = mine ? p.myMeta : p.inkSoft;
    final width = MediaQuery.sizeOf(context).width * .78;
    final stamp = time == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(time!, style: OcType.meta.copyWith(fontSize: 12, color: meta)),
              if (tick != null) ...[const SizedBox(width: 3), OcTickIcon(tick!, color: meta, readColor: mine ? p.myText : p.action, size: 15)],
            ]),
          );
    final hasText = text != null && text!.isNotEmpty;
    final inner = _FillColumn(children: [
      if (author != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 12, 0),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(child: Text(author!, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: authorColor ?? p.action))),
            if (badge != null) ...[const SizedBox(width: 6), badge!],
          ]),
        ),
      if (forwarded != null)
        Padding(
          padding: EdgeInsets.fromLTRB(14, author == null ? 8 : 2, 12, 0),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.shortcut_rounded, size: 14, color: meta),
            const SizedBox(width: 4),
            Text(forwarded!, style: OcType.meta.copyWith(fontSize: 12, fontStyle: FontStyle.italic, color: meta)),
          ]),
        ),
      if (quote != null) _Fill(child: Padding(padding: const EdgeInsets.fromLTRB(6, 6, 6, 0), child: quote!)),
      if (child != null) Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 0), child: child!),
      if (media != null) Padding(padding: EdgeInsets.only(top: author != null || quote != null || forwarded != null ? 6 : 0), child: media!),
      if (hasText || media == null)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 7, 12, 7),
          child: Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 8,
            children: [
              if (hasText) _text(text!, look.message(OcType.message.copyWith(fontSize: 16, color: ink)), mine ? ink : p.action),
              ?stamp,
            ],
          ),
        )
      else if (stamp != null)
        Padding(padding: const EdgeInsets.fromLTRB(12, 2, 10, 6), child: Align(alignment: Alignment.centerRight, widthFactor: 1, child: stamp)),
    ]);
    Widget bubble = OcSurface(
      kind: mine ? OcSurfaceKind.myBubble : OcSurfaceKind.theirBubble,
      borderRadius: shape,
      child: ClipRRect(borderRadius: shape, child: inner),
    );
    if (failed != null) bubble = DecoratedBox(position: DecorationPosition.foreground, decoration: BoxDecoration(borderRadius: shape, border: Border.all(color: p.bad, width: 1.5)), child: bubble);
    if (focused) bubble = DecoratedBox(position: DecorationPosition.foreground, decoration: BoxDecoration(borderRadius: shape, border: Border.all(color: p.action, width: 2)), child: bubble);
    return Semantics(
      label: semanticsLabel,
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width),
          child: Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            GestureDetector(onLongPress: onLongPress, onDoubleTap: onDoubleTap, child: bubble),
            if (reactions != null) Padding(padding: const EdgeInsets.only(top: 4), child: reactions!),
            if (flag != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.flag_rounded, size: 14, color: p.bad),
                  const SizedBox(width: 4),
                  Text(flag!, style: OcType.label.copyWith(color: p.bad)),
                ]),
              ),
            if (failed != null)
              OcPressable(
                onTap: onRetry,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.refresh_rounded, size: 15, color: p.bad),
                    const SizedBox(width: 4),
                    Text(failed!, style: OcType.meta.copyWith(color: p.bad)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  /// the text, with "@Name" of [mentions] in bold (in the action colour in others' bubbles) and [highlight] marked
  Widget _text(String text, TextStyle style, Color accent) {
    final names = mentions.where((n) => n.isNotEmpty && text.contains('@$n')).toList()..sort((a, b) => b.length.compareTo(a.length));
    final mark = highlight?.trim() ?? '';
    final ranges = <(int, int, bool)>[];   // start, end, is a mention
    if (names.isNotEmpty) {
      for (final m in RegExp(names.map((n) => RegExp.escape('@$n')).join('|')).allMatches(text)) {
        ranges.add((m.start, m.end, true));
      }
    }
    if (mark.length >= 2) {
      for (final m in RegExp(RegExp.escape(mark), caseSensitive: false).allMatches(text)) {
        if (!ranges.any((r) => m.start < r.$2 && m.end > r.$1)) ranges.add((m.start, m.end, false));
      }
    }
    if (ranges.isEmpty) return Text(text, style: style);
    ranges.sort((a, b) => a.$1.compareTo(b.$1));
    final spans = <TextSpan>[];
    var at = 0;
    for (final r in ranges) {
      if (r.$1 > at) spans.add(TextSpan(text: text.substring(at, r.$1)));
      spans.add(TextSpan(
        text: text.substring(r.$1, r.$2),
        style: r.$3 ? TextStyle(fontWeight: FontWeight.w700, color: accent) : const TextStyle(backgroundColor: Color(0xFFFFD54A), color: Color(0xFF1B1B1B)),
      ));
      at = r.$2;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    return Text.rich(TextSpan(style: style, children: spans));
  }
}

/// A part of the bubble as wide as the widest part (the quoted message spans the whole bubble, as in other chat apps).
class _Fill extends ParentDataWidget<_FillData> {
  const _Fill({required super.child});

  @override
  void applyParentData(RenderObject o) {
    final d = o.parentData as _FillData;
    if (!d.fill) {
      d.fill = true;
      o.parent?.markNeedsLayout();
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => _FillColumn;
}

class _FillData extends ContainerBoxParentData<RenderBox> {
  bool fill = false;
}

/// The bubble's parts top to bottom, left-aligned, as narrow as the widest; the [_Fill] ones stretched to that width.
/// (No IntrinsicWidth: the voice waveform measures itself with a LayoutBuilder, which can't report one.)
class _FillColumn extends MultiChildRenderObjectWidget {
  const _FillColumn({super.children});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFillColumn();
}

class _RenderFillColumn extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _FillData>, RenderBoxContainerDefaultsMixin<RenderBox, _FillData> {
  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FillData) child.parentData = _FillData();
  }

  Iterable<RenderBox> get _kids sync* {
    var c = firstChild;
    while (c != null) {
      yield c;
      c = childAfter(c);
    }
  }

  @override
  void performLayout() {
    final loose = BoxConstraints(maxWidth: constraints.maxWidth);
    var w = 0.0;
    for (final c in _kids) {
      c.layout(loose, parentUsesSize: true);
      w = math.max(w, c.size.width);
    }
    w = constraints.constrainWidth(w);
    var y = 0.0;
    for (final c in _kids) {
      final d = c.parentData as _FillData;
      if (d.fill && c.size.width != w) c.layout(BoxConstraints.tightFor(width: w), parentUsesSize: true);
      d.offset = Offset(0, y);
      y += c.size.height;
    }
    size = constraints.constrain(Size(w, y));
  }

  @override
  double computeMinIntrinsicWidth(double h) => _kids.fold(0.0, (m, c) => math.max(m, c.getMinIntrinsicWidth(double.infinity)));
  @override
  double computeMaxIntrinsicWidth(double h) => _kids.fold(0.0, (m, c) => math.max(m, c.getMaxIntrinsicWidth(double.infinity)));
  @override
  double computeMinIntrinsicHeight(double w) => _kids.fold(0.0, (m, c) => m + c.getMinIntrinsicHeight(w));
  @override
  double computeMaxIntrinsicHeight(double w) => _kids.fold(0.0, (m, c) => m + c.getMaxIntrinsicHeight(w));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final loose = BoxConstraints(maxWidth: constraints.maxWidth);
    var w = 0.0, h = 0.0;
    for (final c in _kids) {
      final s = c.getDryLayout(loose);
      w = math.max(w, s.width);
      h += s.height;
    }
    return constraints.constrain(Size(w, h));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}
