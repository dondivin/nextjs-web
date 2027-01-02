import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_badge.dart';
import 'oc_pressable.dart';

class OcDockItem {
  const OcDockItem({required this.icon, required this.label, this.count = 0});

  final IconData icon;
  final String label;

  /// unread count on the corner (0 = none)
  final int count;
}

/// The floating dock (64 tall, 20 from the sides, 22 from the bottom, radius 32; design V2 "Main" nav): the picked
/// item is a pill with its label, the others are 48 icons.
///
/// There is one pill. On a change it travels to the new item and stretches on the way: its front edge leads, its back
/// edge follows. The old item closes while the new one opens, all driven by the same animation, so nothing jumps.
/// Given [swipe] (the pages' place while a finger moves them, from [OcSwipePages.position]), the pill follows the
/// finger: half way between two pages it is half way between their items, stretched.
class OcDock extends StatefulWidget {
  const OcDock({super.key, required this.items, required this.index, required this.onSelect, this.swipe});

  final List<OcDockItem> items;

  /// where the pages are while a finger swipes them (see [OcSwipePages.position]); null = the dock moves by itself
  final ValueListenable<double?>? swipe;
  final int index;
  final ValueChanged<int> onSelect;

  /// the room a screen leaves under its content so the dock does not cover it
  static const space = 64.0 + 22 + 12;

  /// the pill travelling (and the items opening / closing): the same time as the pages sliding
  static const motion = Duration(milliseconds: 360);

  /// the space between two items (the icons then sit 26 + 6 apart)
  static const gap = 6.0;

  @override
  State<OcDock> createState() => _OcDockState();
}

