import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../models/match_details.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'match_stats_viewmodel.dart';

/// C12 Match stats: the score, then tabs for the statistics (C12), the line-ups on a pitch (C12l), the timeline
/// (C12t) and the odds before kick-off (C12o).
class MatchStatsView extends StackedView<MatchStatsViewModel> {
  const MatchStatsView({super.key, required this.matchId, this.match, this.fromRoom = false});

  final String matchId;
  final ApiMatch? match;
  final bool fromRoom;

  @override
  Widget builder(BuildContext context, MatchStatsViewModel m, Widget? child) {
    final p = context.oc;
    final mt = m.match;
    Widget small(String s) => OcInset(Text(s, textAlign: TextAlign.center, style: OcType.meta.copyWith(color: p.inkSoft)));
    final tab = m.tab;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.title,
      gap: OcSpace.m,
      actions: [if (m.canOpenChat) OcButton(label: m.t('md.chat'), onTap: m.openChat, expand: true)],
      children: [
        if (m.subtitle.isNotEmpty) small(m.subtitle),
        if (mt != null)
          OcInset(OcMatchHeader(
            home: mt.home,
            away: mt.away,
            homeLogo: mt.hl,
            awayLogo: mt.al,
            homeScore: m.started ? (mt.hs ?? 0) : null,
            awayScore: m.started ? (mt.asValue ?? 0) : null,
            status: m.status,
            live: m.live,
          )),
        if (m.extraScores.isNotEmpty) small(m.extraScores),
        if (m.place.isNotEmpty) small(m.place),
        if (m.isBusy && m.details == null)
          OcInset(OcSkeleton(
            label: m.t('md.loading'),
            child: Column(children: [for (var i = 0; i < 5; i++) const Padding(padding: EdgeInsets.symmetric(vertical: OcSpace.s), child: OcSkeletonBox(height: 22))]),
          ))
        else if (m.failed)
          OcErrorState(message: m.t('md.error'), retryLabel: m.t('app.retry'), onRetry: () => m.load(fresh: true))
        else if (tab == null)
          OcEmptyState(icon: Icons.bar_chart_rounded, title: m.t('md.none'))
        else ...[
          if (m.tabs.length > 1) OcTabBar(items: [for (final x in m.tabs) m.tabLabel(x)], selected: m.tabs.indexOf(tab), onSelect: m.pick),
          const SizedBox(height: OcSpace.xs),
          ...switch (tab) {
            MatchTab.stats => _stats(context, m),
            MatchTab.lineups => _lineups(context, m),
            MatchTab.timeline => _timeline(context, m),
            MatchTab.odds => _odds(context, m),
          },
        ],
      ],
    );
  }

  List<Widget> _stats(BuildContext context, MatchStatsViewModel m) => [
        OcInset(OcSurface(
          kind: OcSurfaceKind.card,
          radius: 24,
          padding: const EdgeInsets.all(OcSpace.xl),
          child: Column(children: [
            for (var i = 0; i < m.stats.length; i++) ...[
              if (i > 0) const SizedBox(height: OcSpace.l),
              OcStatRow(label: m.statLabel(m.stats[i]), home: m.stats[i].home ?? '–', away: m.stats[i].away ?? '–', homeShare: m.stats[i].homeShare),
            ],
          ]),
        )),
      ];

  List<Widget> _lineups(BuildContext context, MatchStatsViewModel m) {
    final p = context.oc;
    Widget side(OcSide s) {
      final l = m.lineup(s);
      if (l == null) return const SizedBox.shrink();
      final subs = m.subs(s);
      return OcSurface(
        kind: OcSurfaceKind.card,
        radius: 22,
        padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.m, OcSpace.l, OcSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(m.team(s), style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: p.ink)),
          if (m.coach(s) != null) Text(m.coach(s)!, style: OcType.meta.copyWith(color: p.inkSoft)),
          if (subs.isNotEmpty) ...[
            const SizedBox(height: OcSpace.s),
            Text(m.t('md.subs'), style: OcType.label.copyWith(color: p.inkSoft)),
            const SizedBox(height: 2),
            for (final x in subs)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  SizedBox(width: 28, child: Text(x.number?.toString() ?? '', style: OcType.meta.copyWith(color: p.inkSoft))),
                  Expanded(child: Text(x.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: (x.minutes ?? 0) > 0 ? p.ink : p.inkSoft))),
                  if ((x.minutes ?? 0) > 0) Text("${x.minutes}'", style: OcType.meta.copyWith(color: p.inkSoft)),
                ]),
              ),
          ],
        ]),
      );
    }

    return [
      OcInset(OcPitch(home: m.pitch(OcSide.home), away: m.pitch(OcSide.away))),
      if (m.formations.isNotEmpty) OcInset(Text(m.formations, style: OcType.meta.copyWith(color: p.inkSoft))),
      OcInset(side(OcSide.home)),
      OcInset(side(OcSide.away)),
    ];
  }

  List<Widget> _timeline(BuildContext context, MatchStatsViewModel m) {
    final p = context.oc;
    return [
      OcInset(Column(children: [
        for (final x in m.moments)
          OcTimelineRow(clock: x.clock, title: x.title, text: x.text, right: x.right, goal: x.goal, centre: x.centre, tint: x.card ? (x.title == m.t('ev.yellow') ? const Color(0xFFB98900) : p.bad) : null),
      ])),
    ];
  }

  List<Widget> _odds(BuildContext context, MatchStatsViewModel m) {
    final p = context.oc;
    return [
      OcInset(OcSurface(
        kind: OcSurfaceKind.card,
        radius: 24,
        padding: const EdgeInsets.all(OcSpace.l),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(m.t('md.preOdds'), style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: p.ink)),
          const SizedBox(height: OcSpace.m),
          Row(children: [
            for (var i = 0; i < m.odds.length; i++) ...[
              if (i > 0) const SizedBox(width: OcSpace.s),
              Expanded(child: OcOddCell(label: m.odds[i].label, odd: m.odds[i].odd, won: m.odds[i].won)),
            ],
          ]),
          if (m.outcome != null) ...[
            const SizedBox(height: OcSpace.m),
            Row(children: [
              Icon(Icons.check_rounded, size: 16, color: p.ok),
              const SizedBox(width: 6),
              Expanded(child: Text(m.outcome!, style: OcType.meta.copyWith(color: p.ok, fontWeight: FontWeight.w600))),
            ]),
          ],
        ]),
      )),
      OcInset(Text(m.t('board.note'), style: OcType.meta.copyWith(fontSize: 12.5, color: p.inkSoft))),
    ];
  }

  @override
  MatchStatsViewModel viewModelBuilder(BuildContext context) => MatchStatsViewModel(matchId: matchId, initial: match, fromRoom: fromRoom);

  @override
  void onViewModelReady(MatchStatsViewModel viewModel) => viewModel.load();
}
