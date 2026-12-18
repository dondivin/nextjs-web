import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';

/// One action of a menu (message, chat row, account button…).
class OcMenuAction {
  const OcMenuAction({required this.id, required this.label, this.icon, this.hint, this.danger = false});

  final String id;
  final String label;
  final IconData? icon;

  /// a second line ("For 8 hours, until 04:00")
  final String? hint;
  final bool danger;
}

/// Where the menu sits: under my message (end), under theirs (start), or in the middle.
enum OcMenuAlign { start, center, end }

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
  required List<OcMenuAction> actions,
  String closeLabel = 'Close',

  /// where [preview] is on the screen now: it lifts from there to its place in the menu (and goes back on close)
  Rect? from,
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
      builder: (context) => _Sheet(title: title, description: description, actions: actions),
    );
  }
  // (a short buzz when something lifts: a message, a chat row)
  if (preview != null && !still) HapticFeedback.mediumImpact();
  final lifts = from != null && preview != null;
  return Navigator.of(context).push<String>(
    PageRouteBuilder(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: closeLabel,
      barrierColor: Colors.transparent,
      transitionDuration: still ? Duration.zero : const Duration(milliseconds: 220),
      reverseTransitionDuration: still ? Duration.zero : const Duration(milliseconds: 160),
      // (a Material base: text styles of the app, no debug underline)
      pageBuilder: (context, anim, _) => Material(
        type: MaterialType.transparency,
        child: _Menu(
          animation: anim,
          from: lifts ? from : null,
          preview: preview,
          title: title,
          description: description,
          align: align,
          reactions: reactions,
          actions: actions,
          closeLabel: closeLabel,
        ),
      ),
      transitionsBuilder: (context, a, _, child) {
        // (a lifting message moves by itself; the page only fades its own parts)
        if (lifts) return child;
        final c = CurvedAnimation(parent: a, curve: OcMotion.curve);
        return FadeTransition(
          opacity: c,
          child: ScaleTransition(scale: Tween(begin: .96, end: 1.0).animate(c), child: child),
        );
      },
    ),
  );
}

/// C2 Message menu: the message lifts, reactions above, actions below.
Future<String?> showOcMessageMenu(
  BuildContext context, {
  required Widget message,
  required bool mine,
  List<OcMenuReaction> reactions = const [],
  required List<OcMenuAction> actions,
  String closeLabel = 'Close',
  Rect? from,
}) => showOcMenu(
  context,
  preview: message,
  align: mine ? OcMenuAlign.end : OcMenuAlign.start,
  reactions: reactions,
  actions: actions,
  closeLabel: closeLabel,
  from: from,
);

/// The sheet form of the menu: rounded top, a grab handle, the title and the actions, above the home bar.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.description, required this.actions});

  final String? title, description;
  final List<OcMenuAction> actions;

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
              Center(
                child: Container(
                  key: const Key('oc-sheet-handle'),
                  margin: const EdgeInsets.only(top: 10, bottom: 6),
                  width: 38,
                  height: 5,
                  decoration: BoxDecoration(color: p.line, borderRadius: BorderRadius.circular(3)),
                ),
              ),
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
                          style: OcType.body.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: p.ink),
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
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                    child: Row(
                      children: [
                        if (a.icon != null) ...[Icon(a.icon, size: 24, color: a.danger ? p.bad : p.action), const SizedBox(width: 18)],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.label, style: OcType.body.copyWith(fontSize: 16.5, color: a.danger ? p.bad : p.ink)),
                              if (a.hint != null) Text(a.hint!, style: OcType.meta.copyWith(fontSize: 12.5, color: p.inkSoft)),
                            ],
                          ),
                        ),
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

class _Menu extends StatelessWidget {
  const _Menu({
    required this.animation,
    required this.from,
    required this.preview,
    required this.title,
    required this.description,
    required this.align,
    required this.reactions,
    required this.actions,
    required this.closeLabel,
  });

