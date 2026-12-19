import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../../common/theme/oc_theme.dart';

/// How an [OcEmoji] moves.
enum OcEmojiPlay {
  /// its first frame, still
  still,

  /// once through, then still
  once,

  /// a few times through (the reaction menu): it settles by itself, so a screen never keeps moving for ever
  loop,
}

/// A reaction emoji, animated (Google's Noto Animated Emoji, CC BY 4.0, in `assets/emoji/<key>.json`).
/// A key without an animation, a picture still loading, or motion turned down: the plain [emoji] in its place.
/// [OcEmojiPlay.once] plays when [shot] is above 0 and again each time it changes (a reaction that arrives or bounces).
class OcEmoji extends StatefulWidget {
  const OcEmoji({super.key, required this.reaction, required this.emoji, required this.size, this.play = OcEmojiPlay.still, this.shot = 0});

  /// the reaction key ('love', 'fire'…)
  final String reaction;
  final String emoji;
  final double size;
  final OcEmojiPlay play;
  final int shot;

  /// the reactions that have an animation
  static const animated = {'love', 'like', 'laugh', 'wow', 'sad', 'pray', 'fire', 'clap'};

  /// how many times [OcEmojiPlay.loop] goes through
  static const loops = 3;

  @override
  State<OcEmoji> createState() => _OcEmojiState();
}

class _OcEmojiState extends State<OcEmoji> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this);
  int _left = 0;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && _left > 1) {
        _left--;
        _c.forward(from: 0);
      }
    });
  }

  void _start() {
    if (!mounted || _c.duration == null || context.reduceMotion) return;
    _left = switch (widget.play) {
      OcEmojiPlay.still => 0,
      OcEmojiPlay.once => 1,
      OcEmojiPlay.loop => OcEmoji.loops,
    };
    if (_left > 0) _c.forward(from: 0);
  }

  @override
  void didUpdateWidget(OcEmoji old) {
    super.didUpdateWidget(old);
    if (widget.shot != old.shot || widget.reaction != old.reaction) _start();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plain = SizedBox.square(
      dimension: widget.size,
      child: Center(child: Text(widget.emoji, style: TextStyle(fontSize: widget.size * .82, height: 1))),
    );
    if (!OcEmoji.animated.contains(widget.reaction)) return plain;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: Lottie.asset(
          'assets/emoji/${widget.reaction}.json',
          controller: _c,
          width: widget.size,
          height: widget.size,
          // (the emoji itself until the animation is ready: never an empty spot)
          frameBuilder: (context, child, composition) => composition == null ? plain : child,
          errorBuilder: (context, error, stack) => plain,
          onLoaded: (c) {
            _c.duration = c.duration;
            // (a chip just shown with old reactions stays still; it plays when given a shot, or in a loop)
            if (widget.play == OcEmojiPlay.loop || widget.shot > 0) _start();
          },
        ),
      ),
    );
  }
}
