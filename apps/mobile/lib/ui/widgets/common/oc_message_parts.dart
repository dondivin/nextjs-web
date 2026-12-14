import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../models/chat_room.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';

/// The ticks of my message: ✓ sent, ✓✓ delivered, ✓✓ in the action colour read, a clock while sending.
class OcTickIcon extends StatelessWidget {
  const OcTickIcon(this.state, {super.key, this.color, this.readColor, this.size = 17});

  final OcTick state;
  final Color? color;
  final Color? readColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.oc, c = color ?? p.inkSoft;
    return switch (state) {
      OcTick.pending => Icon(Icons.schedule_rounded, size: size - 2, color: c),
      OcTick.sent => Icon(Icons.done_rounded, size: size, color: c),
      OcTick.delivered => Icon(Icons.done_all_rounded, size: size, color: c),
      OcTick.read => Icon(Icons.done_all_rounded, size: size, color: readColor ?? p.action),
    };
  }
}

/// "Today", "Yesterday", "12 Dec": the day above its messages.
class OcDayChip extends StatelessWidget {
  const OcDayChip(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: OcSpace.s),
          child: Semantics(
            header: true,
            child: OcSurface(
              kind: OcSurfaceKind.card,
              radius: 13,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              child: Text(text, style: OcType.meta.copyWith(fontSize: 13, color: context.oc.inkSoft)),
            ),
          ),
        ),
      );
}

/// A line from the room itself (welcome, "Lena joined"): centred, small, on a card.
class OcSystemNote extends StatelessWidget {
  const OcSystemNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: OcSpace.xs, horizontal: OcSpace.xxl),
          child: OcSurface(
            kind: OcSurfaceKind.card,
            radius: 13,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(text, textAlign: TextAlign.center, style: OcType.meta.copyWith(fontSize: 13, color: context.oc.inkSoft)),
          ),
        ),
      );
}

/// "New messages": where unread starts.
class OcNewDivider extends StatelessWidget {
  const OcNewDivider(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: OcSpace.s),
      child: Row(children: [
        Expanded(child: Divider(color: p.action.withValues(alpha: .4))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: OcSpace.s), child: Text(text, style: OcType.label.copyWith(color: p.action))),
        Expanded(child: Divider(color: p.action.withValues(alpha: .4))),
      ]),
    );
  }
}

/// A match event in the room (C11): "⚽ GOAL 58' Dahl, Harbour City · 2–1"; goals as an action-coloured pill.
class OcEventRow extends StatelessWidget {
  const OcEventRow({super.key, required this.kind, required this.minute, required this.title, required this.detail, this.off = false});

  /// 'goal', 'yellow', 'red'
  final String kind;
  final String minute;

  /// "GOAL", "Yellow card"
  final String title;

  /// "Dahl, Harbour City · 2–1"
  final String detail;

