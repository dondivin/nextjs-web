import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'terms_viewmodel.dart';

/// A9 Terms and agreements: the numbered points in one card.
class TermsView extends StackedView<TermsViewModel> {
  const TermsView({super.key});

  @override
  Widget builder(BuildContext context, TermsViewModel m, Widget? child) {
    final p = context.oc;
    return OcPage(
      back: m.close,
      backLabel: m.t('app.back'),
      title: m.title,
      actions: [OcButton(label: m.t('terms.gotIt'), onTap: m.close, expand: true)],
      children: [
        OcInset(Text(m.t('terms.intro'), style: OcType.message.copyWith(fontSize: 15.5, height: 1.45, color: p.inkSoft))),
        if (m.items.isNotEmpty)
          OcInset(
            OcSurface(
              kind: OcSurfaceKind.card,
              radius: 24,
              child: Column(children: [
                for (var i = 0; i < m.items.length; i++)
                  DecoratedBox(
                    decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: p.line))),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(width: 22, child: ExcludeSemantics(child: Text('${i + 1}', style: OcType.score(28).copyWith(color: p.action, height: .9)))),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(m.items[i].title, style: OcType.body.copyWith(fontSize: 16, fontWeight: FontWeight.w600, color: p.ink)),
                            if (m.items[i].body.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(m.items[i].body, style: OcType.body.copyWith(fontSize: 14.5, fontWeight: FontWeight.w400, height: 1.4, color: p.inkSoft)),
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
  TermsViewModel viewModelBuilder(BuildContext context) => TermsViewModel();
}
