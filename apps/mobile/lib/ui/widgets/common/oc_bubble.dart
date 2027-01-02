import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../models/chat_room.dart';
import '../../../utils/links.dart';
import '../../common/theme/oc_bubble_style.dart';
import '../../common/theme/oc_chat_look.dart';
import '../../common/theme/oc_palette.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_edit_motion.dart';
import 'oc_message_parts.dart';
import 'oc_pressable.dart';
import 'oc_wallpaper.dart';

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
    this.tags = const [],
    this.forwarded,
    this.quote,
    this.media,
    this.foot,
    this.note,
    this.link,
    this.onLink,
    this.pinned = false,
    this.saved = false,
    this.child,
    this.first = true,
    this.last = true,
    this.tick,
    this.reactions,
    this.failed,
    this.onRetry,
    this.flag,
    this.onTap,
    this.onLongPress,
    this.onDoubleTap,
    this.wide = false,
    this.quiet,
    this.mute = false,
    this.picture = false,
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

  /// next to the name, under it when there is no room: the team's tag, their answers in this group (OcTag)
  final List<Widget> tags;

  /// "Forwarded"
  final String? forwarded;

  /// the message this one answers (OcReplyQuote)
  final Widget? quote;

  /// a photo, a voice message, a card…
  final Widget? media;

  /// under [media] without a text: on the line of the time, before it
  final Widget? foot;

  /// under the text: that it is a translation, and what a tap does (OcBubbleNote)
  final OcBubbleNote? note;

  /// the preview of a link in the text (OcLinkCard), above it
  final Widget? link;

  /// a web link in the text was tapped (null: links are plain text)
  final ValueChanged<String>? onLink;

  /// pinned at the top of the chat: a small pin next to the time
  final bool pinned;

  /// saved by me: a small bookmark next to the time
  final bool saved;

  /// anything else above the text
  final Widget? child;

  /// first / last of a run by the same person: where the shapes put their tail or their small corner
  final bool first, last;
  final OcTick? tick;

  /// OcReactions, under the bubble
  final Widget? reactions;

  /// didn't send: the text under the bubble ("Didn't send this one · Tap to try again")
  final String? failed;
  final VoidCallback? onRetry;

  /// the team: "Reported by 3" (red, under the bubble)
  final String? flag;
  /// nobody's words: a message that can't be read here (yet). This mark, then [text] soft and slanted
  final IconData? quiet;

  /// with [quiet]: only the mark for now, the words come softly if it lasts
  final bool mute;

  /// [media] is a photo, a video, a GIF or a map: as wide as the bubble, whatever is written under it, with a thin border of the
  /// bubble's colour around it ([OcBubbleStyle.frame])
  final bool wide;

  /// [media] is a picture: with nothing written under it, the time is on it
  final bool picture;

  /// anywhere on it, its edges too: a card that opens something (what has its own tap inside keeps it)
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onDoubleTap;
  final String? semanticsLabel;

  static BorderSide _stripe(Color c) => BorderSide(color: c.withValues(alpha: .6), width: OcBubbleStyle.stripe);

  /// (with a [foot] the two are one card, as wide as the bubble)
  Widget _above(Widget w) => foot == null && !wide ? w : _Fill(child: w);

  /// a picture in its border (words under it have their own room)
  Widget _framed(OcBubbleStyle style, Widget w, {required bool below}) {
    final above = author != null || quote != null || forwarded != null || child != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(OcBubbleStyle.frame, above ? 6 : OcBubbleStyle.frame, OcBubbleStyle.frame, below ? 0 : OcBubbleStyle.frame),
      child: ClipRRect(borderRadius: style.picture(above: above, below: below), child: w),
    );
  }

  Widget _timeOver(Widget stamp) => Stack(fit: StackFit.passthrough, children: [
        media!,
        Positioned(
          right: 8,
          bottom: 8,
          child: IgnorePointer(
            child: Container(
              key: const Key('time-over'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)),
              child: stamp,
            ),
          ),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final theme = OcTheme.of(context), look = context.ocLook;
    final style = OcBubbleStyle(shape: look.shape, mine: mine, first: first, last: last);
    final p = style.inside(theme.palette);
    final ink = mine ? p.myText : p.ink, meta = mine ? p.myMeta : p.inkSoft;
    final lines = style.shape == OcBubbleShape.lines, inset = style.inset, outset = style.outset;
    final width = MediaQuery.sizeOf(context).width * (lines ? .86 : .78);
    final hasText = text != null && text!.isNotEmpty;
    final over = picture && media != null && !hasText && foot == null && link == null && note == null;
    final said = over ? Colors.white : meta;
    final stamp = time == null
        ? null
        : Padding(
            padding: EdgeInsets.only(top: over ? 0 : 3),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (pinned) ...[Icon(Icons.push_pin_rounded, size: 13, color: said), const SizedBox(width: 3)],
              if (saved) ...[Icon(Icons.bookmark_rounded, size: 13, color: said), const SizedBox(width: 3)],
              Text(time!, style: OcType.tiny.copyWith(color: said)),
              if (tick != null) ...[const SizedBox(width: 3), OcTickIcon(tick!, color: said, readColor: over ? const Color(0xFF8FD3FF) : mine ? p.tick ?? p.myText : p.action, size: 15)],
            ]),
          );
    Widget inner = _FillColumn(children: [
      if (author != null)
        Padding(
          padding: EdgeInsets.fromLTRB(inset, lines ? 2 : 8, outset, 0),
          child: Wrap(spacing: 6, runSpacing: 3, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(author!, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: ocLegible(authorColor ?? p.action, on: lines ? p.ground : p.theirBubble, ink: p.ink))),
            ...tags,
          ]),
        ),
      if (forwarded != null)
        Padding(
          padding: EdgeInsets.fromLTRB(inset, author == null ? 8 : 2, outset, 0),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.shortcut_rounded, size: 14, color: meta),
            const SizedBox(width: 4),
            Text(forwarded!, style: OcType.tiny.copyWith(fontStyle: FontStyle.italic, color: meta)),
          ]),
        ),
      if (quote != null) _Fill(child: Padding(padding: const EdgeInsets.fromLTRB(6, 6, 6, 0), child: quote!)),
      if (child != null) Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 0), child: child!),
      if (media != null)
        _above(wide
            ? _framed(style, over && stamp != null ? _timeOver(stamp) : media!, below: hasText || foot != null || link != null || (stamp != null && !over))
            : Padding(padding: EdgeInsets.only(top: author != null || quote != null || forwarded != null ? 6 : 0), child: over && stamp != null ? _timeOver(stamp) : media!)),
      if (link != null) _Fill(child: Padding(padding: const EdgeInsets.fromLTRB(6, 6, 6, 0), child: link!)),
      if (hasText && note != null) ...[
        Padding(
          padding: EdgeInsets.fromLTRB(inset, lines ? 2 : 7, outset, 0),
          child: OcSwap(
            from: const Offset(0, .12),
            child: KeyedSubtree(key: ValueKey(text), child: _text(text!, look.message(style.text(OcType.message.copyWith(color: ink))), mine ? ink : p.action, look.message(OcType.message.copyWith(fontWeight: FontWeight.w700)))),
          ),
        ),
        Padding(padding: EdgeInsets.fromLTRB(inset, 6, outset, 0), child: note!),
        _Fill(
          child: Padding(
            padding: EdgeInsets.fromLTRB(inset, 0, outset, 2),
            child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Flexible(child: note!.action == null ? const SizedBox(height: 26) : OcBubbleAction(label: note!.action!, mine: mine, onTap: note!.onAction)),
              if (stamp != null) Padding(padding: const EdgeInsets.only(left: 12), child: stamp),
            ]),
          ),
        ),
      ] else if (hasText || media == null)
        Padding(
          padding: EdgeInsets.fromLTRB(inset, lines ? 2 : 7, outset, lines ? 3 : 7),
          child: Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 8,
            children: [
              if (quiet != null && hasText)
                OcQuietWords(icon: quiet!, text: text!, color: meta, style: look.message(style.text(OcType.message)), mute: mute)
              else if (hasText) _text(text!, look.message(style.text(OcType.message.copyWith(color: ink))), mine ? ink : p.action, look.message(OcType.message.copyWith(fontWeight: FontWeight.w700))),
              ?stamp,
            ],
          ),
        )
      else if (foot != null)
        _Fill(child: Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 2), child: Row(children: [Expanded(child: foot!), if (stamp != null) ...[const SizedBox(width: 8), stamp]])))
      else if (stamp != null && !over)
        // (at the right, however wide what is above it is)
        _Fill(child: Padding(padding: const EdgeInsets.fromLTRB(12, 2, 10, 6), child: Align(alignment: Alignment.centerRight, widthFactor: 1, heightFactor: 1, child: stamp))),
    ]);
    if (style.shape == OcBubbleShape.card) {
      inner = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(border: Border(left: mine ? BorderSide.none : _stripe(p.action), right: mine ? _stripe(p.myText) : BorderSide.none)),
        child: Padding(padding: style.padding, child: inner),
      );
    }
    // (what is inside reads its colours from the theme: a voice message, a poll, a quote)
    if (!identical(p, theme.palette)) inner = Theme(data: Theme.of(context).copyWith(extensions: [theme.copyWith(palette: p)]), child: inner);
    Widget bubble = OcSurface(
      kind: mine ? OcSurfaceKind.myBubble : OcSurfaceKind.theirBubble,
      look: style.surface(theme.palette, theme.style, onWall: OcOnWall.of(context)),
      borderRadius: style.corners,
      shape: style.tail == null ? null : style.border(),
      child: ClipRRect(borderRadius: style.corners, child: inner),
    );
    if (failed != null) bubble = DecoratedBox(position: DecorationPosition.foreground, decoration: ShapeDecoration(shape: style.border(BorderSide(color: p.bad, width: 1.5))), child: bubble);
    if (focused) bubble = DecoratedBox(position: DecorationPosition.foreground, decoration: ShapeDecoration(shape: style.border(BorderSide(color: p.action, width: 2))), child: bubble);
    return Semantics(
      label: semanticsLabel,
      child: Align(
        alignment: style.end ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(maxWidth: width + style.room.horizontal),
          padding: style.room,
          child: Column(crossAxisAlignment: style.end ? CrossAxisAlignment.end : CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            GestureDetector(behavior: onTap == null ? null : HitTestBehavior.opaque, onTap: onTap, onLongPress: onLongPress, onDoubleTap: onDoubleTap, child: bubble),
            if (reactions != null) Padding(padding: const EdgeInsets.only(top: 4), child: reactions!),
            if (flag != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: OcOnWall.plate(context, Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.flag_rounded, size: 14, color: p.bad),
                  const SizedBox(width: 4),
                  Text(flag!, style: OcType.label.copyWith(color: p.bad)),
                ])),
              ),
            if (failed != null)
              OcPressable(
                onTap: onRetry,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: OcOnWall.plate(context, Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.refresh_rounded, size: 15, color: p.bad),
                    const SizedBox(width: 4),
                    // (the server's reason can be long)
                    Flexible(child: Text(failed!, style: OcType.meta.copyWith(color: p.bad))),
                  ])),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  /// the text, with "@Name" of [mentions] in bold (in the action colour in others' bubbles) and [highlight] marked
  Widget _text(String text, TextStyle style, Color accent, TextStyle strong) {
    final names = mentions.where((n) => n.isNotEmpty && text.contains('@$n')).toList()..sort((a, b) => b.length.compareTo(a.length));
    final mark = highlight?.trim() ?? '';
    final ranges = <(int, int, bool)>[];   // start, end, is a mention
    final links = onLink == null ? const <({int start, int end, String url})>[] : OcLinks.all(text);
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
    if (ranges.isEmpty && links.isEmpty) return Text(text, style: style);
    // cut where anything starts or ends: a searched word can be inside a link
    final cuts = {0, text.length, for (final r in ranges) ...[r.$1, r.$2], for (final l in links) ...[l.start, l.end]}.toList()..sort();
    return _LinkText(
      style: style,
      onLink: onLink,
      parts: [
        for (var i = 0; i + 1 < cuts.length; i++)
          () {
            final a = cuts[i], b = cuts[i + 1];
            final r = ranges.where((r) => r.$1 <= a && r.$2 >= b).firstOrNull;
            final url = links.where((l) => l.start <= a && l.end >= b).firstOrNull?.url;
            var look = url == null ? null : TextStyle(color: accent, decoration: TextDecoration.underline, decorationColor: accent);
            if (r != null) {
              final own = r.$3 ? TextStyle(fontFamily: strong.fontFamily, fontWeight: strong.fontWeight, color: accent) : const TextStyle(backgroundColor: Color(0xFFFFD54A), color: Color(0xFF1B1B1B));
              look = look?.merge(own) ?? own;
            }
            return (text: text.substring(a, b), style: look, url: url);
          }(),
      ],
    );
  }
}