  /// a goal taken back (VAR)
  final bool off;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final goal = kind == 'goal' && !off;
    final fg = goal ? p.onAction : p.ink;
    final icon = switch (kind) {
      'yellow' => Container(width: 12, height: 16, decoration: BoxDecoration(color: const Color(0xFFF2C230), borderRadius: OcShapes.r(2))),
      'red' => Container(width: 12, height: 16, decoration: BoxDecoration(color: const Color(0xFFD83A2B), borderRadius: OcShapes.r(2))),
      _ => Icon(Icons.sports_soccer_rounded, size: 18, color: goal ? p.action : p.inkSoft),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: OcSpace.s),
        child: Semantics(
          label: '$title $minute. $detail',
          excludeSemantics: true,
          child: Container(
            height: 44,
            padding: const EdgeInsets.fromLTRB(8, 0, 18, 0),
            decoration: BoxDecoration(color: goal ? p.action : p.card, borderRadius: OcShapes.r(22), border: goal ? null : Border.all(color: p.line)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 30, height: 30, alignment: Alignment.center, decoration: BoxDecoration(color: goal ? p.onAction : p.soft, shape: BoxShape.circle), child: icon),
              const SizedBox(width: 10),
              Text('$title $minute', style: OcType.score(21).copyWith(color: fg, decoration: off ? TextDecoration.lineThrough : null)),
              const SizedBox(width: 10),
              Flexible(child: Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontSize: 14, fontWeight: FontWeight.w600, color: fg))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "Ana is typing" with three dots that bounce (still when the phone asks for less motion).
class OcTypingRow extends StatefulWidget {
  const OcTypingRow(this.text, {super.key});

  final String text;

  @override
  State<OcTypingRow> createState() => _OcTypingRowState();
}

class _OcTypingRowState extends State<OcTypingRow> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.reduceMotion ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Semantics(
      liveRegion: true,
      label: widget.text,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: OcSpace.xs),
        child: Row(children: [
          OcSurface(
            kind: OcSurfaceKind.card,
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: EdgeInsets.only(left: i == 0 ? 0 : 3),
                    // each dot bounces a little after the one before
                    child: Transform.translate(
                      offset: Offset(0, -3 * math.max(0, math.sin(((_c.value - i * .15) % 1) * 2 * math.pi))),
                      child: Container(width: 5, height: 5, decoration: BoxDecoration(color: p.action, shape: BoxShape.circle)),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(child: Text(widget.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: p.action, fontWeight: FontWeight.w500))),
        ]),
      ),
    );
  }
}

/// The quoted message inside a bubble (a reply): a bar, the name, one line. Tap: jump to it.
class OcReplyQuote extends StatelessWidget {
  const OcReplyQuote({super.key, required this.name, required this.text, this.mine = false, this.icon, this.onTap});

  final String name;
  final String text;

  /// inside my bubble: my colours
  final bool mine;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final ink = mine ? p.myText : p.ink;
    return OcPressable(
      onTap: onTap,
      scale: .98,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        decoration: BoxDecoration(
          color: (mine ? p.myText : p.ink).withValues(alpha: .08),
          borderRadius: OcShapes.r(10),
          border: Border(left: BorderSide(color: mine ? p.myText.withValues(alpha: .7) : p.action, width: 3)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: mine ? ink : p.action)),
          Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 15, color: ink.withValues(alpha: .75)), const SizedBox(width: 4)],
            Flexible(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: ink.withValues(alpha: .8)))),
          ]),
        ]),
      ),
    );
  }
}

/// One reaction under a bubble: emoji and count; mine in the action colour.
class OcReaction {
  const OcReaction({required this.key, required this.emoji, required this.count, required this.mine});

  final String key;
  final String emoji;
  final int count;
  final bool mine;
}

/// The reactions under a bubble. Tap one: the same reaction from me (or take mine back).
class OcReactions extends StatelessWidget {
  const OcReactions({super.key, required this.items, this.onTap, this.labelOf});

  final List<OcReaction> items;
  final ValueChanged<String>? onTap;

  /// what a screen reader says for one ("3 fire reactions, including yours")
  final String Function(OcReaction)? labelOf;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Wrap(spacing: 4, runSpacing: 4, children: [
      for (final r in items)
        OcPressable(
          onTap: onTap == null ? null : () => onTap!(r.key),
          label: labelOf?.call(r),
          child: Container(
            height: 28,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: r.mine ? p.action.withValues(alpha: .14) : p.card,
              borderRadius: OcShapes.r(14),
              border: Border.all(color: r.mine ? p.action : p.line),
            ),
            child: ExcludeSemantics(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(r.emoji, style: const TextStyle(fontSize: 14)),
                if (r.count > 1) ...[const SizedBox(width: 4), Text('${r.count}', style: OcType.label.copyWith(fontSize: 12.5, color: r.mine ? p.action : p.ink))],
              ]),
            ),
          ),
        ),
    ]);
  }
}

/// A photo in a bubble: the tiny blurred preview first, then the picture; a padlock / "expired" card instead when
/// it can't be seen.
class OcPhotoView extends StatelessWidget {
  const OcPhotoView({super.key, required this.url, this.thumb, required this.width, required this.height, this.onTap, this.label, this.heroTag, this.tapToLoad});

