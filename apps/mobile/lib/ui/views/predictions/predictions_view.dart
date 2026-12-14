import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/api/generated/api_models.g.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'predictions_viewmodel.dart';

/// I2 My predictions: the run in a big card, three numbers, then the recent ones with how they went.
class PredictionsView extends StackedView<PredictionsViewModel> {
  const PredictionsView({super.key});

  @override
  Widget builder(BuildContext context, PredictionsViewModel m, Widget? child) {
    final p = context.oc;
    Widget stat(String value, String label) => Expanded(
          child: OcSurface(
            kind: OcSurfaceKind.card,
            radius: OcShapes.cardRadius,
            padding: const EdgeInsets.all(OcSpace.m),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, style: OcType.score(28).copyWith(color: p.ink)),
              Text(label, maxLines: 2, style: OcType.meta.copyWith(fontSize: 12.5, color: p.inkSoft)),
            ]),
          ),
        );
    Widget chip(ApiPredictionRecordRecentItem x) {
      final (bg, fg) = switch (x.result) {
        ApiPredictionMatchResult.right => (p.ok.withValues(alpha: .15), p.ok),
        ApiPredictionMatchResult.wrong => (p.bad.withValues(alpha: .12), p.bad),
        _ => (p.soft, p.inkSoft),
      };
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: bg, borderRadius: OcShapes.r(14)),
        child: Text(m.resultLabel(x), style: OcType.label.copyWith(color: fg)),
      );
    }

    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.myPredictions'),
      gap: OcSpace.m,
      children: [
        if (m.isBusy && m.record == null)
          const OcInset(OcSkeleton(child: Column(children: [OcSkeletonBox(height: 110), SizedBox(height: OcSpace.m), OcSkeletonBox(height: 80)])))
        else if (m.failed)
          OcErrorState(message: m.t('md.error'), retryLabel: m.t('app.retry'), onRetry: m.load)
        else ...[
          OcInset(Container(
            padding: const EdgeInsets.all(OcSpace.xl),
            decoration: BoxDecoration(
              borderRadius: OcShapes.r(28),
              gradient: LinearGradient(colors: [p.action, Color.lerp(p.action, Colors.black, .45)!]),
            ),
            child: Row(children: [
              Text('${m.streak}', style: OcType.score(64).copyWith(color: const Color(0xFFB8E2FF), height: 1)),
              const SizedBox(width: OcSpace.l),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.t('app.inARow'), style: OcType.heading.copyWith(color: Colors.white)),
                  const SizedBox(height: 4),
                  Text(m.streakLine, style: OcType.meta.copyWith(color: Colors.white70)),
                ]),
              ),
            ]),
          )),
          OcInset(Row(children: [
            stat(m.rightPct, m.t('app.rightPct')),
            const SizedBox(width: OcSpace.s),
            stat(m.points, m.t('app.points')),
            const SizedBox(width: OcSpace.s),
            stat(m.best, m.t('app.bestRun')),
          ])),
          if (m.recent.isEmpty)
            OcEmptyState(icon: Icons.bar_chart_rounded, title: m.t('app.noPredictions'), text: m.t('app.noPredictionsHint'))
          else ...[
            OcSectionTitle(m.t('app.recent')),
            OcInset(OcSurface(
              kind: OcSurfaceKind.card,
              radius: OcShapes.cardRadius,
              child: Column(children: [
                for (final x in m.recent)
                  OcListRow(title: '${x.home} v ${x.away}', subtitle: m.pickLine(x), trailing: chip(x)),
              ]),
            )),
          ],
        ],
      ],
    );
  }

  @override
  PredictionsViewModel viewModelBuilder(BuildContext context) => PredictionsViewModel();

  @override
  void onViewModelReady(PredictionsViewModel viewModel) => viewModel.load();
}
