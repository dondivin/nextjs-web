import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'link_waiting_viewmodel.dart';

/// A new device beside the main phone: "Approve this device" with the code to compare, then "Bringing your chats".
/// The code's place shimmers until it is made, and rows shimmer while the chats come in.
class LinkWaitingView extends StackedView<LinkWaitingViewModel> {
  const LinkWaitingView({super.key});

  @override
  Widget builder(BuildContext context, LinkWaitingViewModel m, Widget? child) {
    final p = context.oc, soft = OcType.body.copyWith(height: 1.45, color: p.inkSoft);
    return OcPage(
      top: OcSpace.xl,
      gap: OcSpace.xl,
      actions: [
        if (m.bringing)
          OcButton(key: const Key('link-skip'), label: m.t('app.devices.bringSkip'), kind: OcButtonKind.soft, expand: true, onTap: m.open)
        else
          OcButton(key: const Key('link-out'), label: m.t('auth.signOut'), kind: OcButtonKind.soft, busy: m.isBusy, expand: true, onTap: m.signOut),
      ],
      children: [
        OcInset(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, liveRegion: true, child: Text(m.t(m.bringing ? 'app.devices.bringTitle' : 'app.devices.waitTitle'), style: OcType.title.copyWith(color: p.ink))),
          const SizedBox(height: OcSpace.s),
          OcRichText(m.raw(m.bringing ? 'app.devices.bringText' : 'app.devices.waitText'), style: soft),
        ])),
        if (!m.bringing) ...[
          if (m.groups.isNotEmpty)
            OcInset(OcCodeCard(key: const Key('link-code'), groups: m.groups, columns: 3, label: m.t('app.devices.codeLabel')))
          else if (m.codeFailed)
            OcInset(OcNotice(m.t('app.devices.codeFailed'), bad: true))
          else
            OcInset(OcCodeWaiting(text: m.t('app.devices.codeSoon'))),
          OcInset(Text(m.t('app.devices.waitHow'), style: soft)),
        ] else
          const ExcludeSemantics(child: OcSkeleton(child: Column(children: [OcSkeletonRow(), OcSkeletonRow(), OcSkeletonRow()]))),
      ],
    );
  }

  @override
  LinkWaitingViewModel viewModelBuilder(BuildContext context) => LinkWaitingViewModel();

  @override
  void onViewModelReady(LinkWaitingViewModel viewModel) => viewModel.init();
}
