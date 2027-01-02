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
import 'oc_edit_motion.dart';
import 'oc_moving.dart';
import 'oc_quick_tap.dart';
import 'oc_skeleton.dart';
import 'oc_wallpaper.dart';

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
          kind: OcSurfaceKind.sheet,
          radius: 13,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Text(text, style: OcType.tiny.copyWith(color: context.oc.inkSoft)),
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
      style: OcType.tiny.copyWith(color: p.inkSoft),
    );
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: OcSpace.xs, horizontal: OcSpace.xxl),
        child: OcSurface(
          kind: OcSurfaceKind.sheet,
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
            child: OcOnWall.plate(context, Text(text, style: OcType.label.copyWith(color: p.action))),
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
      _ => Icon(Icons.sports_soccer_rounded, size: 22, color: goal ? p.onAction : p.inkSoft),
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
                SizedBox.square(dimension: 30, child: Center(child: icon)),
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
                    style: OcType.small.copyWith(fontWeight: FontWeight.w700, color: fg),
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
              kind: OcSurfaceKind.sheet,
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
              child: OcOnWall.plate(context, Text(
                widget.text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: OcType.meta.copyWith(color: p.action),
              )),
            ),
          ],
        ),
      ),
    );
  }
}

/// The message being answered, inside a bubble and over the message box: a stripe, the name, a small icon and its text,
/// and its picture at the edge. Tap: jump to it.
class OcReplyQuote extends StatelessWidget {
  const OcReplyQuote({super.key, required this.name, required this.text, this.mine = false, this.icon, this.image, this.thumb, this.onTap});

  final String name;
  final String text;

  /// inside my bubble: my colours
  final bool mine;

  /// what it was: photo, voice message, video, document, link…
  final IconData? icon;

  /// its picture, when this phone has it; [thumb] (a small `data:` copy) until it shows, or in its place
  final ImageProvider? image;
  final String? thumb;
  final VoidCallback? onTap;