/// "Waiting for this message. This may take a while.": a mark and soft slanted words, so nobody takes them for what the
/// other person wrote. [mute]: the place is kept, the words aren't said yet.
class OcQuietWords extends StatelessWidget {
  const OcQuietWords({super.key, required this.icon, required this.text, required this.color, required this.style, this.mute = false});

  final IconData icon;
  final String text;
  final Color color;
  final TextStyle style;
  final bool mute;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: MediaQuery.textScalerOf(context).scale(style.fontSize ?? 15) * .12),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: AnimatedOpacity(
              opacity: mute ? 0 : 1,
              duration: context.motion(OcMotion.fade),
              child: Text(text, style: style.copyWith(color: color, fontStyle: FontStyle.italic)),
            ),
          ),
        ],
      );
}

/// The text of a bubble with parts in another style; those with a `url` can be tapped.
class _LinkText extends StatefulWidget {
  const _LinkText({required this.parts, required this.style, this.onLink});

  final List<({String text, TextStyle? style, String? url})> parts;
  final TextStyle style;
  final ValueChanged<String>? onLink;

  @override
  State<_LinkText> createState() => _LinkTextState();
}

class _LinkTextState extends State<_LinkText> {
  final _taps = <String, TapGestureRecognizer>{};

  TapGestureRecognizer _tap(String url) => (_taps[url] ??= TapGestureRecognizer())..onTap = () => widget.onLink?.call(url);

