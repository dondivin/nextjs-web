import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_arrive.dart';
import 'oc_emoji.dart';
import 'oc_pressable.dart';

/// One action of a menu (message, chat row, account button…).
class OcMenuAction {
  const OcMenuAction({required this.id, required this.label, this.icon, this.hint, this.danger = false, this.aside = false});

  final String id;
  final String label;
  final IconData? icon;

  /// a second line ("For 8 hours, until 04:00")
  final String? hint;
  final bool danger;

  /// in a [showOcMenu] grid: a quiet row under the tiles (a setting such as "Story privacy", not something to make)
  final bool aside;
}

/// Where the menu sits: under my message (end), under theirs (start), or in the middle.
enum OcMenuAlign { start, center, end }

/// the answer of the menu when its + was tapped
const ocMoreReactions = 'react-more';

/// One reaction to choose in the message menu.
class OcMenuReaction {
  const OcMenuReaction({required this.id, required this.emoji, this.selected = false, required this.label});

  final String id;
  final String emoji;
  final bool selected;

  /// for screen readers ("React goal")
  final String label;
}

/// The one menu of the app. With a [preview] (a message, a chat row) it lifts over a blurred screen with [reactions]
/// above and the actions below, as WhatsApp and Telegram do on a long press. Without one, it is a bottom sheet that
/// slides up: a grab handle, the [title], the actions; drag it down or tap outside to close.
/// Returns the chosen reaction or action id; null when closed.
Future<String?> showOcMenu(
  BuildContext context, {
  Widget? preview,
  String? title,
  String? description,
  OcMenuAlign align = OcMenuAlign.center,
  List<OcMenuReaction> reactions = const [],

  /// a + after the [reactions] ("More emoji"); it answers [ocMoreReactions]
  String? moreLabel,
  required List<OcMenuAction> actions,
  String closeLabel = 'Close',

  /// the sheet shows its actions as tiles (icon above the label, up to 4 a row), as WhatsApp's attach sheet: for
  /// "what to make / where from" choices. Lists of settings or of things to do to a row stay rows.
  bool grid = false,

  /// where [preview] is on the screen now: it lifts from there to its place in the menu (and goes back on close)
  Rect? from,

  /// the list goes on showing what was pressed (a row of chats): the lifted one comes out of it and melts back into it
  bool stays = false,
}) {
  final still = context.reduceMotion;
  if (preview == null && reactions.isEmpty) {
    return showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: .38),
      barrierLabel: closeLabel,
      sheetAnimationStyle: still ? AnimationStyle.noAnimation : null,
      builder: (context) => _Sheet(title: title, description: description, actions: actions, grid: grid),
    );
  }
  // (a short buzz when something lifts: a message, a chat row)
  if (preview != null && !still) HapticFeedback.mediumImpact();
  final lifts = from != null && preview != null;
  // (over a chat it has the chat's colours)
  final themes = InheritedTheme.capture(from: context, to: Navigator.of(context).context);
  final route = PageRouteBuilder<String>(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: closeLabel,
      barrierColor: Colors.transparent,
      transitionDuration: still ? Duration.zero : OcMotion.lift,
      reverseTransitionDuration: still ? Duration.zero : OcMotion.drop,
      // (a Material base: text styles of the app, no debug underline)
      pageBuilder: (context, anim, _) => themes.wrap(Material(
        type: MaterialType.transparency,
        child: _Menu(
          animation: anim,
          from: lifts ? from : null,
          stays: stays,
          preview: preview,
          title: title,
          description: description,
          align: align,
          reactions: reactions,
          moreLabel: moreLabel,
          actions: actions,
          closeLabel: closeLabel,
        ),
      )),
      // (every part moves by itself. Never a fade around it all: a blur in a fade is not there until the fade is over)
      transitionsBuilder: (_, _, _, child) => child,
  );
  // (the answer comes once the message is back in its place, so the list shows it again exactly when it lands)
  return Navigator.of(context).push<String>(route).then((picked) => route.completed.then((_) => picked, onError: (_) => picked));
}

/// where [context]'s widget is on the screen now (null: it isn't)
Rect? ocPlaceOf(BuildContext? context) {
  final box = context?.findRenderObject();
  return box is RenderBox && box.hasSize && box.attached ? box.localToGlobal(Offset.zero) & box.size : null;
}