class _OcDockState extends State<OcDock> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(vsync: this, duration: OcDock.motion, value: 1);

  /// how open each item was when the run started (1 = the picked pill with its label)
  late List<double> _from = [for (var i = 0; i < widget.items.length; i++) i == widget.index ? 1.0 : 0.0];

  /// the pill's edges when the run started (null before the first layout)
  (double, double)? _pillFrom;

  /// the pill's edges at the last frame drawn
  (double, double)? _pill;

  @override
  void didUpdateWidget(OcDock old) {
    super.didUpdateWidget(old);
    if (old.items.length != widget.items.length) {
      _from = [for (var i = 0; i < widget.items.length; i++) i == widget.index ? 1.0 : 0.0];
      _pillFrom = _pill = null;
      _run.value = 1;
      return;
    }
    if (old.index == widget.index) return;
    // the finger is moving the pages (the new index came from the swipe passing half way): the pill already follows it
    if (_swiping != null) {
      _from = [for (var i = 0; i < widget.items.length; i++) i == widget.index ? 1.0 : 0.0];
      _run.value = 1;
      return;
    }
    // start from wherever things are now, also in the middle of a run
    _from = [for (var i = 0; i < widget.items.length; i++) _open(i, old.index)];
    _pillFrom = _pill;
    if (context.reduceMotion) {
      _run.value = 1;
    } else {
      _run.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  double get _t => OcMotion.curve.transform(_run.value);

  /// the pages' place while a finger is between two pages (null at rest on a page, or while the dock moves by itself)
  double? get _swiping {
    final s = widget.swipe?.value;
    if (s == null || _run.isAnimating || (s - s.round()).abs() < .001) return null;
    return s.clamp(0.0, widget.items.length - 1.0);
  }

  /// how open item [i] is now, on the way to [to] being the picked one
  double _open(int i, int to) => _from[i] + ((i == to ? 1.0 : 0.0) - _from[i]) * _t;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final items = widget.items;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // (the dock keeps one line: past 125% its label would be cut to "Ch…")
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.25);
    final style = OcType.body.copyWith(fontWeight: FontWeight.w700, color: p.onAction);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 0, 20, 22),
      // the dock hugs its items (small even gaps) and sits in the middle, instead of spreading them over the screen
      child: Align(
        heightFactor: 1,
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: OcSurface(
            kind: OcSurfaceKind.dock,
            radius: 32,
            padding: const EdgeInsets.all(8),
            child: LayoutBuilder(
              builder: (context, c) {
                final width = c.maxWidth;
                // each label's width, cut so a long translation never pushes the others out of the dock
                final gaps = [for (final it in items) it.count > 0 ? OcSpace.l : OcSpace.s];
                final labels = [
                  for (var i = 0; i < items.length; i++)
                    () {
                      final room = (width - (items.length - 1) * 48 - 12 - 22 - gaps[i] - 16 - 4).clamp(0.0, 120.0);
                      final tp = TextPainter(
                        text: TextSpan(text: items[i].label, style: style),
                        maxLines: 1,
                        textDirection: TextDirection.ltr,
                        textScaler: scaler,
                      )..layout();
                      final w = tp.width.ceilToDouble().clamp(0.0, room);
                      tp.dispose();
                      return w;
                    }(),
                ];
                return AnimatedBuilder(
                  animation: Listenable.merge([_run, widget.swipe]),
                  builder: (context, _) {
                    // following the finger: between pages a and a + 1, f of the way
                    final swiping = _swiping;
                    final a = swiping?.floor() ?? 0;
                    final f = swiping == null ? 0.0 : swiping - a;
                    final open = [for (var i = 0; i < items.length; i++) swiping == null ? _open(i, widget.index) : (i == a ? 1 - f : (i == a + 1 ? f : 0.0))];
                    // an item is 48 closed; open it is 12 + icon 22 + gap + label + 16
                    final w = [for (var i = 0; i < items.length; i++) 48 + open[i] * (12 + 22 + gaps[i] + labels[i] + 16 - 48)];
                    // a small even gap between items; less only when a long translation needs the room
                    final sum = w.fold(0.0, (a, b) => a + b);
                    final space = items.length < 2 ? 0.0 : ((width - sum) / (items.length - 1)).clamp(0.0, OcDock.gap);
                    final inner = sum + space * (items.length - 1);
                    final x = <double>[];
                    var at = 0.0;
                    for (final v in w) {
                      x.add(at);
                      at += v + space;
                    }
                    double left(int i) => rtl ? inner - x[i] - w[i] : x[i];

                    // the pill: from where it was to the picked item; the edge in front moves first, the other follows
                    final b = (a + 1).clamp(0, items.length - 1);
                    final to = swiping == null ? (left(widget.index), left(widget.index) + w[widget.index]) : (left(b), left(b) + w[b]);
                    final from = swiping == null ? _pillFrom ?? to : (left(a), left(a) + w[a]);
                    // the same stretch both ways: going right the right edge leads, going back the left edge does
                    final v = swiping == null ? _run.value : f;
                    final lead = Curves.easeInOutCubic.transform((v / .65).clamp(0.0, 1.0));
                    final lag = Curves.easeInOutCubic.transform(((v - .2) / .8).clamp(0.0, 1.0));
                    final right = to.$1 >= from.$1;
                    final pl = from.$1 + (to.$1 - from.$1) * (right ? lag : lead);
                    final pr = from.$2 + (to.$2 - from.$2) * (right ? lead : lag);
                    _pill = (pl, pr);

                    return SizedBox(
                      width: inner,
                      height: 48,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: pl,
                            width: pr - pl,
                            top: 0,
                            bottom: 0,
                            child: DecoratedBox(
                              key: const Key('dock-pill'),
                              decoration: BoxDecoration(color: p.action, borderRadius: OcShapes.r(24)),
                            ),
                          ),
                          for (var i = 0; i < items.length; i++)
                            Positioned(
                              left: left(i),
                              width: w[i],
                              top: 0,
                              bottom: 0,
                              child: OcPressable(
                                onTap: () => widget.onSelect(i),
                                selected: i == widget.index,
                                label: items[i].count > 0 ? '${items[i].label}, ${items[i].count}' : items[i].label,   // (the number is read out too)
                                child: _Item(
                                  item: items[i],
                                  open: open[i],
                                  gap: gaps[i],
                                  labelWidth: labels[i],
                                  // the icon turns light where the pill is under it (also items the pill passes over)
                                  onPill: _cover(rtl ? left(i) + w[i] - (13 - open[i]) - 22 : left(i) + 13 - open[i], pl, pr),
                                  style: style,
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// how much of the 22 icon starting at [x] lies on the pill (0..1)
  double _cover(double x, double pl, double pr) => ((x + 22).clamp(pl, pr) - x.clamp(pl, pr)) / 22;
}

class _Item extends StatelessWidget {
  const _Item({required this.item, required this.open, required this.gap, required this.labelWidth, required this.onPill, required this.style});

  final OcDockItem item;
  final double open, gap, labelWidth, onPill;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Padding(
      padding: EdgeInsetsDirectional.only(start: 13 - open, end: 13 + 3 * open),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(item.icon, size: 22, color: Color.lerp(p.ink, p.onAction, onPill)),
              if (item.count > 0)
                Positioned(
                  top: -7,
                  left: 14,   // (a longer number grows away from the icon)
                  child: OcBadge(count: item.count, inverted: onPill > .5, small: true),
                ),
            ],
          ),
          if (open > 0) ...[
            SizedBox(width: gap * open),
            // the label is revealed as the item opens, and fades in once the pill is under it (white on white otherwise)
            SizedBox(
              width: labelWidth * open,
              child: ClipRect(
                child: OverflowBox(
                  alignment: AlignmentDirectional.centerStart,
                  minWidth: labelWidth,
                  maxWidth: labelWidth,
                  child: Opacity(
                    opacity: (open * onPill).clamp(0.0, 1.0),
                    child: ExcludeSemantics(
                      child: Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis, textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.25), style: style),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
