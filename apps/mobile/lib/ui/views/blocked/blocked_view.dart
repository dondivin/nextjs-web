import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'blocked_viewmodel.dart';

/// D3b Blocked people: Unblock.
class BlockedView extends StackedView<BlockedViewModel> {
  const BlockedView({super.key});

  @override
  Widget builder(BuildContext context, BlockedViewModel m, Widget? child) {
    final p = context.oc;
    final list = m.chat.blockedPeople;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.blockedTitle'),
      children: [
        OcInset(Text(m.t('app.blockedIntro'), style: OcType.body.copyWith(fontWeight: FontWeight.w400, height: 1.45, color: p.inkSoft))),
        if (list.isEmpty)
          Padding(padding: const EdgeInsets.only(top: OcSpace.xl), child: OcEmptyState(icon: Icons.person_off_outlined, title: m.t('app.noBlocked')))
        else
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
                    onTap: () => m.open(list[i].uid),
                    trailing: m.busyWith == list[i].uid
                        ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
                        : OcChip(label: m.t('pm.unblock'), onTap: () => m.unblock(list[i])),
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
  BlockedViewModel viewModelBuilder(BuildContext context) => BlockedViewModel();
}