/// C2 Message menu: the message lifts, reactions above, actions below.
Future<String?> showOcMessageMenu(
  BuildContext context, {
  required Widget message,
  required bool mine,
  List<OcMenuReaction> reactions = const [],
  String? moreLabel,
  required List<OcMenuAction> actions,
  String closeLabel = 'Close',
  Rect? from,
}) => showOcMenu(
  context,
  preview: message,
  align: mine ? OcMenuAlign.end : OcMenuAlign.start,
  reactions: reactions,
  moreLabel: moreLabel,
  actions: actions,
  closeLabel: closeLabel,
  from: from,
);

/// A grid tile: one neutral card (the soft surface of chips and inputs) holding a bare outline icon in the brand
/// colour and the label under it; the whole card is the button. No coloured square behind the icon.
class _Tile extends StatelessWidget {
  const _Tile({required this.action});
  final OcMenuAction action;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcPressable(
      key: Key('oc-sheet-tile-${action.id}'),
      onTap: () => Navigator.of(context).pop(action.id),
      label: action.label,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Container(
          constraints: const BoxConstraints(minHeight: 92),
          padding: const EdgeInsets.fromLTRB(6, 16, 6, 12),
          decoration: BoxDecoration(color: p.soft, borderRadius: OcShapes.r(20)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(action.icon ?? Icons.circle_outlined, size: 26, color: action.danger ? p.bad : p.action),
              const SizedBox(height: 10),
              ExcludeSemantics(
                child: Text(
                  action.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: OcType.tiny.copyWith(height: 1.25, color: action.danger ? p.bad : p.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The grab handle at the top of a bottom sheet.
class OcSheetHandle extends StatelessWidget {
  const OcSheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          key: const Key('oc-sheet-handle'),
          margin: const EdgeInsets.only(top: 10, bottom: 6),
          width: 38,
          height: 5,
          decoration: BoxDecoration(color: context.oc.line, borderRadius: BorderRadius.circular(3)),
        ),
      );
}

/// The sheet form of the menu: rounded top, a grab handle, the title and the actions, above the home bar.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.description, required this.actions, this.grid = false});

  final String? title, description;
  final List<OcMenuAction> actions;
  final bool grid;

  Widget _row(BuildContext context, OcMenuAction a) {
    final p = context.oc;
    return OcPressable(
      onTap: () => Navigator.of(context).pop(a.id),
      scale: .98,
      label: grid ? a.label : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        child: Row(
          children: [
            if (a.icon != null) ...[Icon(a.icon, size: 24, color: a.danger ? p.bad : p.action), const SizedBox(width: 18)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.label, style: OcType.body.copyWith(color: a.danger ? p.bad : p.ink)),
                  if (a.hint != null) Text(a.hint!, style: OcType.tiny.copyWith(color: p.inkSoft)),
                ],
              ),
            ),
            if (grid) Icon(Icons.chevron_right_rounded, size: 22, color: p.inkSoft),
          ],
        ),
      ),
    );
  }