  static const _pic = 58.0;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final ink = mine ? p.myText : p.ink, accent = mine ? p.myText : p.action;
    final small = OcPhotoView.thumbImage(thumb);
    final hasPic = image != null || small != null;
    final box = ClipRRect(
      borderRadius: OcShapes.r(12),
      child: ColoredBox(
        color: ink.withValues(alpha: .07),
        child: Stack(
          children: [
            Container(
              constraints: BoxConstraints(minHeight: hasPic ? _pic : 0),
              padding: EdgeInsets.fromLTRB(14, 7, hasPic ? _pic + 10 : 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: accent)),
                  const SizedBox(height: 1),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[Icon(icon, size: 16, color: ink.withValues(alpha: .75)), const SizedBox(width: 4)],
                      Flexible(
                        child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: ink.withValues(alpha: .8))),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(left: 0, top: 0, bottom: 0, width: 4, child: ColoredBox(color: accent)),
            if (hasPic) Positioned(right: 0, top: 0, bottom: 0, width: _pic, child: _picture(small)),
          ],
        ),
      ),
    );
    // (without a tap it is plain text, not a switched-off button: no fading)
    return onTap == null ? box : OcPressable(onTap: onTap, scale: .98, child: box);
  }

  Widget _picture(ImageProvider? small) {
    final low = small == null
        ? const SizedBox.shrink()
        : Image(image: small, fit: BoxFit.cover, gaplessPlayback: true, excludeFromSemantics: true, errorBuilder: (_, _, _) => const SizedBox.shrink());
    if (image == null) return KeyedSubtree(key: const Key('quote-picture'), child: low);
    return Image(
      key: const Key('quote-picture'),
      image: image!,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      frameBuilder: (_, child, frame, sync) => sync || frame != null ? child : low,
      errorBuilder: (_, _, _) => low,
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
/// A reaction that comes in while the message is on screen pops in; a count that changes gives its chip a bounce.
class OcReactions extends StatefulWidget {
  const OcReactions({super.key, required this.items, this.onTap, this.labelOf, this.othersLabel});

  /// how many kinds are shown before "+5" (a tap shows them all)
  static const most = 8;

  final List<OcReaction> items;
  final ValueChanged<String>? onTap;

  /// what a screen reader says for one ("3 fire reactions, including yours")
  final String Function(OcReaction)? labelOf;

  /// "5 other reactions"
  final String Function(int n)? othersLabel;

  @override
  State<OcReactions> createState() => _OcReactionsState();
}

class _OcReactionsState extends State<OcReactions> {
  // (the ones there when the message was first shown don't pop: scrolling back to it is not news)
  late final Set<String> _seen = {for (final r in widget.items) r.key};
  // (each time a chip is new or changes, its emoji plays once)
  final _shots = <String, int>{};
  bool _all = false;

  /// the ones shown: in their order, those most used when there are many, and mine always
  List<OcReaction> get _shown {
    final all = widget.items;
    if (_all || all.length <= OcReactions.most) return all;
    int rank(OcReaction r) => r.mine ? 1 << 30 : r.count;
    final best = ([...all]..sort((a, b) => rank(b).compareTo(rank(a)))).take(OcReactions.most - 1).toSet();
    return [for (final r in all) if (best.contains(r)) r];
  }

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
    final p = context.oc, still = context.reduceMotion, shown = _shown, rest = widget.items.length - shown.length;
    final out = Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final r in shown)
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
                        Text('${r.count}', style: OcType.label.copyWith(color: r.mine ? p.action : p.ink)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (rest > 0)
          OcPressable(
            key: const Key('reactions-more'),
            onTap: () => setState(() => _all = true),
            label: widget.othersLabel?.call(rest),
            child: Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(color: p.card, borderRadius: OcShapes.r(14), border: Border.all(color: p.line)),
              child: ExcludeSemantics(child: Row(mainAxisSize: MainAxisSize.min, children: [Text('+$rest', style: OcType.label.copyWith(color: p.ink))])),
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
  late final _c = AnimationController(vsync: this, duration: OcMotion.zoom, value: widget.pop ? 0 : 1);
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
      final s = _fromZero ? OcMotion.springy.transform(t) : 1 + .28 * math.sin(math.pi * t);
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
        final grow = OcMotion.springy.transform((t / .4).clamp(0.0, 1.0));
        final fade = t < .6 ? 1.0 : 1 - (t - .6) / .4;
        return Opacity(
          opacity: fade.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, -28 * Curves.easeOut.transform(t)),
            child: Transform.rotate(
              angle: .08 * math.sin(math.pi * 2 * t) * (1 - t),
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
/// A photo of a message, small, filling its box (the media of a person): its tiny preview, and over it the photo itself as soon
/// as it is there. [url]: its address, or one that can't be shown yet (`sealed:`).
class OcSmallPhoto extends StatelessWidget {
  const OcSmallPhoto({super.key, this.url, this.thumb, this.pixels = 320, this.bare = false});
  final String? url, thumb;

  /// read no wider than this
  final int pixels;

  /// no picture sign when there is nothing to show
  final bool bare;

  static ImageProvider of(String url, int pixels) => ResizeImage(OcMediaSource.image(url), width: pixels);

  @override
  Widget build(BuildContext context) {
    final p = context.oc, blur = OcPhotoView.thumbImage(thumb), u = url;
    final there = u != null && (u.startsWith('file:') || u.startsWith('http'));
    return Stack(fit: StackFit.expand, children: [
      if (blur != null) Image(image: blur, fit: BoxFit.cover, gaplessPlayback: true) else ColoredBox(color: p.soft, child: there || bare ? null : Icon(Icons.photo_outlined, color: p.inkSoft)),
      if (there)
        Image(
          image: of(u, pixels),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          frameBuilder: (context, child, frame, sync) => sync ? child : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: context.motion(OcMotion.swap), child: child),
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
    ]);
  }
}

/// it can't be seen.
class OcPhotoView extends StatelessWidget {
  const OcPhotoView({
    super.key,
    required this.url,
    this.thumb,
    this.sharp = false,
    required this.width,
    required this.height,
    this.onTap,
    this.label,
    this.tapToLoad,
    this.moving,
  });

  /// J11: not loaded yet: "1.2 MB" (or "Tap to load") on the blurred preview, and an arrow
  final String? tapToLoad;

  /// its file is on its way (mine going, or one coming)
  final OcMoving? moving;

  final String url;

  /// `data:image/...;base64,…` (from the server)
  final String? thumb;

  /// [thumb] is the photo itself (mine, as I sent it): nothing to wait for
  final bool sharp;
  final int width, height;
  final VoidCallback? onTap;
  final String? label;

  /// the last pictures read from messages: the same one again is the same image, not decoded at each redraw
  static final _read = <String, MemoryImage>{};

  static ImageProvider? thumbImage(String? thumb) {
    if (thumb == null) return null;
    final had = _read.remove(thumb);
    if (had != null) return _read[thumb] = had;   // (used last: dropped last)
    final i = thumb.indexOf('base64,');
    if (i < 0) return null;
    try {
      final made = MemoryImage(base64Decode(thumb.substring(i + 7)));
      if (_read.length >= 60) _read.remove(_read.keys.first);
      return _read[thumb] = made;
    } catch (_) {
      return null;
    }
  }

  /// how big a photo or a video is in a bubble
  static Size sizeOf(BuildContext context, int width, int height, {double unknown = 4 / 3}) {
    final w = MediaQuery.sizeOf(context).width * .66, ratio = width > 0 && height > 0 ? width / height : unknown;
    return Size(w, (w / ratio).clamp(120.0, 360.0));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final size = sizeOf(context, width, height);
    final blur = thumbImage(thumb);
    // (a photo still on its way has no address yet: its thumb is the phone's own copy, shown sharp)
    final isFile = url.startsWith('file:');
    final here = tapToLoad == null && (isFile || url.startsWith('http'));
    // it comes in softly over the preview; until then a ring says how much of it is there
    Widget soft(BuildContext context, Widget child, int? frame, bool sync) => sync ? child : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: context.motion(OcMotion.swap), child: child);
    Widget broken(BuildContext context, Object _, StackTrace? _) => blur != null ? const SizedBox.shrink() : Center(child: Icon(Icons.broken_image_outlined, color: p.inkSoft));
    final Widget? img = !here
        ? null
        : isFile
        ? Image.file(File.fromUri(Uri.parse(url)), fit: BoxFit.cover, gaplessPlayback: true, frameBuilder: soft, errorBuilder: broken)
        : Image.network(
            url,
            headers: OcMediaSource.headers(url),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            frameBuilder: soft,
            loadingBuilder: (context, child, now) => now == null || sharp
                ? child
                : Stack(fit: StackFit.expand, children: [child, Center(child: OcRing(part: now.expectedTotalBytes == null ? null : now.cumulativeBytesLoaded / now.expectedTotalBytes!))]),
            errorBuilder: broken,
          );
    return Semantics(
      image: true,
      button: onTap != null,
      label: label,
      child: OcQuickTap(
        onTap: onTap,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (blur != null)
                Image(image: blur, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => ColoredBox(color: p.soft))
              else
                ColoredBox(color: p.soft),
              ?img,
              Center(child: OcMovingMark(moving: moving, idle: tapToLoad == null ? null : const OcRing.still(child: Icon(Icons.arrow_downward_rounded, size: 26, color: Colors.white)))),
              OcMediaPill(moving: moving, idle: tapToLoad),
            ],
          ),
        ),
      ),
    );
  }
}

/// The words in the corner of a photo or a video: its length and size, or how far its file is. Nothing to say: nothing there.
class OcMediaPill extends StatelessWidget {
  const OcMediaPill({super.key, this.moving, this.idle});
  final OcMoving? moving;
  final String? idle;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.bottomStart,
        child: ValueListenableBuilder(
          valueListenable: moving?.on ?? OcMoving.never,
          builder: (context, now, _) => OcSwap.grow(
            resize: false,
            child: idle == null && now == null && !(moving?.waiting ?? false)
                ? null
                : Container(
                    margin: const EdgeInsets.all(8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: OcShapes.r(10)),
                    // (always one line: a second one would lie over the ring of a low photo)
                    child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: OcMovingText(moving: moving, idle: idle, style: OcType.label.copyWith(color: Colors.white))),
                  ),
          ),
        ),
      );
}