  final Animation<double> animation;
  final Rect? from;
  final Widget? preview;
  final String? title, description;
  final OcMenuAlign align;
  final List<OcMenuReaction> reactions;
  final List<OcMenuAction> actions;
  final String closeLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final cross = switch (align) {
      OcMenuAlign.start => CrossAxisAlignment.start,
      OcMenuAlign.end => CrossAxisAlignment.end,
      OcMenuAlign.center => CrossAxisAlignment.center,
    };
    final lifts = from != null;
    final ease = CurvedAnimation(parent: animation, curve: OcMotion.curve);
    // (the reactions and the actions come in after the message has started to move)
    final late = CurvedAnimation(
      parent: animation,
      curve: const Interval(.35, 1, curve: Curves.easeOut),
    );
    Widget around(Widget w, Animation<double> a) => lifts
        ? FadeTransition(
            opacity: a,
            child: ScaleTransition(scale: Tween(begin: .94, end: 1.0).animate(a), alignment: Alignment.topCenter, child: w),
          )
        : w;
    Widget back(Widget w) => lifts ? FadeTransition(opacity: ease, child: w) : w;
    // (a tap on a card's own padding or title does nothing; anywhere else, the message included, closes)
    Widget keep(Widget w) => GestureDetector(onTap: () {}, child: w);
    void close() => Navigator.of(context).pop();
    return Stack(
      children: [
        Positioned.fill(
          child: Semantics(
            button: true,
            label: closeLabel,
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: back(
                BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: ColoredBox(color: Colors.black.withValues(alpha: .28)),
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
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: OcSpace.l, vertical: OcSpace.xl),
              child: Column(
                crossAxisAlignment: cross,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (reactions.isNotEmpty)
                    around(
                      keep(OcSurface(
                        kind: OcSurfaceKind.card,
                        radius: 28,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final r in reactions)
                              OcPressable(
                                onTap: () => Navigator.of(context).pop(r.id),
                                label: r.label,
                                selected: r.selected,
                                child: Container(
                                  width: 46,
                                  height: 46,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(shape: BoxShape.circle, color: r.selected ? p.action.withValues(alpha: .16) : null),
                                  child: Text(r.emoji, style: const TextStyle(fontSize: 26)),
                                ),
                              ),
                          ],
                        ),
                      )),
                      late,
                    ),
                  if (preview != null) ...[
                    const SizedBox(height: OcSpace.s),
                    from == null
                        ? IgnorePointer(child: preview)
                        : _Lift(
                            from: from!,
                            animation: ease,
                            child: IgnorePointer(child: preview),
                          ),
                  ],
                  if (actions.isNotEmpty) ...[
                    const SizedBox(height: OcSpace.s),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: preview == null ? 320 : 260),
                      child: around(
                        keep(OcSurface(
                          kind: OcSurfaceKind.card,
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
                                              Text(a.label, style: OcType.body.copyWith(fontSize: 16, color: a.danger ? p.bad : p.ink)),
                                              if (a.hint != null) Text(a.hint!, style: OcType.meta.copyWith(fontSize: 12.5, color: p.inkSoft)),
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
        ),
        ),
      ],
    );
  }
}

/// The message of a menu moves from where it was in the list to its place in the menu (and back when it closes).
/// Its place is only known once the menu is laid out, so it waits for that frame (invisible, but already taking room).
class _Lift extends StatefulWidget {
  const _Lift({required this.from, required this.animation, required this.child});

  final Rect from;
  final Animation<double> animation;
  final Widget child;

  @override
  State<_Lift> createState() => _LiftState();
}

class _LiftState extends State<_Lift> {
  final _box = GlobalKey();
  Offset? _delta;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  void _measure() {
    final o = _box.currentContext?.findRenderObject();
    if (!mounted || o is! RenderBox || !o.hasSize) return;
    setState(() => _delta = widget.from.topLeft - o.localToGlobal(Offset.zero));
  }

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: _delta == null ? 0 : 1,
    child: AnimatedBuilder(
      animation: widget.animation,
      builder: (context, child) => Transform.translate(offset: (_delta ?? Offset.zero) * (1 - widget.animation.value), child: child),
      child: KeyedSubtree(key: _box, child: widget.child),
    ),
  );
}
