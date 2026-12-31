import 'package:flutter/widgets.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';

// The motion of the photo editors (the owner asked for it by name: "motion or transition in everything like
// WhatsApp"). Two rules for all of it: nothing moves when the phone asks for less motion, and [still] puts everything
// in its last place at once, because the picture on screen is the one that is saved.

/// A place whose content comes and goes (a row of colours, the sticker tray, a button): the new one slides or grows in,
/// the old one leaves, and the room it takes opens and closes smoothly. No [child]: the place is empty. Give each
/// content its own key.
class OcSwap extends StatelessWidget {
  /// slides in from [from] (a part of its own size)
  const OcSwap({super.key, this.child, this.from = const Offset(0, .35), this.resize = true, this.expand = false}) : _grow = false;

  /// grows in from the middle (buttons and icons)
  const OcSwap.grow({super.key, this.child, this.resize = true})
      : _grow = true,
        expand = false,
        from = Offset.zero;

  final Widget? child;
  final Offset from;

  /// the room it takes changes smoothly too (off for things laid over the picture)
  final bool resize;

  /// it fills the whole place (something laid all over the picture)
  final bool expand;
  final bool _grow;

  @override
  Widget build(BuildContext context) {
    final time = context.motion(expand ? OcMotion.colour : OcMotion.pop);
    final switcher = AnimatedSwitcher(
      duration: time,
      // the old one is almost gone before the new one shows: never two rows of buttons through each other
      reverseDuration: context.motion(expand ? OcMotion.swap : OcMotion.leave),
      switchInCurve: expand ? Curves.easeInOut : const Interval(.25, 1, curve: OcMotion.curve),   // (all over the picture: nothing leaves before it)
      switchOutCurve: expand ? Curves.easeInOut : Curves.easeIn,
      transitionBuilder: (child, t) => AnimatedBuilder(
        animation: t,
        // (what is leaving can't be tapped any more)
        builder: (_, inner) => IgnorePointer(ignoring: t.status == AnimationStatus.reverse, child: inner),
        child: FadeTransition(
          opacity: t,
          child: _grow ? ScaleTransition(scale: Tween(begin: .5, end: 1.0).animate(t), child: child) : SlideTransition(position: Tween(begin: from, end: Offset.zero).animate(t), child: child),
        ),
      ),
      layoutBuilder: (now, before) => Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          for (final b in before)
            if (_grow) Positioned(child: b) else Positioned(left: 0, right: 0, top: 0, bottom: expand ? 0 : null, child: b),
          ?now,
        ],
      ),
      child: child ?? (_grow || !resize ? const SizedBox.shrink(key: ValueKey('empty')) : const SizedBox(key: ValueKey('empty'), width: double.infinity)),
    );
    if (!resize || time == Duration.zero) return switcher;
    return AnimatedSize(duration: time, curve: OcMotion.curve, alignment: Alignment.topCenter, child: switcher);
  }
}

/// Something put on a photo: it pops into its place, and shrinks away when it is [leaving] (then [onGone]).
class OcPlop extends StatefulWidget {
  const OcPlop({super.key, required this.child, this.leaving = false, this.still = false, this.onGone});

  final Widget child;
  final bool leaving;
  final bool still;
  final VoidCallback? onGone;

  @override
  State<OcPlop> createState() => _OcPlopState();
}

class _OcPlopState extends State<OcPlop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: OcMotion.pop, reverseDuration: OcMotion.swap);
  late final _scale = Tween(begin: .5, end: 1.0).animate(CurvedAnimation(parent: _c, curve: OcMotion.springy, reverseCurve: Curves.easeIn));
  late final _fade = CurvedAnimation(parent: _c, curve: const Interval(0, .5));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    widget.still || context.reduceMotion ? _c.value = 1 : _c.forward();
  }

  @override
  void didUpdateWidget(OcPlop old) {
    super.didUpdateWidget(old);
    if (widget.leaving && !old.leaving) {
      _c.reverse().then((_) {
        if (mounted) widget.onGone?.call();
      });
    } else if (widget.still && !widget.leaving) {
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        ignoring: widget.leaving,
        child: FadeTransition(opacity: _fade, child: ScaleTransition(scale: _scale, child: widget.child)),
      );
}
