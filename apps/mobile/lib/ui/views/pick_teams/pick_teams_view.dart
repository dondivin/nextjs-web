import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'pick_teams_viewmodel.dart';

/// J1 Who do you follow: the title, a search, the teams as tiles with their crests (a tick on mine), "Continue with 2".
class PickTeamsView extends StackedView<PickTeamsViewModel> {
  const PickTeamsView({super.key});

  @override
  Widget builder(BuildContext context, PickTeamsViewModel m, Widget? child) {
    final p = context.oc;
    final teams = m.teams;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      gap: OcSpace.m,
      actions: [OcButton(key: const Key('teams-save'), label: m.saveLabel, busy: m.isBusy && teams.isNotEmpty, expand: true, onTap: m.save)],
      children: [
        OcInset(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(m.t('app.whoFollow'), style: OcType.title.copyWith(color: p.ink))),
          const SizedBox(height: OcSpace.s),
          Text(m.t('app.whoFollowHint'), style: OcType.body.copyWith(color: p.inkSoft)),
        ])),
        OcInset(OcSearchField(controller: m.search, hint: m.t('app.searchTeams'), onChanged: (_) => m.rebuildUi(), clearLabel: m.t('app.search.clear'))),
        if (m.isBusy && teams.isEmpty)
          const OcInset(OcSkeleton(child: Column(children: [OcSkeletonBox(height: 100), SizedBox(height: OcSpace.s), OcSkeletonBox(height: 100)])))
        else if (m.failed)
          OcErrorState(message: m.t('md.error'), retryLabel: m.t('mp.retry'), onRetry: m.load)
        else if (teams.isEmpty)
          OcEmptyState(icon: Icons.shield_outlined, title: m.t('app.noTeams'))
        else
          OcInset(GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            // (high enough for the crest and two lines of the name, at the phone's text size)
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: OcSpace.s,
              crossAxisSpacing: OcSpace.s,
              mainAxisExtent: 78 + 2 * OcType.lineOf(context, OcType.meta),
            ),
            children: [
              for (final t in teams)
                OcPressable(
                  key: ValueKey('team-${t.name}'),
                  onTap: () => m.toggle(t.name),
                  selected: m.picked.contains(t.name),
                  label: t.name,
                  child: Stack(children: [
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(borderRadius: OcShapes.r(20), border: Border.all(color: m.picked.contains(t.name) ? p.action : Colors.transparent, width: 2)),
                        child: OcSurface(
                          kind: OcSurfaceKind.card,
                          radius: 18,
                          padding: const EdgeInsets.all(OcSpace.s),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            OcCrest(team: t.name, logo: t.logo, size: 44),
                            const SizedBox(height: OcSpace.s),
                            Text(t.name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: p.ink)),
                          ]),
                        ),
                      ),
                    ),
                    if (m.picked.contains(t.name))
                      Positioned(top: 6, right: 6, child: Icon(Icons.check_circle_rounded, size: 22, color: p.action)),
                  ]),
                ),
            ],
          )),
      ],
    );
  }

  @override
  PickTeamsViewModel viewModelBuilder(BuildContext context) => PickTeamsViewModel();

  @override
  void onViewModelReady(PickTeamsViewModel viewModel) => viewModel.load();
}