  /// the tiles: 4 a row at most (5 or 6 make rows of 3, so no row is left with one)
  Widget _grid(BuildContext context, List<OcMenuAction> tiles) {
    final n = tiles.length;
    final columns = n <= 4 ? n : (n <= 6 ? 3 : 4);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
      child: Column(
        children: [
          for (var r = 0; r * columns < n; r++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              // (the cards of a row are as tall as the tallest: a 2-line label makes the whole row taller)
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var c = 0; c < columns; c++)
                      Expanded(
                        child: r * columns + c < n ? OcArrive(index: r * columns + c, child: _Tile(action: tiles[r * columns + c])) : const SizedBox.shrink(),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Material(
      color: p.card,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .85),
        child: SingleChildScrollView(
          padding: EdgeInsets.only(bottom: bottom + OcSpace.s),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const OcSheetHandle(),
              if (title != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          title!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: OcType.name.copyWith(color: p.ink),
                        ),
                      ),
                      if (description != null && description!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(description!, style: OcType.meta.copyWith(color: p.inkSoft)),
                      ],
                    ],
                  ),
                ),
              if (grid) ...[
                _grid(context, [for (final a in actions) if (!a.aside) a]),
                if (actions.any((a) => a.aside)) ...[
                  Divider(height: 1, indent: 22, endIndent: 22, color: p.line),
                  for (final a in actions) if (a.aside) _row(context, a),
                ],
              ] else
                for (final a in actions) _row(context, a),
            ],
          ),
        ),
      ),
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu({
    required this.animation,
    required this.from,
    required this.stays,
    required this.preview,
    required this.title,
    required this.description,
    required this.align,
    required this.reactions,
    required this.moreLabel,
    required this.actions,
    required this.closeLabel,
  });

  final Animation<double> animation;
  final Rect? from;
  final bool stays;
  final Widget? preview;
  final String? title, description;
  final OcMenuAlign align;
  final List<OcMenuReaction> reactions;
  final String? moreLabel;
  final List<OcMenuAction> actions;
  final String closeLabel;

  static const _edge = OcSpace.xl, _leastPreview = 120.0;

  /// about how tall the menu is with a message as small as it may get
  double _needs(BuildContext context) {
    final line = MediaQuery.textScalerOf(context).scale(24), small = MediaQuery.textScalerOf(context).scale(18);
    final rows = [for (final a in actions) 24 + line + (a.hint == null ? 0 : small)].fold(0.0, (x, y) => x + y);
    return (reactions.isEmpty ? 0 : 60) + (preview == null ? 0 : _leastPreview + OcSpace.s) + (title == null ? 0 : 200) + rows + 12 + OcSpace.s;
  }

  /// what was pressed: from its place ([stays]: coming out of the row that is still there), or growing in when that isn't known
  Widget _lifted(Widget w, {required Widget Function(Widget) around}) => from == null
      ? around(w)
      : stays
          ? FadeTransition(opacity: CurvedAnimation(parent: animation, curve: const Interval(0, .3), reverseCurve: const Interval(0, .3)), child: w)
          : w;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final cross = switch (align) {
      OcMenuAlign.start => CrossAxisAlignment.start,
      OcMenuAlign.end => CrossAxisAlignment.end,
      OcMenuAlign.center => CrossAxisAlignment.center,
    };
    final ease = CurvedAnimation(parent: animation, curve: OcMotion.ease, reverseCurve: OcMotion.easeBack);
    // (the reactions and the actions come in after the message has started to move)
    final late = CurvedAnimation(
      parent: animation,
      curve: const Interval(.25, 1, curve: Curves.easeOutCubic),
      reverseCurve: const Interval(.25, 1, curve: Curves.easeInCubic),
    );
    // (one after another, left to right, once the row is in)
    Animation<double> popAt(int i) => CurvedAnimation(
          parent: animation,
          curve: Interval(math.min(.2 + i * .05, .55), math.min(.65 + i * .05, 1), curve: OcMotion.springy),
          reverseCurve: Curves.easeIn,
        );
    Widget around(Widget w, Animation<double> a) => FadeTransition(
          opacity: a,
          child: ScaleTransition(scale: Tween(begin: .9, end: 1.0).animate(a), alignment: Alignment.topCenter, child: w),
        );
    // (a tap on a card's own padding or title does nothing; anywhere else, the message included, closes)
    Widget keep(Widget w) => GestureDetector(onTap: () {}, child: w);
    void close() => Navigator.of(context).pop();
    // (a little closer together when that makes them all fit beside the +; if not, they slide and fade out at the end)
    final room = MediaQuery.sizeOf(context).width - OcSpace.l * 2 - 16 - 1 - (moreLabel == null ? 0 : 44);
    final fits = reactions.length <= 6 ? 46.0 : 40.0, each = room / math.max(1, reactions.length);
    final face = each >= fits ? fits : each >= 36 ? each : 40.0, slides = face * reactions.length > room + .01;
    Widget fade(Widget w) => slides
        ? ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(colors: [Colors.black, Colors.black, Colors.transparent], stops: [0, .88, 1]).createShader(r),
            child: w,
          )
        : w;
    return Stack(
      children: [
        Positioned.fill(
          child: Semantics(
            button: true,
            label: closeLabel,
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              // (the screen behind goes out of focus little by little, and comes back the same way)
              child: AnimatedBuilder(
                animation: ease,
                builder: (_, _) => BackdropFilter(
                  key: const Key('oc-menu-behind'),
                  filter: ui.ImageFilter.blur(sigmaX: 14 * ease.value, sigmaY: 14 * ease.value),
                  child: ColoredBox(color: Colors.black.withValues(alpha: .28 * ease.value)),
                ),
              ),
            ),
          ),
        ),
        // (the scrolling column covers the screen and would swallow taps on the empty space around the menu)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: close,
          child: SafeArea(
          child: LayoutBuilder(builder: (context, box) => Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: OcSpace.l, vertical: _edge),
              // (every action in sight: a tall message gets smaller for them. Only when they alone are too many it scrolls)
              child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: math.max(box.maxHeight - 2 * _edge, _needs(context))),
              child: Column(
                crossAxisAlignment: cross,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (reactions.isNotEmpty)
                    around(
                      keep(OcSurface(
                        kind: OcSurfaceKind.sheet,
                        radius: 28,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        // (more than fit: they slide sideways under the finger, the + always in sight)
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Flexible(
                            child: fade(SingleChildScrollView(
                              key: const Key('react-row'),
                              scrollDirection: Axis.horizontal,
                              padding: EdgeInsetsDirectional.only(end: slides ? 28 : 0),   // (the last one can slide out of the fade)
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [for (var i = 0; i < reactions.length; i++) _PickEmoji(
                                  key: Key('react-${reactions[i].id}'),
                                  r: reactions[i],
                                  pop: popAt(i),
                                  still: context.reduceMotion,
                                  size: face,
                                  onTap: () => Navigator.of(context).pop(reactions[i].id),
                                )],
                              ),
                            )),
                          ),
                          if (moreLabel != null)
                            ScaleTransition(
                              scale: context.reduceMotion ? kAlwaysCompleteAnimation : popAt(reactions.length),
                              child: OcPressable(
                                key: const Key(ocMoreReactions),
                                onTap: () => Navigator.of(context).pop(ocMoreReactions),
                                label: moreLabel,
                                child: SizedBox(
                                  width: 44,
                                  height: 44,
                                  child: Center(child: Container(width: 34, height: 34, decoration: BoxDecoration(shape: BoxShape.circle, color: context.oc.soft), child: Icon(Icons.add_rounded, size: 22, color: context.oc.inkSoft))),
                                ),
                              ),
                            ),
                        ]),
                      )),
                      late,
                    ),
                  if (preview != null) ...[
                    const SizedBox(height: OcSpace.s),
                    Flexible(
                      child: _lifted(_Lift(
                        from: from,
                        animation: from == null ? kAlwaysCompleteAnimation : ease,
                        child: IgnorePointer(child: OcJustShown(child: preview!)),
                      ), around: (w) => around(w, ease)),
                    ),
                  ],
                  if (actions.isNotEmpty) ...[
                    const SizedBox(height: OcSpace.s),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: preview == null ? 320 : 260),
                      child: around(
                        keep(OcSurface(
                          kind: OcSurfaceKind.sheet,
                          radius: 20,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (title != null)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Semantics(
                                        header: true,
                                        child: Text(
                                          title!,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: p.ink),
                                        ),
                                      ),
                                      if (description != null && description!.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(description!, style: OcType.meta.copyWith(color: p.inkSoft)),
                                      ],
                                    ],
                                  ),
                                ),
                              for (final a in actions)
                                OcPressable(
                                  onTap: () => Navigator.of(context).pop(a.id),
                                  scale: .98,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                    child: Row(
                                      children: [
                                        if (a.icon != null) ...[Icon(a.icon, size: 21, color: a.danger ? p.bad : p.ink), const SizedBox(width: 14)],
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(a.label, style: OcType.body.copyWith(color: a.danger ? p.bad : p.ink)),
                                              if (a.hint != null) Text(a.hint!, style: OcType.tiny.copyWith(color: p.inkSoft)),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        )),
                        late,
                      ),
                    ),
                  ],
                ],
              ),
              ),
            ),
          )),
        ),
        ),
      ],
    );
  }
}

