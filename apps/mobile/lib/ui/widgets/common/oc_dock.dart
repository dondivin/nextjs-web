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
class OcDock extends StatelessWidget {
  const OcDock({super.key, required this.items, required this.index, required this.onSelect});

  final List<OcDockItem> items;
  final int index;
  final ValueChanged<int> onSelect;

  /// the room a screen leaves under its content so the dock does not cover it
  static const space = 64.0 + 22 + 12;

  /// the picked pill opening (and the old one closing): the same time as the pages sliding
  static const motion = Duration(milliseconds: 360);

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final motion = context.reduceMotion ? Duration.zero : OcDock.motion;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 0, 20, 22),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        child: OcSurface(
          kind: OcSurfaceKind.dock,
          radius: 32,
          padding: const EdgeInsets.all(8),
          child: LayoutBuilder(
            builder: (context, c) {
              // room left for the picked item's label: the others are 48 wide; the pill adds 12 + icon 22 + gap + 16
              final gap = items[index].count > 0 ? OcSpace.l : OcSpace.s;
              final labelRoom = (c.maxWidth - (items.length - 1) * 48 - 12 - 22 - gap - 16 - 4).clamp(0.0, 120.0);
              return SizedBox(
                height: 48,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < items.length; i++)
                      OcPressable(
                        onTap: () => onSelect(i),
                        selected: i == index,
                        label: items[i].label,
                        child: AnimatedContainer(
                          duration: motion,
                          curve: OcMotion.curve,
                          height: 48,
                          padding: i == index ? const EdgeInsets.fromLTRB(12, 0, 16, 0) : EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 48),
                          decoration: BoxDecoration(color: i == index ? p.action : p.action.withValues(alpha: 0), borderRadius: OcShapes.r(24)),
                          // the picked pill grows to make room for its label (and the old one shrinks back)
                          child: _Grow(
                            duration: motion,
                            child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  // the picked icon lands with a little spring
                                  TweenAnimationBuilder<double>(
                                    key: ValueKey(i == index),
                                    tween: Tween(begin: i == index && !context.reduceMotion ? .78 : 1, end: 1),
                                    duration: motion,
                                    curve: OcMotion.springy,
                                    builder: (_, v, child) => Transform.scale(scale: v, child: child),
                                    child: TweenAnimationBuilder<Color?>(
                                      tween: ColorTween(end: i == index ? p.onAction : p.ink),
                                      duration: motion,
                                      builder: (_, c, _) => Icon(items[i].icon, size: 22, color: c),
                                    ),
                                  ),
                                  if (items[i].count > 0)
                                    Positioned(
                                      top: -8,
                                      right: -12,
                                      child: OcBadge(count: items[i].count, inverted: i == index),
                                    ),
                                ],
                              ),
                              if (i == index) ...[
                                // room for the badge on the icon's corner
                                SizedBox(width: gap),
                                // long translations are cut, never pushed out of the dock
                                ConstrainedBox(
                                  constraints: BoxConstraints(maxWidth: labelRoom),
                                  // the label fades and slides in as the pill opens
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween(begin: context.reduceMotion ? 1 : 0, end: 1),
                                    duration: motion,
                                    curve: OcMotion.curve,
                                    builder: (_, v, child) => Opacity(
                                      opacity: v,
                                      child: Transform.translate(offset: Offset(8 * (1 - v), 0), child: child),
                                    ),
                                    child: ExcludeSemantics(
                                      child: Text(
                                        items[i].label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: p.onAction),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The pill's size following its content, smoothly; at once with reduce motion (a zero-length AnimatedSize trips
/// Flutter's layout checks).
class _Grow extends StatelessWidget {
  const _Grow({required this.duration, required this.child});
  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) => duration == Duration.zero
      ? child
      : AnimatedSize(duration: duration, curve: OcMotion.curve, alignment: Alignment.centerLeft, child: child);
}
