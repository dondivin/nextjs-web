import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'story_privacy_viewmodel.dart';

/// Story privacy: Hide my stories from (add people, show again) and Muted (unmute).
class StoryPrivacyView extends StackedView<StoryPrivacyViewModel> {
  const StoryPrivacyView({super.key});

  @override
  Widget builder(BuildContext context, StoryPrivacyViewModel m, Widget? child) {
    final p = context.oc;

    Widget section(String title, List<String> people, String action, void Function(String) onAction, {Widget? footer}) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OcInset(Semantics(container: true, header: true, child: Text(title, style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: p.inkSoft)))),
            const SizedBox(height: OcSpace.s),
            OcInset(
              OcSurface(
                kind: OcSurfaceKind.card,
                radius: 22,
                child: Column(children: [
                  if (people.isEmpty) Semantics(container: true, child: OcListRow(title: m.t('stories.nobody'))),
                  for (var i = 0; i < people.length; i++) ...[
                    if (i > 0) Divider(height: 1, indent: 72, color: p.line),
                    OcListRow(
                      leading: OcAvatar(name: m.name(people[i]), gradient: m.gradient(people[i]), photo: m.photo(people[i]), size: 44),
                      title: m.name(people[i]),
                      trailing: OcChip(label: action, onTap: () => onAction(people[i])),
                    ),
                  ],
                  if (footer != null) ...[Divider(height: 1, color: p.line), footer],
                ]),
              ),
            ),
          ],
        );

    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('stories.privacy'),
      children: [
        OcInset(Text(m.t('stories.privacyIntro'), style: OcType.body.copyWith(height: 1.45, color: p.inkSoft))),
        section(
          m.t('stories.hiddenFrom'),
          m.hidden,
          m.t('stories.show'),
          m.show,
          footer: Semantics(container: true, child: OcListRow(
            key: const Key('story-hide-add'),
            leading: Icon(Icons.person_add_alt_1_outlined, color: p.action),
            title: m.t('stories.addPeople'),
            onTap: m.addHidden,
          )),
        ),
        section(m.t('stories.mutedPeople'), m.muted, m.t('stories.unmute'), m.unmute),
      ],
    );
  }

  @override
  void onViewModelReady(StoryPrivacyViewModel viewModel) => viewModel.load();

  @override
  StoryPrivacyViewModel viewModelBuilder(BuildContext context) => StoryPrivacyViewModel();
}