/// The message of a menu moves from where it was in the list to its place in the menu (and back when it closes),
/// rising a little on the way. Its place is read when it is painted, so it is in the
/// right spot from the first frame (no frame where it is missing).
class _Lift extends StatelessWidget {
  const _Lift({this.from, required this.animation, required this.child});

  final Rect? from;
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    builder: (context, child) => _LiftPaint(from: from, t: animation.value, child: child),
    child: child,
  );
}

class _LiftPaint extends SingleChildRenderObjectWidget {
  const _LiftPaint({this.from, required this.t, super.child});

  final Rect? from;
  final double t;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLift(from, t);

  @override
  void updateRenderObject(BuildContext context, _RenderLift o) => o
    ..from = from
    ..t = t;
}

class _RenderLift extends RenderProxyBox {
  _RenderLift(this._from, this._t);

  /// smaller than that a message can't be read: the rest of it is cut off instead
  static const _least = .6;

  Rect? _from;
  double _t;
  set from(Rect? v) {
    if (v == _from) return;
    _from = v;
    markNeedsPaint();
  }

  set t(double v) {
    if (v == _t) return;
    _t = v;
    markNeedsPaint();
  }

  // (only a picture moves: taps never reach it)
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;

  double _scale = 1;

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.smallest;
      return;
    }
    c.layout(BoxConstraints(maxWidth: constraints.maxWidth), parentUsesSize: true);
    final most = constraints.maxHeight;
    _scale = c.size.height <= most || c.size.height == 0 ? 1 : math.max(_least, most / c.size.height);
    size = constraints.constrain(c.size * _scale);
  }

  /// where it is drawn now: on its way between its place in the list and its place in the menu
  Matrix4 _now() {
    final t = _t.clamp(0.0, 1.0);
    final away = _from == null ? Offset.zero : (_from!.topLeft - localToGlobal(Offset.zero)) * (1 - t);
    final small = 1 + (_scale - 1) * t;
    // (a small rise in the middle of the trip, back to its size at both ends)
    final grow = 1 + .035 * math.sin(math.pi * t);
    final centre = size.center(Offset.zero);
    return Matrix4.identity()
      ..translateByDouble(away.dx + centre.dx, away.dy + centre.dy, 0, 1)
      ..scaleByDouble(grow, grow, 1, 1)
      ..translateByDouble(-centre.dx, -centre.dy, 0, 1)
      ..scaleByDouble(small, small, 1, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) => transform.multiply(_now());

  @override
  void paint(PaintingContext context, Offset offset) {
    final c = child;
    if (c == null) return;
    final whole = c.size.height, kept = size.height / _scale;
    context.pushTransform(needsCompositing, offset, _now(), (context, o) {
      if (kept >= whole - .5) return context.paintChild(c, o);
      // (too long for the menu, however small: its first lines)
      final cut = RRect.fromRectAndRadius(Offset.zero & Size(c.size.width, whole + (kept - whole) * _t.clamp(0.0, 1.0)), const Radius.circular(18));
      context.pushClipRRect(needsCompositing, o, cut.outerRect, cut, (context, o) => context.paintChild(c, o));
    });
  }
}

