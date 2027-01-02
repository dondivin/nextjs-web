import 'package:flutter/material.dart';

import '../../../models/chat_room.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_badge.dart';
import 'oc_message_parts.dart';
import 'oc_pressable.dart';

/// A small tag after a title ("Partner", "Channel", "LIVE 2–1").
class OcTag extends StatelessWidget {
  const OcTag(this.text, {super.key, this.live = false, this.answer = false});

  final String text;
  final bool live;

  /// what someone answered to a group's question: an outline, so that nobody can write themself the team's tag
  final bool answer;

  /// Somebody's answers in a group, for next to their name. The first [most]; "+2" says there are more.
  static List<Widget> answers(List<String> all, {int most = 3}) => [
    for (final a in all.take(most)) OcTag(a, answer: true),
    if (all.length > most) OcTag('+${all.length - most}', answer: true),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Container(
      constraints: const BoxConstraints(minHeight: 20),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: live ? p.bad : answer ? null : p.soft,
        border: answer ? Border.all(color: p.inkSoft.withValues(alpha: .45)) : null,
        borderRadius: OcShapes.r(6),
      ),
      child: Align(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.badge.copyWith(color: live ? Colors.white : p.inkSoft)),
      ),
    );
  }
}

/// A conversation in the chat list (B1; 9 × 20 padding, gap 14, avatar 52): title with tags and the time on the first
/// line; ticks, the preview and the unread count (or a muted bell) on the second.
class OcChatRow extends StatelessWidget {
  const OcChatRow({
    super.key,
    required this.avatar,
    required this.title,
    required this.preview,
    this.highlight,
    this.tags = const [],
    this.time = '',
    this.unread = 0,
    this.marked = false,
    this.lead,
    this.ticks,
    this.accentPreview = false,
    this.muted = false,
    this.pinned = false,
    this.locked = false,
    this.onTap,
    this.onLongPress,
    this.semanticsLabel,
  });

  final Widget avatar;
  final String title;

  /// letters of [title] to mark (search)
  final String? highlight;
  final List<Widget> tags;
  final String preview;
  final String time;
  final int unread;

  /// marked as unread by me: a dot, when nothing new came
  final bool marked;

  /// before the preview, in the action colour ("Draft:")
  final String? lead;
  final OcTick? ticks;

  /// typing… / an invitation: the preview in the action colour
  final bool accentPreview;
  final bool muted;

  /// pinned to the top (B6): a pin at the end of the second line
  final bool pinned;
  final bool locked;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// what a screen reader says instead of [title] ("Ana, 2 unread"), before the time and the preview
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final titleStyle = OcType.name.copyWith(color: p.ink);
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen, vertical: 9),
      child: Row(children: [
        ExcludeSemantics(child: avatar),   // (the title says who)
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              // the title takes all the room the time leaves (tags stay next to it)
              Expanded(
                child: Row(children: [
                  Flexible(child: ExcludeSemantics(excluding: semanticsLabel != null, child: highlight == null ? Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle) : OcHighlight(text: title, query: highlight!, style: titleStyle))),
                  if (locked) ...[const SizedBox(width: 5), Icon(Icons.lock_outline_rounded, size: 14, color: p.inkSoft)],
                  for (final t in tags) ...[const SizedBox(width: 6), t],
                ]),
              ),
              if (time.isNotEmpty) ...[
                const SizedBox(width: OcSpace.s),
                Text(time, style: OcType.tiny.copyWith(fontWeight: unread > 0 || marked ? FontWeight.w700 : FontWeight.w500, color: (unread > 0 || marked) && !muted ? p.action : p.inkSoft)),
              ],
            ]),
            const SizedBox(height: 3),
            Row(children: [
              if (ticks != null) ...[OcTickIcon(ticks!), const SizedBox(width: 3)],
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    if (lead != null) TextSpan(text: '$lead ', style: TextStyle(fontWeight: FontWeight.w700, color: p.action)),
                    TextSpan(text: preview),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OcType.small.copyWith(color: accentPreview ? p.action : p.inkSoft),
                ),
              ),
              if (muted) ...[const SizedBox(width: 6), Icon(Icons.notifications_off_outlined, size: 17, color: p.inkSoft)],
              if (pinned && unread == 0 && !marked) ...[const SizedBox(width: 6), Icon(Icons.push_pin_outlined, size: 17, color: p.inkSoft)],
              if (unread > 0 || marked) ...[const SizedBox(width: 6), OcBadge(count: unread, muted: muted, dot: marked)],
            ]),
          ]),
        ),
      ]),
    );
    return Semantics(
      label: semanticsLabel,
      child: OcPressable(onTap: onTap, onLongPress: onLongPress, scale: .98, child: row),
    );
  }
}

/// [text] with the letters of [query] marked in the action colour (search results).
class OcHighlight extends StatelessWidget {
  const OcHighlight({super.key, required this.text, required this.query, required this.style});

  final String text;
  final String query;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final i = query.isEmpty ? -1 : text.toLowerCase().indexOf(query.toLowerCase());
    if (i < 0) return Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    final mark = style.copyWith(color: context.oc.action);
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: text.substring(0, i)),
        TextSpan(text: text.substring(i, i + query.length), style: mark),
        TextSpan(text: text.substring(i + query.length)),
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}
