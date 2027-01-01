import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_change.dart';
import 'oc_coming.dart';
import 'oc_pressable.dart';

/// One person in an [OcPeopleStrip].
class OcStripPerson {
  const OcStripPerson({required this.id, required this.name, required this.avatar, this.label});

  final String id;
  final String name;
  final Widget avatar;

  /// what a tap does, for screen readers (default: the name)
  final String? label;
}

/// A sideways row of people with their names under them (B3 Online now; B2 suggested people). [title] above,
/// [trailing] after the last one ("+ 4 guests"). Someone who comes grows into their place while the others make room, and
/// who goes leaves the same way ([OcComing]). The row itself coming or going is for the page: put it in an [OcComing].
class OcPeopleStrip extends StatefulWidget {
  const OcPeopleStrip({super.key, required this.people, this.title, this.onTap, this.trailing});

  final List<OcStripPerson> people;
  final String? title;
  final ValueChanged<String>? onTap;
  final Widget? trailing;

  @override
  State<OcPeopleStrip> createState() => _OcPeopleStripState();
}

class _OcPeopleStripState extends State<OcPeopleStrip> {
  /// who is drawn: everyone in the row, and those on their way out, still in their place
  late List<OcStripPerson> _drawn = widget.people;

  /// (who was there when the row came is just there)
  late final Set<String> _first = {for (final x in widget.people) x.id};

  @override
  void didUpdateWidget(OcPeopleStrip old) {
    super.didUpdateWidget(old);
    final now = {for (final x in widget.people) x.id};
    final next = [...widget.people];
    // each one leaving stays right after whoever was before them
    for (final (i, x) in _drawn.indexed) {
      if (now.contains(x.id)) continue;
      final before = i == 0 ? -1 : next.indexWhere((y) => y.id == _drawn[i - 1].id);
      next.insert(before + 1, x);
    }
    _drawn = next;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final here = {for (final x in widget.people) x.id};
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (widget.title case final title?)
        Padding(
          padding: const EdgeInsets.fromLTRB(OcSpace.screen, 0, OcSpace.screen, OcSpace.s),
          child: Semantics(
            header: true,
            child: OcChange(value: title, alignment: AlignmentDirectional.centerStart, child: Text(title, style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: p.inkSoft))),
          ),
        ),
      SizedBox(
        // (the picture, and one line at the phone's text size)
        height: 66 + OcType.lineOf(context, OcType.tiny),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen - OcSpace.m / 2),
          child: Row(children: [
            for (final x in _drawn)
              OcComing(
                key: ValueKey(x.id),
                axis: Axis.horizontal,
                arrives: !_first.contains(x.id),
                onGone: () => setState(() {
                  _first.remove(x.id);
                  _drawn = [for (final y in _drawn) if (y.id != x.id) y];
                }),
                child: here.contains(x.id) ? _person(context, x) : null,
              ),
            if (widget.trailing != null) Padding(padding: const EdgeInsets.symmetric(horizontal: OcSpace.m / 2), child: widget.trailing),
          ]),
        ),
      ),
    ]);
  }

  Widget _person(BuildContext context, OcStripPerson x) {
    final face = SizedBox(
      width: 64,
      child: Column(children: [
        x.avatar,
        const SizedBox(height: 6),
        ExcludeSemantics(child: Text(x.name.split(' ').first, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.tiny.copyWith(color: context.oc.ink))),
      ]),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: OcSpace.m / 2),
      // (only shown, not to tap: no button, so it is not faded like one that is off)
      child: widget.onTap == null ? Semantics(label: x.label ?? x.name, child: face) : OcPressable(onTap: () => widget.onTap!(x.id), label: x.label ?? x.name, child: face),
    );
  }
}