/// A voice message with what it says under it, once the phone wrote it down ([text]), or why it couldn't ([problem]). The
/// words unfold and fold with the bubble.
class OcVoiceWords extends StatelessWidget {
  const OcVoiceWords({super.key, required this.voice, this.text, this.problem, this.mine = false});

  /// the message and its words fill the bubble, as the other cards do: the same width with and without the words
  static const width = double.infinity;

  final Widget voice;
  final String? text, problem;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final p = context.oc, look = context.ocLook, words = text ?? problem;
    final style = text != null
        ? look.message(OcType.message.copyWith(color: mine ? p.myText : p.ink))
        : OcType.meta.copyWith(color: mine ? p.myText.withValues(alpha: .8) : p.inkSoft);
    return SizedBox(width: width, child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      voice,
      OcSwap(
        from: const Offset(0, -.15),
        child: words == null
            ? null
            : Padding(
                key: ValueKey(words),
                padding: const EdgeInsets.fromLTRB(2, 6, 2, 0),
                child: SizedBox(width: width, child: Semantics(liveRegion: true, child: Text(words, style: style))),
              ),
      ),
    ]));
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
    this.speed,
    this.speedLabel,
    this.onSpeed,
    this.moving,
    this.playLabel,
    this.pauseLabel,
  });

  /// its file is on its way: a ring in place of the play button
  final OcMoving? moving;

  /// "1.5×": how fast it plays, a button to change it (only on the one in the player: null elsewhere)
  final String? speed;
  final String? speedLabel;
  final VoidCallback? onSpeed;

  /// the button, for a screen reader
  final String? playLabel, pauseLabel;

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
        OcMovingMark(
          moving: widget.moving,
          size: 38,
          color: widget.mine ? fg : p.onAction,
          back: widget.mine ? p.myText.withValues(alpha: .18) : p.action,
          idle: OcPressable(
            onTap: widget.onPlay,
            label: widget.playing ? widget.pauseLabel : widget.playLabel,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: widget.mine ? p.myText.withValues(alpha: .18) : p.action, shape: BoxShape.circle),
              child: Icon(widget.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: widget.mine ? fg : p.onAction),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: wave(progress)),
        if (widget.speed != null) ...[
          const SizedBox(width: 6),
          OcPressable(
            key: const Key('voice-speed'),
            onTap: widget.onSpeed,
            label: widget.speedLabel,
            child: SizedBox(
              height: 38,
              child: Center(
                widthFactor: 1,
                child: Container(
                  width: 42,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: fg.withValues(alpha: .14), borderRadius: OcShapes.r(12)),
                  child: ExcludeSemantics(child: Text(widget.speed!, maxLines: 1, style: OcType.label.copyWith(color: fg))),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(width: 8),
        SizedBox(
          // (as wide as the phone's text size makes it: never on two lines)
          width: MediaQuery.textScalerOf(context).scale(34),
          child: Text(
            time,
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.end,
            style: OcType.tiny.copyWith(color: fg.withValues(alpha: .75), fontFeatures: const [FontFeature.tabularFigures()]),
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

/// The preview of a link: the page's picture, title, a line of text and the site. Everything is inside the message (the
/// sender's side had it fetched once): this phone loads nothing. A wide picture takes the whole width of the bubble,
/// a small one sits at the start. [compact]: over the message box, while writing.
class OcLinkCard extends StatelessWidget {
  const OcLinkCard({super.key, required this.title, this.text, this.site, this.image, this.width, this.height, this.mine = false, this.compact = false, this.loading = false, this.onTap});

  final String title;
  final String? text;

  /// its page is being fetched: a shimmer where its picture comes
  final bool loading;

  /// "bbc.com"
  final String? site;

  /// `data:image/webp;base64,…`, and its size in pixels
  final String? image;
  final int? width, height;
  final bool mine, compact;
  final VoidCallback? onTap;

  /// wide enough to be shown across the bubble
  static bool isWide(int? w, int? h) => w != null && h != null && h > 0 && w >= 300 && w / h >= 1.2;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final ink = mine ? p.myText : p.ink, soft = mine ? p.myMeta : p.inkSoft;
    final pic = OcPhotoView.thumbImage(image);
    final wide = !compact && pic != null && isWide(width, height);
    final side = compact ? 72.0 : 84.0;
    Widget? picture = pic == null
        ? null
        : Image(key: const Key('link-picture'), image: pic, fit: BoxFit.cover, gaplessPlayback: true, excludeFromSemantics: true, errorBuilder: (_, _, _) => const SizedBox.shrink());
    // (no picture: over the message box, the link sign says what this is)
    if (loading) {
      picture = OcSkeleton(label: title, child: const OcSkeletonBox(height: double.infinity, radius: 0));
    } else if (picture == null && compact) {
      picture = Center(child: Icon(Icons.link_rounded, size: 26, color: soft));
    }
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, maxLines: compact ? 1 : 2, overflow: TextOverflow.ellipsis, style: OcType.small.copyWith(fontWeight: FontWeight.w700, height: 1.2, color: ink)),
        if (text?.isNotEmpty ?? false)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(text!, maxLines: compact || !wide && picture != null ? 1 : 2, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(height: 1.25, color: soft)),
          ),
        if (site?.isNotEmpty ?? false)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(site!, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.tiny.copyWith(height: 1.25, color: soft)),
          ),
      ],
    );
    final Widget inside;
    if (wide) {
      inside = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // (its shape is known before it is drawn: nothing jumps)
          AspectRatio(aspectRatio: (width! / height!).clamp(1.2, 2.2), child: picture),
          Padding(padding: const EdgeInsets.fromLTRB(12, 9, 12, 10), child: words),
        ],
      );
    } else {
      inside = Stack(
        children: [
          Container(
            constraints: BoxConstraints(minHeight: picture == null ? 0 : side),
            padding: EdgeInsets.fromLTRB(picture == null ? 12 : side + 11, 8, 12, 9),
            child: words,
          ),
          if (picture != null) Positioned(left: 0, top: 0, bottom: 0, width: side, child: picture),
        ],
      );
    }
    final card = ClipRRect(borderRadius: OcShapes.r(compact ? 12 : 14), child: ColoredBox(color: ink.withValues(alpha: .07), child: inside));
    return onTap == null ? card : OcPressable(key: const Key('link-card'), onTap: onTap, scale: 1, child: card);
  }
}

