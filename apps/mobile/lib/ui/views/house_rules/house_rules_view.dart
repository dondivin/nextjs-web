import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'house_rules_viewmodel.dart';

/// A9 House rules: numbered rules in one card.
class HouseRulesView extends StackedView<HouseRulesViewModel> {
  const HouseRulesView({super.key, this.accept = false});

  final bool accept;

  @override
  Widget builder(BuildContext context, HouseRulesViewModel m, Widget? child) {
    final p = context.oc;
    return OcPage(
      back: m.close,
      backLabel: m.t('app.back'),
      title: m.title,
      actions: accept
          ? [
              OcButton(label: m.t('rules.accept'), busy: m.isBusy, onTap: m.agree, expand: true),
              OcButton(label: m.t('rules.notNow'), kind: OcButtonKind.plain, onTap: m.close, expand: true),
            ]
          : [OcButton(label: m.t('rules.gotIt'), onTap: m.close, expand: true)],
      children: [
        OcInset(Text(m.t('rules.intro'), style: OcType.message.copyWith(fontSize: 15.5, height: 1.45, color: p.inkSoft))),
        if (m.rules.isNotEmpty)
          OcInset(
            OcSurface(
              kind: OcSurfaceKind.card,
              radius: 24,
              child: Column(children: [
                for (var i = 0; i < m.rules.length; i++)
                  DecoratedBox(
                    decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: p.line))),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(width: 22, child: ExcludeSemantics(child: Text('${i + 1}', style: OcType.score(28).copyWith(color: p.action, height: .9)))),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(m.rules[i].title, style: OcType.body.copyWith(fontSize: 16, fontWeight: FontWeight.w600, color: p.ink)),
                            if (m.rules[i].body.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(m.rules[i].body, style: OcType.body.copyWith(fontSize: 14.5, fontWeight: FontWeight.w400, height: 1.4, color: p.inkSoft)),
                            ],
                          ]),
                        ),
                      ]),
                    ),
                  ),
              ]),
            ),
            margin: OcSpace.l,
          ),
      ],
    );
  }

  @override
  HouseRulesViewModel viewModelBuilder(BuildContext context) => HouseRulesViewModel(accept: accept);
}
