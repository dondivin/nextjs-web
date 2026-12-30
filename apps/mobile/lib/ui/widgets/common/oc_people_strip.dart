import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';

/// One person in an [OcPeopleStrip].
class OcStripPerson {
  const OcStripPerson({required this.id, required this.name, required this.avatar});

  final String id;
  final String name;
  final Widget avatar;
}

/// A sideways row of people with their names under them (B3 Online now; B2 suggested people). [title] above,
/// [trailing] after the last one ("+ 4 guests").
class OcPeopleStrip extends StatelessWidget {
  const OcPeopleStrip({super.key, required this.people, this.title, this.onTap, this.trailing});

  final List<OcStripPerson> people;
  final String? title;
  final ValueChanged<String>? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (title != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(OcSpace.screen, 0, OcSpace.screen, OcSpace.s),
          child: Semantics(header: true, child: Text(title!, style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: p.inkSoft))),
        ),
      SizedBox(
        // (the picture, and one line at the phone's text size)
        height: 66 + OcType.lineOf(context, OcType.tiny),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen),
          itemCount: people.length + (trailing == null ? 0 : 1),
          separatorBuilder: (_, _) => const SizedBox(width: OcSpace.m),
          itemBuilder: (_, i) {
            if (i == people.length) return Center(child: trailing);
            final x = people[i];
            return OcPressable(
              onTap: onTap == null ? null : () => onTap!(x.id),
              label: x.name,
              child: SizedBox(
                width: 64,
                child: Column(children: [
                  x.avatar,
                  const SizedBox(height: 6),
                  ExcludeSemantics(child: Text(x.name.split(' ').first, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.tiny.copyWith(color: p.ink))),
                ]),
              ),
            );
          },
        ),
      ),
    ]);
  }
}
