import 'dart:math';

import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';

/// The message box ([bar]) and the tray that opens under it, in the place of the keyboard (emoji, GIFs, stickers).
///
/// The message box stands still while one takes the other's place: the tray sits behind the keyboard and shows as it
/// goes down; the other way round it stays until the keyboard has come up over it. With no keyboard the tray slides up
/// and down. Something is typed in the tray itself ([over]): it moves up on top of the keyboard.
class OcTrayHost extends StatefulWidget {
  const OcTrayHost({super.key, required this.bar, required this.tray, required this.height, required this.keyboard, required this.edge, this.over, this.hideBar = false, this.typing = false});

  final Widget bar;

  /// null: closed
  final Widget? tray;

  /// how high the open tray is, down to the bottom of the screen
  final double height;

  /// how high the keyboard is now, and the phone's own edge at the bottom (the home bar)
  final double keyboard, edge;

  /// how high it is on top of the keyboard, while something is typed in it (null: nothing is)
  final double? over;

  /// the message box makes room (little is left over the keyboard)
  final bool hideBar;

  /// the message box has the keyboard's attention: closing the tray brings the keyboard up
  final bool typing;

  @override
  State<OcTrayHost> createState() => _OcTrayHostState();
}

class _OcTrayHostState extends State<OcTrayHost> with TickerProviderStateMixin {
  late final _open = AnimationController(vsync: this, value: widget.tray == null ? 0 : 1);
  late final _over = AnimationController(vsync: this, value: widget.over == null ? 0 : 1);

  /// the keyboard was asked for: how long the tray waits for it (a phone with a real keyboard shows none)
  late final _wait = AnimationController(vsync: this, duration: const Duration(milliseconds: 500))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && widget.tray == null) _to(_open, 0);
    });

  /// what was last in it (it is still seen while it goes)
  late Widget? _tray = widget.tray;
  late double _overHeight = widget.over ?? 0;

  /// the tray's height; it stays what it was while the tray waits for the keyboard (which is measured as it comes up)
  late double _height = widget.height;

  void _to(AnimationController c, double v) => context.reduceMotion ? c.value = v : c.animateTo(v, duration: OcMotion.pop, curve: OcMotion.curve);

  @override
  void didUpdateWidget(OcTrayHost old) {
    super.didUpdateWidget(old);
    _tray = widget.tray ?? _tray;
    _overHeight = widget.over ?? _overHeight;
    final opened = widget.tray != null && old.tray == null, closed = widget.tray == null && old.tray != null;
    if (opened) {
      _wait.stop();
      // (what the keyboard covers counts as open: it is only uncovered)
      _height = widget.height;
      _open.value = max(_open.value, min(1, max(old.keyboard, widget.keyboard) / _height));
      if (_open.value < 1) _to(_open, 1);
    } else if (closed) {
      widget.typing ? _wait.forward(from: 0) : _to(_open, 0);
    } else if (_wait.isAnimating && widget.tray == null && widget.keyboard >= _height) {
      _wait.stop();
      _open.value = 0;
    }
    if (!_wait.isAnimating) _height = widget.height;
    if ((widget.over == null) != (old.over == null)) _to(_over, widget.over == null ? 0 : 1);
  }

  @override
  void dispose() {
    _open.dispose();
    _over.dispose();
    _wait.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return AnimatedBuilder(
      animation: Listenable.merge([_open, _over]),
      builder: (context, _) {
        final behind = max(0.0, _open.value * _height - widget.keyboard);
        final shown = behind + (_open.value * _overHeight - behind) * _over.value;
        final gone = _open.value == 0 && widget.tray == null;
        if (gone) _tray = null;
        final bar = widget.hideBar ? 1 - _over.value : 1.0;
        return Column(mainAxisSize: MainAxisSize.min, children: [
          if (bar > 0)
            ClipRect(
              clipper: const _Below(),
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: bar,
                child: MediaQuery(
                  // (the phone's edge counts once: under the lowest thing on the screen)
                  data: media.copyWith(padding: media.padding.copyWith(bottom: max(0, widget.edge - widget.keyboard - shown))),
                  child: widget.bar,
                ),
              ),
            ),
          if (_tray case final tray?)
            SizedBox(
              height: shown,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  minHeight: widget.over ?? _height,
                  maxHeight: widget.over ?? _height,
                  child: IgnorePointer(ignoring: widget.tray == null, child: tray),
                ),
              ),
            ),
        ]);
      },
    );
  }
}

/// cuts only what hangs out below (the shadow over the message box stays)
class _Below extends CustomClipper<Rect> {
  const _Below();
  @override
  Rect getClip(Size size) => Rect.fromLTRB(-100, -100, size.width + 100, size.height);
  @override
  bool shouldReclip(_Below old) => false;
}