/// A reaction in the menu: pops in after the one before it, swells under the finger, the chosen one sits on a tint.
class _PickEmoji extends StatefulWidget {
  const _PickEmoji({super.key, required this.r, required this.pop, required this.still, required this.size, required this.onTap});

  final OcMenuReaction r;
  final Animation<double> pop;
  final bool still;
  final double size;
  final VoidCallback onTap;

  @override
  State<_PickEmoji> createState() => _PickEmojiState();
}

class _PickEmojiState extends State<_PickEmoji> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final p = context.oc, r = widget.r;
    final face = AnimatedScale(
      scale: _down ? 1.35 : 1,
      duration: widget.still ? Duration.zero : const Duration(milliseconds: 160),
      curve: OcMotion.springy,
      child: OcEmoji(reaction: r.id, emoji: r.emoji, size: widget.size * .66, play: OcEmojiPlay.loop),
    );
    return Semantics(
      button: true,
      selected: r.selected,
      label: r.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTap: () {
          setState(() => _down = false);
          if (!widget.still) HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: Container(
          width: widget.size,
          height: widget.size,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: r.selected ? p.action.withValues(alpha: .16) : null),
          child: ExcludeSemantics(
            child: widget.still
                ? face
                : AnimatedBuilder(
                    animation: widget.pop,
                    builder: (context, child) => Transform.scale(scale: widget.pop.value.clamp(0.0, 1.4), child: child),
                    child: face,
                  ),
          ),
        ),
      ),
    );
  }
}

