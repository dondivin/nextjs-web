import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/api/generated/api_models.g.dart';
import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'reset_status_viewmodel.dart';

/// A7 Reset status · A7d declined · A7x expired: one screen, the texts change.
class ResetStatusView extends StackedView<ResetStatusViewModel> {
  const ResetStatusView({super.key});

  @override
  Widget builder(BuildContext context, ResetStatusViewModel m, Widget? child) {
    final (icon, title, body) = switch (m.status) {
      ApiResetStatusResultStatus.denied => (Icons.person_off_outlined, m.t('auth.reset.deniedTitle'), m.t('auth.reset.deniedBody')),
      ApiResetStatusResultStatus.expired => (Icons.schedule_rounded, m.t('auth.reset.expiredTitle'), m.t('auth.reset.expiredBody')),
      _ => (Icons.mail_outline_rounded, m.t('auth.reset.waitTitle'), m.t('auth.reset.waitBody', {'email': m.email})),
    };
    return OcPage(
      back: m.ok,
      backLabel: m.t('app.back'),
      top: OcSpace.xxxl,
      gap: OcSpace.xl,
      actions: m.waiting
          ? [
              OcButton(label: m.t('auth.reset.ok'), onTap: m.ok, expand: true),
              OcButton(label: m.t('auth.reset.cancel'), kind: OcButtonKind.plain, onTap: m.cancel, expand: true),
            ]
          : [
              OcButton(label: m.t('auth.reset.again'), onTap: m.again, expand: true),
              OcButton(label: m.t('auth.reset.ok'), kind: OcButtonKind.plain, onTap: m.ok, expand: true),
            ],
      children: [
        Center(child: OcStatusIcon(icon: icon, waiting: m.waiting)),
        OcScreenTitle(title: title, intro: body, center: !m.waiting),
        if (m.notice != null) OcInset(OcNotice(text: m.notice!)),
        if (m.waiting)
          OcInset(OcInfoCard(lines: [
            OcInfoLine(m.t('app.reset.askedAt'), m.askedAt),
            OcInfoLine(m.t('app.reset.status'), m.t('app.reset.pending'), highlight: true),
          ]), margin: OcSpace.l),
      ],
    );
  }

  @override
  ResetStatusViewModel viewModelBuilder(BuildContext context) => ResetStatusViewModel();

  @override
  void onViewModelReady(ResetStatusViewModel viewModel) => viewModel.open();
}
