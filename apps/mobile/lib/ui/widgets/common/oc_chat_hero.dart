import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_type.dart';

/// The picture of the start page: a small chat that plays by itself (a question, a reply, a voice note, a "see you", then
/// "3 joined the group"), about 12 seconds, then starts again. Drawn, no image files. With "reduce motion" it stands still, complete.
class OcChatHero extends StatefulWidget {
  const OcChatHero({super.key, required this.question, required this.reply, required this.last, required this.joined, required this.secure});

  final String question, reply, last, joined, secure;

  @override
  State<OcChatHero> createState() => _OcChatHeroState();
}

class _OcChatHeroState extends State<OcChatHero> with SingleTickerProviderStateMixin {
  static const _loop = Duration(seconds: 12);
  late final AnimationController _c = AnimationController(vsync: this, duration: _loop);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _c.value = .8;
    } else {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// 0 → 1 as the piece arrives at `start` (share of the loop), back to 0 when the chat clears
  double _vis(double t, double start) {
    final into = Curves.easeOutCubic.transform(((t - start) / .06).clamp(0.0, 1.0));
    final out = ((t - .88) / .06).clamp(0.0, 1.0);
    return into * (1 - out);
  }

  Widget _in(double v, Widget child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child));

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    Widget avatar(String letter, Color bg) => Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Text(letter, style: OcType.label.copyWith(color: p.ink)),
        );
    Widget theirs(Widget child, String letter, Color bg) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          avatar(letter, bg),
          const SizedBox(width: 8),
          Flexible(child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), decoration: BoxDecoration(color: p.soft, borderRadius: const BorderRadius.only(topLeft: Radius.circular(18), topRight: Radius.circular(18), bottomRight: Radius.circular(18), bottomLeft: Radius.circular(6))), child: child)),
        ]);
    Widget mine(Widget child) => Align(
          alignment: Alignment.centerRight,
          child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), decoration: BoxDecoration(color: p.action, borderRadius: const BorderRadius.only(topLeft: Radius.circular(18), topRight: Radius.circular(18), bottomLeft: Radius.circular(18), bottomRight: Radius.circular(6))), child: child),
        );
    final body = OcType.small.copyWith(height: 1.25);
    // (a drawing of a chat, not text to read: the phone's text size doesn't change it)
    return ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(child: SizedBox(
        // (a small phone: less of the empty room under the last message, so the words below stay in sight)
        height: (MediaQuery.sizeOf(context).height * .44).clamp(272, 345),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final secs = t * _loop.inMilliseconds / 1000;
            return Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(
                bottom: 18,
                child: OcSurface(
                  kind: OcSurfaceKind.card,
                  radius: 28,
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                  // (longer words in another language: the whole chat gets a little smaller)
                  child: LayoutBuilder(builder: (context, box) => FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topCenter, child: SizedBox(width: box.maxWidth, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(color: p.wash, borderRadius: BorderRadius.circular(12)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.lock_outline_rounded, size: 13, color: p.action),
                          const SizedBox(width: 5),
                          Flexible(child: Text(widget.secure, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.label.copyWith(color: p.action))),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _in(_vis(t, .04), theirs(Text(widget.question, style: body.copyWith(color: p.ink)), 'A', p.wash)),
                    const SizedBox(height: 12),
                    _in(_vis(t, .18), mine(Text(widget.reply, style: body.copyWith(color: p.onAction)))),
                    const SizedBox(height: 12),
                    _in(
                      _vis(t, .32),
                      theirs(
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.play_circle_fill_rounded, size: 24, color: p.action),
                          const SizedBox(width: 8),
                          for (var i = 0; i < 9; i++)
                            Container(
                              width: 3,
                              height: (4 + (i * 7 % 5) * 4) * (.55 + .45 * math.sin(secs * 2 * math.pi / 1.1 + i * .8)).abs() + 4,
                              margin: const EdgeInsets.symmetric(horizontal: 1.5),
                              decoration: BoxDecoration(color: p.action, borderRadius: BorderRadius.circular(2)),
                            ),
                          const SizedBox(width: 8),
                          Text('0:12', style: OcType.label.copyWith(color: p.inkSoft)),
                        ]),
                        'J',
                        p.soft,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _in(_vis(t, .48), mine(Row(mainAxisSize: MainAxisSize.min, children: [Text(widget.last, style: body.copyWith(color: p.onAction)), const SizedBox(width: 8), Icon(Icons.done_all_rounded, size: 16, color: p.onAction)]))),
                  ])))),
                ),
              ),
              Positioned(
                right: 16,
                bottom: 0,
                child: _in(
                  _vis(t, .62),
                  Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(offset: Offset(0, 8), blurRadius: 24, color: Color(0x40000000))]),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(
                        width: 44,
                        height: 20,
                        child: Stack(children: [
                          for (final (i, c) in [p.wash, p.soft, p.off].indexed)
                            Positioned(left: i * 12.0, child: Container(width: 20, height: 20, decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: p.ink, width: 2)))),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Text(widget.joined, style: OcType.label.copyWith(color: p.ground)),
                    ]),
                  ),
                ),
              ),
            ]);
          },
        ),
      )),
    );
  }
}
