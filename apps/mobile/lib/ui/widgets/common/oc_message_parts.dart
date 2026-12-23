import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../models/chat_room.dart';
import '../../common/oc_media_source.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_emoji.dart';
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
  const OcSystemNote(this.text, {super.key, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final label = Text(
      text,
      textAlign: TextAlign.center,
      style: OcType.meta.copyWith(fontSize: 13, color: p.inkSoft),
    );
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: OcSpace.xs, horizontal: OcSpace.xxl),
        child: OcSurface(
          kind: OcSurfaceKind.card,
          radius: 13,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: icon == null
              ? label
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 14, color: p.inkSoft),
                    const SizedBox(width: 6),
                    Flexible(child: label),
                  ],
                ),
        ),
      ),
    );
  }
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
      child: Row(
        children: [
          Expanded(child: Divider(color: p.action.withValues(alpha: .4))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: OcSpace.s),
            child: Text(text, style: OcType.label.copyWith(color: p.action)),
          ),
          Expanded(child: Divider(color: p.action.withValues(alpha: .4))),
        ],
      ),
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
      'yellow' => Container(
        width: 12,
        height: 16,
        decoration: BoxDecoration(color: const Color(0xFFF2C230), borderRadius: OcShapes.r(2)),
      ),
      'red' => Container(
        width: 12,
        height: 16,
        decoration: BoxDecoration(color: const Color(0xFFD83A2B), borderRadius: OcShapes.r(2)),
      ),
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
            decoration: BoxDecoration(
              color: goal ? p.action : p.card,
              borderRadius: OcShapes.r(22),
              border: goal ? null : Border.all(color: p.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: goal ? p.onAction : p.soft, shape: BoxShape.circle),
                  child: icon,
                ),
                const SizedBox(width: 10),
                Text(
                  '$title $minute',
                  style: OcType.score(21).copyWith(color: fg, decoration: off ? TextDecoration.lineThrough : null),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OcType.body.copyWith(fontSize: 14, fontWeight: FontWeight.w600, color: fg),
                  ),
                ),
              ],
            ),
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
        child: Row(
          children: [
            OcSurface(
              kind: OcSurfaceKind.card,
              radius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Padding(
                        padding: EdgeInsets.only(left: i == 0 ? 0 : 3),
                        // each dot bounces a little after the one before
                        child: Transform.translate(
                          offset: Offset(0, -3 * math.max(0, math.sin(((_c.value - i * .15) % 1) * 2 * math.pi))),
                          child: Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(color: p.action, shape: BoxShape.circle),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                widget.text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: OcType.meta.copyWith(color: p.action, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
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
    final box = Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        decoration: BoxDecoration(
          color: (mine ? p.myText : p.ink).withValues(alpha: .08),
          borderRadius: OcShapes.r(10),
          border: Border(left: BorderSide(color: mine ? p.myText.withValues(alpha: .7) : p.action, width: 3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: mine ? ink : p.action),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 15, color: ink.withValues(alpha: .75)), const SizedBox(width: 4)],
                Flexible(
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: OcType.meta.copyWith(color: ink.withValues(alpha: .8)),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    // (without a tap it is plain text, not a switched-off button: no fading)
    return onTap == null ? box : OcPressable(onTap: onTap, scale: .98, child: box);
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
/// A reaction that comes in while the message is on screen pops in; a count that changes gives its chip a bounce.
class OcReactions extends StatefulWidget {
  const OcReactions({super.key, required this.items, this.onTap, this.labelOf});

  final List<OcReaction> items;
  final ValueChanged<String>? onTap;

  /// what a screen reader says for one ("3 fire reactions, including yours")
  final String Function(OcReaction)? labelOf;

  @override
  State<OcReactions> createState() => _OcReactionsState();
}

class _OcReactionsState extends State<OcReactions> {
  // (the ones there when the message was first shown don't pop: scrolling back to it is not news)
  late final Set<String> _seen = {for (final r in widget.items) r.key};
  // (each time a chip is new or changes, its emoji plays once)
  final _shots = <String, int>{};

  @override
  void didUpdateWidget(OcReactions old) {
    super.didUpdateWidget(old);
    final before = {for (final r in old.items) r.key: r};
    for (final r in widget.items) {
      final b = before[r.key];
      if (b == null || b.count != r.count || b.mine != r.mine) _shots[r.key] = (_shots[r.key] ?? 0) + 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.oc, still = context.reduceMotion;
    final out = Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final r in widget.items)
          _ReactionChip(
            key: ValueKey(r.key),
            r: r,
            pop: !still && !_seen.contains(r.key),
            still: still,
            child: OcPressable(
              onTap: widget.onTap == null ? null : () => widget.onTap!(r.key),
              label: widget.labelOf?.call(r),
              child: Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: r.mine ? p.action.withValues(alpha: .14) : p.card,
                  borderRadius: OcShapes.r(14),
                  border: Border.all(color: r.mine ? p.action : p.line),
                ),
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OcEmoji(reaction: r.key, emoji: r.emoji, size: 17, play: OcEmojiPlay.once, shot: _shots[r.key] ?? 0),
                      if (r.count > 1) ...[
                        const SizedBox(width: 4),
                        Text('${r.count}', style: OcType.label.copyWith(fontSize: 12.5, color: r.mine ? p.action : p.ink)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    _seen.addAll(widget.items.map((r) => r.key));
    return out;
  }
}

/// One chip: pops in when new ([pop]), bounces when its count or mine changes.
class _ReactionChip extends StatefulWidget {
  const _ReactionChip({super.key, required this.r, required this.pop, required this.still, required this.child});

  final OcReaction r;
  final bool pop, still;
  final Widget child;

  @override
  State<_ReactionChip> createState() => _ReactionChipState();
}

class _ReactionChipState extends State<_ReactionChip> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: widget.pop ? 0 : 1);
  bool _fromZero = false;

  @override
  void initState() {
    super.initState();
    if (widget.pop) {
      _fromZero = true;
      _c.forward();
    }
  }

  @override
  void didUpdateWidget(_ReactionChip old) {
    super.didUpdateWidget(old);
    if (!widget.still && (old.r.count != widget.r.count || old.r.mine != widget.r.mine)) {
      _fromZero = false;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) {
      final t = _c.value;
      // new: grows from nothing past its size and settles; changed: a quick swell and back
      final s = _fromZero ? Curves.elasticOut.transform(t).clamp(0.0, 1.4) : 1 + .28 * math.sin(math.pi * t);
      return Transform.scale(scale: s, child: child);
    },
    child: widget.child,
  );
}

/// A big emoji that springs up out of a message and fades (a double-tap, or a reaction picked in the menu).
/// Give it a new [shot] each time; it draws nothing in between, and nothing when motion is turned down.
class OcReactionBurst extends StatefulWidget {
  const OcReactionBurst({super.key, required this.reaction, required this.emoji, required this.shot});

  /// the reaction key ('love'…), for its animation
  final String? reaction;
  final String? emoji;
  final int shot;

  @override
  State<OcReactionBurst> createState() => _OcReactionBurstState();
}

class _OcReactionBurstState extends State<OcReactionBurst> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didUpdateWidget(OcReactionBurst old) {
    super.didUpdateWidget(old);
    if (widget.shot != old.shot && widget.emoji != null && !context.reduceMotion) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        if (widget.emoji == null || t == 0 || t == 1) return const SizedBox.shrink();
        final grow = Curves.elasticOut.transform((t / .55).clamp(0.0, 1.0));
        final fade = t < .6 ? 1.0 : 1 - (t - .6) / .4;
        return Opacity(
          opacity: fade.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, -28 * Curves.easeOut.transform(t)),
            child: Transform.rotate(
              angle: .18 * math.sin(math.pi * 2 * t) * (1 - t),
              child: Transform.scale(
                scale: .3 + .9 * grow,
                child: OcEmoji(reaction: widget.reaction ?? '', emoji: widget.emoji!, size: 68, play: OcEmojiPlay.once, shot: widget.shot),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// A photo in a bubble: the tiny blurred preview first, then the picture; a padlock / "expired" card instead when
/// it can't be seen.
class OcPhotoView extends StatelessWidget {
  const OcPhotoView({
    super.key,
    required this.url,
    this.thumb,
    required this.width,
    required this.height,
    this.onTap,
    this.label,
    this.heroTag,
    this.tapToLoad,
    this.loading = false,
  });

  /// J11: not loaded yet: "↓ 1.2 MB" (or "Tap to load") over the blurred preview
  final String? tapToLoad;

  /// its download is on its way: a spinner in place of the arrow
  final bool loading;

  final String url;

  /// `data:image/...;base64,…` (from the server)
  final String? thumb;
  final int width, height;
  final VoidCallback? onTap;
  final String? label;
  final Object? heroTag;

  /// The picture while it flies between the bubble and the viewer: always "cover", so it starts as the bubble shows it
  /// (cropped) and ends as the whole picture, instead of re-fitting (a jump) on the first frame.
  static Widget flightOf(String url) {
    final p = OcMediaSource.image(url);
    return SizedBox.expand(
      child: Image(image: p, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox.shrink()),
    );
  }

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
    final isFile = url.startsWith('file:');
    final sending = tapToLoad == null && (url.isEmpty || (!url.startsWith('http') && !isFile));
    Widget img = tapToLoad != null
        ? const SizedBox.shrink()
        : sending
        ? (blur != null ? Image(image: blur, width: w, height: h, fit: BoxFit.cover) : const SizedBox.shrink())
        : isFile
        ? Image.file(
            File.fromUri(Uri.parse(url)),
            width: w,
            height: h,
            fit: BoxFit.cover,
            frameBuilder: (context, child, frame, sync) => sync || frame != null ? child : const SizedBox.shrink(),
            errorBuilder: (_, _, _) => Center(child: Icon(Icons.broken_image_outlined, color: p.inkSoft)),
          )
        : Image.network(
            url,
            width: w,
            height: h,
            fit: BoxFit.cover,
            // (while it comes: a spinner over the blurred preview)
            frameBuilder: (context, child, frame, sync) => sync || frame != null ? child : const Center(child: SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))),
            errorBuilder: (_, _, _) => Center(child: Icon(Icons.broken_image_outlined, color: p.inkSoft)),
          );
    if (heroTag != null && !sending) img = Hero(tag: heroTag!, flightShuttleBuilder: (_, _, _, _, _) => flightOf(url), child: img);
    return Semantics(
      image: true,
      button: onTap != null,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (blur != null)
                Image(
                  image: blur,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => ColoredBox(color: p.soft),
                )
              else
                ColoredBox(color: p.soft),
              img,
              if (tapToLoad != null)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: OcShapes.r(18)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (loading)
                          const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        else
                          const Icon(Icons.download_rounded, size: 18, color: Colors.white),
                        const SizedBox(width: 6),
                        Text(tapToLoad!, style: OcType.label.copyWith(color: Colors.white)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A voice message: play / pause, the waveform of its peaks, the length. [onPlay] null: playing isn't available.
/// While it is the one the player holds, [position] drives it: the bars it has played fill in, the time counts up, and
/// a tap or a drag on the waveform goes there ([onSeek], 0–1).
class OcVoiceView extends StatefulWidget {
  const OcVoiceView({
    super.key,
    required this.peaks,
    required this.length,
    this.mine = false,
    this.onPlay,
    this.label,
    this.playing = false,
    this.position,
    this.seconds = 0,
    this.onSeek,
    this.width = 220,
  });

  /// its width: a fixed one in a bubble, `double.infinity` where it fills the bar it is in
  final double width;

  /// this one is playing: a pause button
  final bool playing;

  final List<int> peaks;
  final String length;
  final bool mine;
  final VoidCallback? onPlay;
  final String? label;

  /// how far it has played (null: not the one in the player), and its whole length in seconds
  final Stream<Duration>? position;
  final num seconds;
  final ValueChanged<double>? onSeek;

  @override
  State<OcVoiceView> createState() => _OcVoiceViewState();
}

class _OcVoiceViewState extends State<OcVoiceView> {
  /// while a finger drags on the waveform: where it is (0–1)
  double? _scrub;

  static String _clock(num s) => '${s.round() ~/ 60}:${(s.round() % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final fg = widget.mine ? p.myText : p.ink;
    final bars = (widget.peaks.isEmpty ? List.filled(28, 30) : widget.peaks).take(32).toList();
    final total = widget.seconds <= 0 ? 1.0 : widget.seconds.toDouble();
    Widget wave(double progress) => LayoutBuilder(
      builder: (context, box) {
        double at(double dx) => (dx / box.maxWidth).clamp(0.0, 1.0);
        return GestureDetector(
          key: const Key('voice-wave'),
          behavior: HitTestBehavior.opaque,
          onTapUp: widget.onSeek == null ? null : (d) => widget.onSeek!(at(d.localPosition.dx)),
          onHorizontalDragUpdate: widget.onSeek == null ? null : (d) => setState(() => _scrub = at(d.localPosition.dx)),
          onHorizontalDragEnd: widget.onSeek == null
              ? null
              : (_) {
                  final to = _scrub;
                  setState(() => _scrub = null);
                  if (to != null) widget.onSeek!(to);
                },
          onHorizontalDragCancel: () => setState(() => _scrub = null),
          child: SizedBox(
            height: 28,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                for (var i = 0; i < bars.length; i++)
                  Expanded(
                    child: Center(
                      child: Container(
                        width: 2.5,
                        height: 4 + 22 * (bars[i].clamp(0, 100) / 100),
                        // (the bars already played are full, the rest faint)
                        decoration: BoxDecoration(
                          color: fg.withValues(alpha: i / bars.length < progress ? 1 : .55),
                          borderRadius: OcShapes.r(2),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
    Widget body(double progress, String time) => Row(
      children: [
        OcPressable(
          onTap: widget.onPlay,
          selected: widget.playing,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: widget.mine ? p.myText.withValues(alpha: .18) : p.action, shape: BoxShape.circle),
            child: Icon(widget.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: widget.mine ? fg : p.onAction),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: wave(progress)),
        const SizedBox(width: 8),
        SizedBox(
          width: 34,
          child: Text(
            time,
            textAlign: TextAlign.end,
            style: OcType.meta.copyWith(fontSize: 12, color: fg.withValues(alpha: .75), fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ),
      ],
    );
    return Semantics(
      label: widget.label,
      child: SizedBox(
        width: widget.width,
        child: widget.position == null
            ? body(0, widget.length)
            : StreamBuilder<Duration>(
                stream: widget.position,
                initialData: Duration.zero,
                builder: (context, snap) {
                  final played = ((snap.data ?? Duration.zero).inMilliseconds / 1000 / total).clamp(0.0, 1.0);
                  final shown = _scrub ?? played;
                  return body(shown, _clock(shown * total));
                },
              ),
      ),
    );
  }
}

/// A video in a bubble: its blurred first frame, a play button and the length. [onTap] null: opening isn't available.
class OcVideoView extends StatelessWidget {
  const OcVideoView({super.key, required this.thumb, required this.width, required this.height, required this.length, this.size, this.onTap, this.label, this.busy = false});

  /// it is being brought to the phone: a spinner in place of the play button
  final bool busy;

  /// `data:image/...;base64,…` (from the server)
  final String? thumb;
  final int width, height;

  /// "0:12"
  final String length;

  /// "3.4 MB"
  final String? size;
  final VoidCallback? onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final w = MediaQuery.sizeOf(context).width * .66;
    final ratio = width > 0 && height > 0 ? width / height : 16 / 9;
    final h = (w / ratio).clamp(120.0, 360.0);
    final blur = OcPhotoView.thumbImage(thumb);
    return Semantics(
      button: onTap != null,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (blur != null) Image(image: blur, fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: p.soft)) else ColoredBox(color: p.soft),
              Center(
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                  child: busy
                      ? const Padding(padding: EdgeInsets.all(14), child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 32),
                ),
              ),
              Positioned(
                left: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: OcShapes.r(10)),
                  child: Text(size == null ? length : '$length · $size', style: OcType.label.copyWith(color: Colors.white, fontFeatures: const [FontFeature.tabularFigures()])),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A document in a bubble: a file card with its type, name and size. [onTap] null: opening isn't available.
class OcDocView extends StatelessWidget {
  const OcDocView({super.key, required this.name, required this.detail, required this.mime, this.mine = false, this.onTap, this.label, this.busy = false});

  /// it is being brought to the phone: a spinner in place of its icon
  final bool busy;

  final String name;

  /// "PDF · 1.2 MB"
  final String detail;
  final String mime;
  final bool mine;
  final VoidCallback? onTap;
  final String? label;

  static IconData iconOf(String mime) => mime.contains('pdf')
      ? Icons.picture_as_pdf_outlined
      : mime.contains('sheet') || mime.contains('excel') || mime.contains('csv')
      ? Icons.table_chart_outlined
      : mime.contains('presentation') || mime.contains('powerpoint')
      ? Icons.slideshow_outlined
      : Icons.description_outlined;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final fg = mine ? p.myText : p.ink;
    return Semantics(
      button: onTap != null,
      label: label,
      child: OcPressable(
        onTap: onTap,
        scale: .98,
        child: Container(
          width: 240,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: fg.withValues(alpha: .08), borderRadius: OcShapes.r(14)),
          child: Row(
            children: [
              busy ? SizedBox.square(dimension: 30, child: Padding(padding: const EdgeInsets.all(4), child: CircularProgressIndicator(strokeWidth: 2, color: mine ? fg : p.action))) : Icon(iconOf(mime), size: 30, color: mine ? fg : p.action),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: fg)),
                    const SizedBox(height: 2),
                    Text(detail, style: OcType.meta.copyWith(color: fg.withValues(alpha: .7))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A call between the two people of a private chat, as a line in it: "Voice call · 3:12", "Missed video call ·
/// Tap to call back". [out]: I called (arrow up and away), else they did (arrow in); [missed]: in red. Tap: call back.
class OcCallLine extends StatelessWidget {
  const OcCallLine({super.key, required this.title, required this.detail, required this.video, required this.out, this.missed = false, this.mine = false, this.onTap, this.label});

  final String title, detail;
  final bool video, out, missed, mine;
  final VoidCallback? onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final fg = mine ? p.myText : p.ink;
    final accent = missed ? p.bad : (mine ? fg : p.action);
    final arrow = missed ? (video ? Icons.missed_video_call_rounded : Icons.call_missed_rounded) : (out ? Icons.call_made_rounded : Icons.call_received_rounded);
    return Semantics(
      button: onTap != null,
      label: label ?? '$title, $detail',
      excludeSemantics: true,
      child: OcPressable(
        onTap: onTap,
        scale: .98,
        child: Container(
          width: 220,
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 2),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: accent.withValues(alpha: mine ? .16 : .12), shape: BoxShape.circle),
              child: Icon(video ? Icons.videocam_rounded : Icons.call_rounded, size: 22, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: missed ? p.bad : fg)),
                const SizedBox(height: 2),
                Row(children: [
                  Icon(arrow, size: 14, color: missed ? p.bad : fg.withValues(alpha: .7)),
                  const SizedBox(width: 4),
                  Flexible(child: Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: fg.withValues(alpha: .7), fontFeatures: const [FontFeature.tabularFigures()]))),
                ]),
              ]),
            ),
          ]),
        ),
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: p.inkSoft),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: OcType.meta.copyWith(color: p.inkSoft),
          ),
        ],
      ),
    );
  }
}
