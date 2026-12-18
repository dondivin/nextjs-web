import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'story_people_viewmodel.dart';

/// Choose people for a story's audience or for hiding my stories ([title] says which). Returns the chosen ids.
class StoryPeopleView extends StackedView<StoryPeopleViewModel> {
  const StoryPeopleView({super.key, required this.title, this.selected = const []});

  final String title;
  final List<String> selected;

  @override
  Widget builder(BuildContext context, StoryPeopleViewModel m, Widget? child) {
    final p = context.oc;
    final list = m.people;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: title,
      actions: [OcButton(key: const Key('story-people-done'), label: m.t('stories.done'), onTap: m.done, expand: true)],
      children: [
        if (list.isEmpty)
          Padding(padding: const EdgeInsets.only(top: OcSpace.xl), child: OcEmptyState(icon: Icons.people_outline_rounded, title: m.t('stories.noContacts')))
        else
          OcInset(
            OcSurface(
              kind: OcSurfaceKind.card,
              radius: 22,
              child: Column(children: [
                for (var i = 0; i < list.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 72, color: p.line),
                  OcListRow(
                    leading: OcAvatar(name: m.name(list[i]), gradient: m.gradient(list[i]), photo: m.photo(list[i]), size: 44),
                    title: m.name(list[i]),
                    onTap: () => m.toggle(list[i]),
                    trailing: Semantics(
                      checked: m.chosen.contains(list[i]),
                      child: Icon(
                        m.chosen.contains(list[i]) ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                        color: m.chosen.contains(list[i]) ? p.action : p.inkSoft,
                      ),
                    ),
                  ),
                ],
              ]),
            ),
            margin: OcSpace.l,
          ),
      ],
    );
  }

  @override
  StoryPeopleViewModel viewModelBuilder(BuildContext context) => StoryPeopleViewModel(selected);
}