  /// J11: not loaded yet ("Tap to load" over the blurred preview)
  final String? tapToLoad;

  final String url;

  /// `data:image/...;base64,…` (from the server)
  final String? thumb;
  final int width, height;
  final VoidCallback? onTap;
  final String? label;
  final Object? heroTag;

  static ImageProvider? thumbImage(String? thumb) {
    if (thumb == null) return null;
    final i = thumb.indexOf('base64,');
    if (i < 0) return null;
    try {
      return MemoryImage(base64Decode(thumb.substring(i + 7)));
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final maxW = MediaQuery.sizeOf(context).width * .66;
    final ratio = width > 0 && height > 0 ? width / height : 4 / 3;
    final w = maxW, h = (w / ratio).clamp(120.0, 360.0);
    final blur = thumbImage(thumb);
    // (a photo still on its way has no address yet: its thumb is the phone's own copy, shown sharp)
    final sending = tapToLoad == null && (url.isEmpty || !url.startsWith('http'));
    Widget img = tapToLoad != null
        ? const SizedBox.shrink()
        : sending
        ? (blur != null ? Image(image: blur, width: w, height: h, fit: BoxFit.cover) : const SizedBox.shrink())
        : Image.network(
      url,
      width: w,
      height: h,
      fit: BoxFit.cover,
      frameBuilder: (context, child, frame, sync) => sync || frame != null ? child : const SizedBox.shrink(),
      errorBuilder: (_, _, _) => Center(child: Icon(Icons.broken_image_outlined, color: p.inkSoft)),
    );
    if (heroTag != null && !sending) img = Hero(tag: heroTag!, child: img);
    return Semantics(
      image: true,
      button: onTap != null,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(fit: StackFit.expand, children: [
            if (blur != null) Image(image: blur, fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: p.soft)) else ColoredBox(color: p.soft),
            img,
            if (tapToLoad != null)
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: OcShapes.r(18)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.download_rounded, size: 18, color: Colors.white),
                    const SizedBox(width: 6),
                    Text(tapToLoad!, style: OcType.label.copyWith(color: Colors.white)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// A voice message: play, the waveform of its peaks, the length. [onPlay] null: playing isn't available.
class OcVoiceView extends StatelessWidget {
  const OcVoiceView({super.key, required this.peaks, required this.length, this.mine = false, this.onPlay, this.label, this.playing = false});

  /// this one is playing: a pause button
  final bool playing;

  final List<int> peaks;
  final String length;
  final bool mine;
  final VoidCallback? onPlay;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final fg = mine ? p.myText : p.ink;
    final bars = peaks.isEmpty ? List.filled(28, 30) : peaks;
    return Semantics(
      label: label,
      child: SizedBox(
        width: 220,
        child: Row(children: [
          OcPressable(
            onTap: onPlay,
            selected: playing,
            child: Container(width: 38, height: 38, decoration: BoxDecoration(color: mine ? p.myText.withValues(alpha: .18) : p.action, shape: BoxShape.circle), child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: mine ? fg : p.onAction)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 28,
              child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                for (final b in bars.take(32))
                  Expanded(child: Center(child: Container(width: 2.5, height: 4 + 22 * (b.clamp(0, 100) / 100), decoration: BoxDecoration(color: fg.withValues(alpha: .55), borderRadius: OcShapes.r(2))))),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          Text(length, style: OcType.meta.copyWith(fontSize: 12, color: fg.withValues(alpha: .75))),
        ]),
      ),
    );
  }
}

/// A picture or voice message that can't be shown: padlock / expired, with the reason.
class OcMediaCard extends StatelessWidget {
  const OcMediaCard({super.key, required this.text, this.icon = Icons.lock_outline_rounded});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Container(
      width: 220,
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
      decoration: BoxDecoration(color: p.soft, borderRadius: OcShapes.r(16)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: p.inkSoft),
        const SizedBox(height: 6),
        Text(text, textAlign: TextAlign.center, style: OcType.meta.copyWith(color: p.inkSoft)),
      ]),
    );
  }
}
