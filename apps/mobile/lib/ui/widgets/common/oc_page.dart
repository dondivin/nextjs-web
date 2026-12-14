import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_tokens.dart';
import 'oc_back_button.dart';
import 'oc_header.dart';

/// The frame of a screen: the style's background, the safe area, a header with the back chevron, the content
/// (scrolls; [gap] between the pieces) and [actions] kept at the bottom, above the keyboard.
class OcPage extends StatelessWidget {
  const OcPage({
    super.key,
    required this.children,
    this.back,
    this.backLabel = 'Back',
    this.title,
    this.headerActions = const [],
    this.actions = const [],
    this.gap = OcSpace.l,
    this.top = OcSpace.s,
    this.header = true,
  });

  final List<Widget> children;

  /// the back chevron: null = none; use `() => nav.back()`
  final VoidCallback? back;
  final String backLabel;

  /// small title next to the chevron (A9 "House rules")
  final String? title;
  final List<Widget> headerActions;

  /// buttons at the bottom (main action first)
  final List<Widget> actions;
  final double gap;

  /// space above the content
  final double top;

  /// false: no header row at all (A1, A3 draw their own)
  final bool header;

  @override
  Widget build(BuildContext context) {
    final head = !header
        ? null
        : title != null
            ? OcHeader(title: title!, onBack: back, backLabel: backLabel, actions: headerActions)
            : Padding(
                padding: const EdgeInsets.fromLTRB(OcSpace.s, OcSpace.s, OcSpace.s, 0),
                child: Row(children: [
                  if (back != null) OcBackButton(label: backLabel, onTap: back) else const SizedBox(height: OcShapes.tap),
                  const Spacer(),
                  ...headerActions,
                ]),
              );
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: OcBackground(
        child: SafeArea(
          child: Column(children: [
            ?head,
            Expanded(
              child: ListView(
                padding: EdgeInsets.only(top: top, bottom: OcSpace.xxl),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]],
                ],
              ),
            ),
            if (actions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.s, OcSpace.screen, OcSpace.l),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(height: OcSpace.s), actions[i]],
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Side margins of the screen around [child] (fields, cards, notices).
class OcInset extends StatelessWidget {
  const OcInset(this.child, {super.key, this.margin = OcSpace.screen});

  final Widget child;
  final double margin;

  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.symmetric(horizontal: margin), child: child);
}
