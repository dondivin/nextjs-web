import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'link_approve_viewmodel.dart';

/// "Use TalkBie on Android tablet?" on the main phone: the code to compare with that device.
class LinkApproveView extends StackedView<LinkApproveViewModel> {
  const LinkApproveView({super.key, required this.id});

  final String id;

  @override
  Widget builder(BuildContext context, LinkApproveViewModel m, Widget? child) {
    final p = context.oc, soft = OcType.body.copyWith(height: 1.45, color: p.inkSoft), known = m.device != null;
    return OcPage(
      back: m.close,
      backLabel: m.t('app.back'),
      top: OcSpace.l,
      gap: OcSpace.xl,
      actions: [
        if (m.groups.isNotEmpty) OcButton(key: const Key('link-approve'), label: m.t('app.devices.approve'), busy: m.answering == true, expand: true, onTap: m.approve),
        if (known) OcButton(key: const Key('link-refuse'), label: m.t(m.groups.isEmpty ? 'app.devices.notMine' : 'app.devices.refuse'), kind: OcButtonKind.soft, busy: m.answering == false, expand: true, onTap: m.refuse),
      ],
      children: [
        if (!known && m.problem == null) OcInset(OcCodeWaiting(text: m.t('md.loading'))),
        if (m.problem != null) ...[
          OcInset(OcNotice(m.problem!, bad: true)),
          OcInset(OcButton(key: const Key('link-retry'), label: m.t('mp.retry'), kind: OcButtonKind.soft, expand: true, onTap: m.load)),
        ],
        // (the code comes first: with a big text size it must not hide below the buttons)
        if (known) ...[
          OcInset(Semantics(header: true, child: Text(m.t('app.devices.approveTitle', {'device': m.name}), style: OcType.title.copyWith(color: p.ink)))),
          if (m.groups.isNotEmpty) OcInset(OcCodeCard(key: const Key('link-code'), groups: m.groups, columns: 3, label: m.t('app.devices.codeLabel'))),
          OcInset(OcRichText(m.raw(m.groups.isEmpty ? 'app.devices.notReady' : 'app.devices.approveText', {'device': m.name}), style: soft)),
        ],
      ],
    );
  }

  @override
  LinkApproveViewModel viewModelBuilder(BuildContext context) => LinkApproveViewModel(id: id);

  @override
  void onViewModelReady(LinkApproveViewModel viewModel) => viewModel.init();
}
