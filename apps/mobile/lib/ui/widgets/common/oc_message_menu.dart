import 'dart:ui' as ui;

import 'package:flutter/material.dart';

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

/// The one pop-up menu of the app, instead of bottom sheets (as in the usual chat apps): [preview] (a message, a chat
/// row) lifts over a blurred screen, [reactions] above it, the actions below; or only a [title] and the actions.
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
}) {
  final still = context.reduceMotion;
  return Navigator.of(context).push<String>(PageRouteBuilder(
    opaque: false,
    barrierDismissible: true,
    barrierLabel: closeLabel,
    barrierColor: Colors.transparent,
    transitionDuration: still ? Duration.zero : const Duration(milliseconds: 220),
    reverseTransitionDuration: still ? Duration.zero : const Duration(milliseconds: 160),
    // (a Material base: text styles of the app, no debug underline)
    pageBuilder: (context, _, _) => Material(
      type: MaterialType.transparency,
      child: _Menu(preview: preview, title: title, description: description, align: align, reactions: reactions, actions: actions, closeLabel: closeLabel),
    ),
    transitionsBuilder: (context, a, _, child) {
      final c = CurvedAnimation(parent: a, curve: OcMotion.curve);
      return FadeTransition(opacity: c, child: ScaleTransition(scale: Tween(begin: .96, end: 1.0).animate(c), child: child));
    },
  ));
}

/// C2 Message menu: the message lifts, reactions above, actions below.
Future<String?> showOcMessageMenu(
  BuildContext context, {
  required Widget message,
  required bool mine,
  List<OcMenuReaction> reactions = const [],
  required List<OcMenuAction> actions,
  String closeLabel = 'Close',
}) =>
    showOcMenu(context, preview: message, align: mine ? OcMenuAlign.end : OcMenuAlign.start, reactions: reactions, actions: actions, closeLabel: closeLabel);

class _Menu extends StatelessWidget {
  const _Menu({required this.preview, required this.title, required this.description, required this.align, required this.reactions, required this.actions, required this.closeLabel});

  final Widget? preview;
  final String? title, description;
  final OcMenuAlign align;
  final List<OcMenuReaction> reactions;
  final List<OcMenuAction> actions;
  final String closeLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final cross = switch (align) { OcMenuAlign.start => CrossAxisAlignment.start, OcMenuAlign.end => CrossAxisAlignment.end, OcMenuAlign.center => CrossAxisAlignment.center };
    return Stack(children: [
      Positioned.fill(
        child: Semantics(
          button: true,
          label: closeLabel,
          child: GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: ColoredBox(color: Colors.black.withValues(alpha: .28))),
          ),
        ),
      ),
      SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: OcSpace.l, vertical: OcSpace.xl),
            child: Column(crossAxisAlignment: cross, mainAxisSize: MainAxisSize.min, children: [
              if (reactions.isNotEmpty)
                OcSurface(
                  kind: OcSurfaceKind.card,
                  radius: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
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
                  ]),
                ),
              if (preview != null) ...[const SizedBox(height: OcSpace.s), IgnorePointer(child: preview)],
              if (actions.isNotEmpty) ...[
                const SizedBox(height: OcSpace.s),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: preview == null ? 320 : 260),
                  child: OcSurface(
                    kind: OcSurfaceKind.card,
                    radius: 20,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (title != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Semantics(header: true, child: Text(title!, maxLines: 2, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: p.ink))),
                            if (description != null && description!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(description!, style: OcType.meta.copyWith(color: p.inkSoft)),
                            ],
                          ]),
                        ),
                      for (final a in actions)
                        OcPressable(
                          onTap: () => Navigator.of(context).pop(a.id),
                          scale: .98,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            child: Row(children: [
                              if (a.icon != null) ...[Icon(a.icon, size: 21, color: a.danger ? p.bad : p.ink), const SizedBox(width: 14)],
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(a.label, style: OcType.body.copyWith(fontSize: 16, color: a.danger ? p.bad : p.ink)),
                                  if (a.hint != null) Text(a.hint!, style: OcType.meta.copyWith(fontSize: 12.5, color: p.inkSoft)),
                                ]),
                              ),
                            ]),
                          ),
                        ),
                    ]),
                  ),
                ),
              ],
            ]),
          ),
        ),
      ),
    ]);
  }
}