  @override
  void dispose() {
    for (final t in _taps.values) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text.rich(TextSpan(style: widget.style, children: [
        for (final p in widget.parts) TextSpan(text: p.text, style: p.style, recognizer: p.url == null ? null : _tap(p.url!)),
      ]));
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

/// A line about the text above it: "Translated from Kirundi by Google Translate", "Translating…", why it couldn't be. The
/// bubble puts [action] ("Show original") on the line of the time.
class OcBubbleNote extends StatelessWidget {
  const OcBubbleNote({super.key, required this.text, this.action, this.onAction, this.icon = Icons.translate_rounded});

  final String text;
  final String? action;
  final VoidCallback? onAction;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final color = context.oc.inkSoft, line = OcType.tiny.fontSize! * (OcType.tiny.height ?? 1.3);
    return OcSwap(
      from: const Offset(0, -.15),
      child: Semantics(
        key: ValueKey(text),
        liveRegion: true,
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(height: MediaQuery.textScalerOf(context).scale(line), child: Icon(icon, size: 14, color: color)),
          const SizedBox(width: 5),
          Flexible(child: Text(text, style: OcType.tiny.copyWith(color: color))),
        ]),
      ),
    );
  }
}

/// What a tap on a card does, in words, on the line of the time ([OcBubble.foot]): "4 votes · See votes", "Open in Maps".
class OcBubbleAction extends StatelessWidget {
  const OcBubbleAction({super.key, required this.label, this.mine = false, this.onTap});

  final String label;
  final bool mine;

  /// null: only words
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.oc, off = onTap == null;
    final color = mine ? (off ? p.myText.withValues(alpha: .75) : p.myText) : (off ? p.inkSoft : p.action);
    return Semantics(
      button: !off,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: OcShapes.tap),
          child: Align(alignment: AlignmentDirectional.centerStart, child: Text(label, style: OcType.meta.copyWith(fontWeight: off ? FontWeight.w500 : FontWeight.w700, color: color))),
        ),
      ),
    );
  }
}
