import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'story_viewers_viewmodel.dart';

/// Who watched my story, newest first, with their reaction.
class StoryViewersView extends StackedView<StoryViewersViewModel> {
  const StoryViewersView({super.key, required this.storyId});

  final String storyId;

  @override
  Widget builder(BuildContext context, StoryViewersViewModel m, Widget? child) {
    final p = context.oc;
    final list = m.result?.viewers ?? const [];
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.result == null ? m.t('stories.viewersTitle') : m.t('stories.views', {'n': m.result!.total}),
      children: [
        if (m.result != null && list.isEmpty)
          Padding(padding: const EdgeInsets.only(top: OcSpace.xl), child: OcEmptyState(icon: Icons.visibility_outlined, title: m.t('stories.noViewers')))
        else if (list.isNotEmpty)
          OcInset(
            OcSurface(
              kind: OcSurfaceKind.card,
              radius: 22,
              child: Column(children: [
                for (var i = 0; i < list.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 72, color: p.line),
                  OcListRow(
                    leading: OcAvatar(name: m.name(list[i].uid), gradient: m.gradient(list[i].uid), photo: m.photo(list[i].uid), size: 44),
                    title: m.name(list[i].uid),
                    subtitle: m.time(list[i].at),
                    trailing: list[i].reaction == null ? null : Text(list[i].reaction!, style: const TextStyle(fontSize: 24)),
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
  void onViewModelReady(StoryViewersViewModel viewModel) => viewModel.load();

  @override
  StoryViewersViewModel viewModelBuilder(BuildContext context) => StoryViewersViewModel(storyId);
}
