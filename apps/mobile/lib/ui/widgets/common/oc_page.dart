import 'package:flutter/material.dart';

import '../../common/oc_wrong.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_tokens.dart';
import 'oc_back_button.dart';
import 'oc_header.dart';
import 'oc_list_row.dart';
import 'oc_page_note.dart';
import 'oc_sections.dart';
import 'oc_soft_edge.dart';

export 'oc_inset.dart';

/// The frame of a screen: the style's background, the safe area, a header with the back chevron, the content
/// (scrolls; [gap] between the pieces) and [actions] kept at the bottom, above the keyboard. Its pieces arrive one after
/// another, and so does what comes later ([OcSections]): a page needs no motion of its own for that. What went wrong is a line
/// of the page ([PageNoteService]): over the actions, or under the header when there are none.
class OcPage extends StatelessWidget {
  const OcPage({
    super.key,
    required this.children,
    this.back,
    this.backLabel = 'Back',
    this.title,
    this.about,
    this.headerActions = const [],
    this.actions = const [],
    this.gap = OcSpace.l,
    this.top = OcSpace.s,
    this.header = true,
    this.middle = false,
    this.art,
    this.wrong,
  });

  final List<Widget> children;

  /// the back chevron: null = none; use `() => nav.back()`
  final VoidCallback? back;
  final String backLabel;

  /// small title next to the chevron (A9 "Terms and agreements")
  final String? title;

  /// under [title]: the chat, the group or the person the page is about ("Members" of what?). A page about one of them says which.
  final String? about;
  final List<Widget> headerActions;

  /// buttons at the bottom (main action first)
  final List<Widget> actions;
  final double gap;

  /// space above the content
  final double top;

  /// false: no header row at all (A1, A3 draw their own)
  final bool header;

  /// the content sits in the vertical middle of the space between the header and the actions (sign-in screens);
  /// it still scrolls when it doesn't fit (big text, keyboard)
  final bool middle;

  /// with [middle]: a picture (the logo) centred in the free space above the content
  final Widget? art;

  /// a form's page (`m.wrong` of its `OcFormModel`): after a try that failed because of a field, it goes to that field
  final OcWrong? wrong;

  @override
  Widget build(BuildContext context) {
    final head = !header
        ? null
        : title != null
            ? OcHeader(title: title!, subtitle: about == null || about!.isEmpty ? null : about, onBack: back, backLabel: backLabel, actions: headerActions)
            : Padding(
                padding: const EdgeInsets.fromLTRB(OcSpace.s, OcSpace.s, OcSpace.s, 0),
                child: Row(children: [
                  if (back != null) OcBackButton(label: backLabel, onTap: back) else const SizedBox(height: OcShapes.tap),
                  const Spacer(),
                  ...headerActions,
                ]),
              );
    final page = OcPageNotes(child: Scaffold(
      backgroundColor: Colors.transparent,
      body: OcBackground(
        child: SafeArea(
          bottom: actions.isNotEmpty || middle,   // (a list goes on under the home bar; its last line stops over it)
          child: Column(children: [
            ?head,
            if (actions.isEmpty) const OcPageNoteSlot(padding: EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.s, OcSpace.screen, OcSpace.s)),
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                OcSoftEdge(
                  foot: actions.isNotEmpty && !middle ? OcSpace.xl : 0,   // (the list goes under the buttons softly, not cut in the middle of a line)
                  child: OcSections(
                    builder: (context, pieces) => middle ? _middle(_spaced(pieces, gap, children)) : ListView(
                      padding: EdgeInsets.only(top: top, bottom: OcSpace.xxl + (actions.isEmpty ? MediaQuery.paddingOf(context).bottom : 0)),
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      cacheExtent: wrong == null ? null : 100000,   // (a form is there from top to bottom: a field far up can be found)
                      children: _spaced(pieces, gap, children),
                    ),
                    children: children,
                  ),
                ),
              ]),
            ),
            if (actions.isNotEmpty) ...[
              const OcPageNoteSlot(padding: EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.s, OcSpace.screen, 0)),
              Padding(
                padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.s, OcSpace.screen, OcSpace.l),
                child: OcSections(
                  first: children.length,
                  builder: (context, pieces) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: _spaced(pieces, OcSpace.s, actions)),
                  children: actions,
                ),
              ),
            ],
          ]),
        ),
      ),
    ));
    return wrong == null ? page : OcGoToWrong(wrong: wrong!, child: page);
  }

  /// [of]: what the pieces are, before they were made to arrive. A section's title keeps its own small space to what it is the title of.
  static List<Widget> _spaced(List<Widget> pieces, double gap, List<Widget> of) => [
        for (final (i, x) in pieces.indexed) ...[if (i > 0 && of[i - 1] is! OcSectionTitle) SizedBox(height: gap), x],
      ];

  Widget _middle(List<Widget> pieces) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Padding(
              padding: const EdgeInsets.only(bottom: OcSpace.xl),
              child: art == null
                  ? Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: pieces)
                  // (the picture sits in the middle of the free space above; the same space is left below)
                  : IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: Center(child: Padding(padding: const EdgeInsets.only(top: OcSpace.m, bottom: OcSpace.l), child: art))),
                          ...pieces,
                          const Expanded(child: SizedBox.shrink()),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      );
}
