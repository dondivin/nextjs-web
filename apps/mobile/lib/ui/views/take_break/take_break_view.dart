import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'take_break_viewmodel.dart';

/// I7 Take a break: the moon, what a break does, for how long, and the button that starts it.
class TakeBreakView extends StackedView<TakeBreakViewModel> {
  const TakeBreakView({super.key});

  @override
  Widget builder(BuildContext context, TakeBreakViewModel m, Widget? child) {
    final p = context.oc;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.takeBreak'),
      actions: [OcButton(key: const Key('break-start'), label: m.startLabel, onTap: m.start, busy: m.isBusy, expand: true)],
      children: [
        const Center(child: OcStatusIcon(icon: Icons.dark_mode_outlined)),
        OcInset(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(m.t('app.breakTitle'), style: OcType.title.copyWith(color: p.ink)),
          const SizedBox(height: OcSpace.s),
          Text(m.t('app.breakBody'), style: OcType.body.copyWith(fontWeight: FontWeight.w400, height: 1.45, color: p.inkSoft)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          OcInset(Text(m.t('app.breakFor'), style: OcType.label.copyWith(color: p.inkSoft))),
          const SizedBox(height: OcSpace.s),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen),
            child: Row(children: [
              for (final l in m.lengths) ...[
                OcChip(label: m.label(l), selected: l == m.length, onTap: () => m.pick(l)),
                const SizedBox(width: OcSpace.s),
              ],
            ]),
          ),
        ]),
        OcInset(OcSurface(
          kind: OcSurfaceKind.card,
          radius: OcShapes.cardRadius,
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.l, vertical: OcSpace.xs),
          child: OcSwitchRow(title: m.t('app.breakHideOdds'), hint: m.t('app.breakHideOddsHint'), value: true, onChanged: null),
        )),
      ],
    );
  }

  @override
  TakeBreakViewModel viewModelBuilder(BuildContext context) => TakeBreakViewModel();
}