/// A video in a bubble: its blurred first frame, a play button and the length. [onTap] null: opening isn't available.
class OcVideoView extends StatelessWidget {
  /// how wide its sharp picture is read
  static const pixels = 720;

  const OcVideoView({super.key, this.frame, required this.thumb, required this.width, required this.height, required this.length, this.size, this.onTap, this.label, this.moving});

  /// its file is on its way (mine going, or it is being brought to the phone)
  final OcMoving? moving;

  /// a sharp picture of it (a file), when it is on the phone
  final String? frame;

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
    final box = OcPhotoView.sizeOf(context, width, height, unknown: 16 / 9);
    return Semantics(
      button: onTap != null,
      label: label,
      child: OcQuickTap(
        onTap: onTap,
        child: SizedBox(
          width: box.width,
          height: box.height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              OcSmallPhoto(url: frame, thumb: thumb, pixels: pixels, bare: true),
              Center(child: OcMovingMark(moving: moving, idle: const OcRing.still(child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 32)))),
              OcMediaPill(moving: moving, idle: size == null ? length : '$length · $size'),
            ],
          ),
        ),
      ),
    );
  }
}

/// A document in a bubble: a file card with its type, name and size. [onTap] null: opening isn't available.
class OcDocView extends StatelessWidget {
  const OcDocView({super.key, required this.name, required this.detail, required this.mime, this.mine = false, this.onTap, this.label, this.moving});

