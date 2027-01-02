import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';

/// A chip (38 tall, radius 19, 14.5 / 500; design filter row). [selected] uses the action colour.
class OcChip extends StatelessWidget {
  const OcChip({super.key, required this.label, this.selected = false, this.onTap, this.onLongPress, this.icon});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  /// (a folder tab: rename / delete)
  final VoidCallback? onLongPress;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final fg = selected ? p.onAction : p.ink;
    final body = SizedBox(
      height: 38,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 17, color: fg), const SizedBox(width: 6)],
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.small.copyWith(color: fg))),
        ]),
      ),
    );
    return OcPressable(
      onTap: onTap,
      onLongPress: onLongPress,
      selected: selected,
      child: AnimatedSwitcher(
        duration: OcMotion.colour,
        child: OcSurface(key: ValueKey(selected), kind: selected ? OcSurfaceKind.action : OcSurfaceKind.card, radius: 19, child: body),
      ),
    );
  }
}

/// A row of chips where one is picked (the filter tabs: All · Unread · Groups). Scrolls sideways. The picked chip's
/// coloured pill slides from the old chip to the new one, and the row scrolls to show it.
class OcFilterTabs<T> extends StatefulWidget {
  const OcFilterTabs({super.key, required this.items, required this.selected, required this.onSelect, required this.labelOf, this.onLongPress});

  /// a tab held down (the chat list: a folder's rename / delete)
  final ValueChanged<T>? onLongPress;

  final List<T> items;
  final T selected;
  final ValueChanged<T> onSelect;
  final String Function(T) labelOf;

  /// the pill sliding to the picked chip
  static const slide = Duration(milliseconds: 320);

  @override
  State<OcFilterTabs<T>> createState() => _OcFilterTabsState<T>();
}

class _OcFilterTabsState<T> extends State<OcFilterTabs<T>> {
  final _row = GlobalKey();
  List<GlobalKey> _keys = const [];

  /// where each chip is in the row, once laid out (the cards and the pill are drawn there)
  List<Rect>? _rects;

  @override
  void initState() {
    super.initState();
    _place(scroll: false);
  }

  @override
  void didUpdateWidget(OcFilterTabs<T> old) {
    super.didUpdateWidget(old);
    _place(scroll: old.selected != widget.selected);
  }

  /// after the frame: measure the picked chip, move the pill there, bring it into view
  void _place({required bool scroll}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final i = widget.items.indexOf(widget.selected);
      final row = _row.currentContext?.findRenderObject() as RenderBox?;
      final rects = <Rect>[];
      for (final k in _keys) {
        final b = k.currentContext?.findRenderObject() as RenderBox?;
        if (row == null || b == null || !b.hasSize) {
          if (_rects != null) setState(() => _rects = null);
          return;
        }
        rects.add(b.localToGlobal(Offset.zero, ancestor: row) & b.size);
      }
      if (!_same(rects, _rects)) setState(() => _rects = rects);
      if (scroll && i >= 0) {
        Scrollable.ensureVisible(_keys[i].currentContext!, alignment: .5, duration: context.reduceMotion ? Duration.zero : OcFilterTabs.slide, curve: OcMotion.curve);
      }
    });
  }

  static bool _same(List<Rect> a, List<Rect>? b) {
    if (b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    if (_keys.length != widget.items.length) {
      _keys = [for (final _ in widget.items) GlobalKey()];
      _rects = null;
      _place(scroll: false);
    }
    final motion = context.reduceMotion ? Duration.zero : OcFilterTabs.slide;
    final rects = _rects;
    final picked = widget.items.indexOf(widget.selected);
    final pill = rects == null || picked < 0 || picked >= rects.length ? null : rects[picked];
    return SizedBox(
      height: OcShapes.tap,
      width: double.infinity,   // (the chips start at the left edge wherever the row is placed)
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen),
        child: Stack(key: _row, alignment: Alignment.centerLeft, children: [
          // 1. every chip's card where the chip is (the picked one too, under the pill)
          if (rects != null)
            for (final r in rects)
              Positioned.fromRect(rect: r, child: const IgnorePointer(child: OcSurface(kind: OcSurfaceKind.card, radius: 19, child: SizedBox.expand()))),
          // 2. the pill, sliding to the picked chip
          if (pill != null)
            AnimatedPositioned(
              duration: motion,
              curve: OcMotion.curve,
              left: pill.left,
              top: pill.top,
              width: pill.width,
              height: pill.height,
              child: const IgnorePointer(child: OcSurface(kind: OcSurfaceKind.action, radius: 19, child: SizedBox.expand())),
            ),
          // 3. the labels, on top (they take the taps)
          Row(children: [
            for (var i = 0; i < widget.items.length; i++) ...[
              if (i > 0) const SizedBox(width: OcSpace.s),
              OcPressable(
                key: _keys[i],
                onTap: () => widget.onSelect(widget.items[i]),
                onLongPress: widget.onLongPress == null ? null : () => widget.onLongPress!(widget.items[i]),
                selected: widget.items[i] == widget.selected,   // (its text is what a screen reader says)
                scale: .97,   // (only the label shrinks on press: kept small so it stays on its card)
                child: TweenAnimationBuilder<Color?>(
                  tween: ColorTween(end: widget.items[i] == widget.selected ? p.onAction : p.ink),
                  duration: motion,
                  builder: (_, c, _) {
                    final face = _ChipFace(widget.labelOf(widget.items[i]), color: c ?? p.ink);
                    // before the first measure: each chip draws its own card, like a plain chip
                    return rects != null
                        ? face
                        : OcSurface(kind: widget.items[i] == widget.selected ? OcSurfaceKind.action : OcSurfaceKind.card, radius: 19, child: face);
                  },
                ),
              ),
            ],
          ]),
        ]),
      ),
    );
  }
}

/// A chip's inside (38 tall, 16 on the sides, 14.5).
class _ChipFace extends StatelessWidget {
  const _ChipFace(this.label, {required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 38,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Center(widthFactor: 1, child: Text(label, style: OcType.small.copyWith(color: color))),
        ),
      );
}
