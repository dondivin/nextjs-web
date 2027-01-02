import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';

/// A row of a list (chats, people, settings): leading picture, title, subtitle, trailing bits.
/// Padding 9 × 20 and a gap of 14, as the chat list of the design.
class OcListRow extends StatelessWidget {
  const OcListRow({super.key, required this.title, this.subtitle, this.leading, this.trailing, this.meta, this.onTap, this.onLongPress, this.bold = false, this.danger = false, this.subtitleLines, this.value, this.tags = const []});

  final String title;

  /// next to a name, under it when there is no room (OcTag)
  final List<Widget> tags;
  final String? subtitle;

  /// how many lines the subtitle may take; null: one under a picture (a list), and all of a sentence in settings
  final int? subtitleLines;
  final Widget? leading;

  /// what a setting is now ("English"): at the end of its line; under the title when there is no room for both
  final String? value;

  /// right side, under [meta] (a badge, a switch, a chevron)
  final Widget? trailing;

  /// right side, top: a time
  final String? meta;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// unread: the subtitle in ink instead of the soft ink
  final bool bold;

  /// a destructive row (leave, delete): red title
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final setting = leading == null || leading is Icon;
    final name = Text(title, maxLines: setting ? 2 : 1, overflow: TextOverflow.ellipsis, style: (setting ? OcType.row : OcType.name).copyWith(color: danger ? p.bad : p.ink));
    final row = Container(
      // (settings under each other: a line without a sentence isn't much lower than its neighbours)
      constraints: BoxConstraints(minHeight: setting ? 52 : 0),
      padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen, vertical: 9),
      child: Row(children: [
        if (leading != null) ...[ExcludeSemantics(child: leading!), const SizedBox(width: 14)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            // a picture: somebody's name, on one line; an icon or nothing: a line of settings, which wraps when it's long
            if (value == null)
              tags.isEmpty ? name : Wrap(spacing: 6, runSpacing: 3, crossAxisAlignment: WrapCrossAlignment.center, children: [name, ...tags])
            else
              SizedBox(
                width: double.infinity,
                child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: OcSpace.m, runSpacing: 2, children: [
                  name,
                  Text(value!, style: OcType.meta.copyWith(color: p.inkSoft)),
                ]),
              ),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(subtitle!, maxLines: subtitleLines ?? (setting ? 4 : 1), overflow: TextOverflow.ellipsis, style: OcType.small.copyWith(fontWeight: bold ? FontWeight.w700 : FontWeight.w500, color: bold ? p.ink : p.inkSoft)),
              ),
          ]),
        ),
        if (meta != null || trailing != null) ...[
          SizedBox(width: value == null ? OcSpace.m : OcSpace.xs),
          Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            if (meta != null) Text(meta!, style: OcType.meta.copyWith(color: bold ? p.action : p.inkSoft)),
            if (meta != null && trailing != null) const SizedBox(height: 4),
            ?trailing,
          ]),
        ],
      ]),
    );
    if (onTap == null && onLongPress == null) return row;
    return OcPressable(onTap: onTap, onLongPress: onLongPress, scale: .98, child: row);
  }
}

/// A section title in a list ("Pinned", "Today").
class OcSectionTitle extends StatelessWidget {
  const OcSectionTitle(this.text, {super.key, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.l, OcSpace.screen, OcSpace.s),
        child: Row(children: [
          Expanded(child: Semantics(container: true, header: true, child: Text(text, style: OcType.heading.copyWith(color: context.oc.ink)))),
          ?action,
        ]),
      );
}