  /// its file is on its way: a ring in place of its icon, and how far it is
  final OcMoving? moving;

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
    final card = Container(
          width: 240,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: fg.withValues(alpha: .08), borderRadius: OcShapes.r(14)),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 38,
                child: OcMovingMark(moving: moving, size: 38, color: mine ? fg : p.action, back: fg.withValues(alpha: .08), idle: Center(child: Icon(iconOf(mime), size: 30, color: mine ? fg : p.action))),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: fg)),
                    const SizedBox(height: 2),
                    OcMovingText(moving: moving, idle: detail, style: OcType.meta.copyWith(color: fg.withValues(alpha: .7))),
                  ],
                ),
              ),
            ],
          ),
        );
    return Semantics(
      button: onTap != null,
      label: label,
      // (still going: it can't be opened yet, and that is no reason to look switched off)
      child: onTap == null ? card : OcPressable(onTap: onTap, scale: .98, child: card),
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
            SizedBox.square(dimension: 40, child: Icon(video ? Icons.videocam_outlined : Icons.call_outlined, size: 26, color: accent)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: missed ? p.bad : fg)),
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

/// A view-once photo in its bubble: never the picture, only what can be done with it ("View photo") or what became of
/// it ("Opened"). [ready]: it can be opened, once; [done]: opened or too late.
class OcOnceLine extends StatelessWidget {
  const OcOnceLine({super.key, required this.text, this.ready = false, this.done = false, this.mine = false, this.onTap, this.moving});

  /// its file is on its way: a ring in place of the 1, and how far it is
  final OcMoving? moving;
  final String text;
  final bool ready, done, mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final fg = mine ? p.myText : p.ink, soft = mine ? p.myText.withValues(alpha: .7) : p.inkSoft;
    return Semantics(
      button: onTap != null,
      label: text,
      excludeSemantics: moving == null,   // (its ring can be stopped)
      child: OcQuickTap(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 150, minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              OcMovingMark(moving: moving, size: 34, color: soft, back: fg.withValues(alpha: .08), idle: Icon(done ? Icons.radio_button_unchecked_rounded : Icons.looks_one_outlined, size: 26, color: ready ? p.action : soft)),
              const SizedBox(width: 10),
              Flexible(child: OcMovingText(moving: moving, idle: text, style: OcType.body.copyWith(fontWeight: ready ? FontWeight.w700 : FontWeight.w500, color: ready ? fg : soft))),
            ]),
          ),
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
