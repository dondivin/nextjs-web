import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'security_code_viewmodel.dart';

/// Security code comparison page for a private chat.
class SecurityCodeView extends StackedView<SecurityCodeViewModel> {
  const SecurityCodeView({super.key, required this.uid});

  final String uid;

  @override
  void onViewModelReady(SecurityCodeViewModel viewModel) => viewModel.init();

  @override
  Widget builder(BuildContext context, SecurityCodeViewModel m, Widget? child) {
    final p = context.oc;
    final groups = m.groups;
    return OcPage(
      title: m.t('e2ee.securityCode'),
      back: m.close,
      backLabel: m.t('app.back'),
      top: OcSpace.l,
      gap: OcSpace.l,
      children: [
        Center(
          child: OcChange.pop(value: m.verified, child: Icon(m.verified ? Icons.verified_user_outlined : Icons.lock_outline_rounded, size: 48, color: m.verified ? p.ok : p.action)),
        ),
        Text(m.name, textAlign: TextAlign.center, style: OcType.heading.copyWith(color: p.ink)),
        if (m.loading)
          OcInset(OcCodeWaiting(text: m.t('md.loading')))
        else if (groups.isNotEmpty)
          OcInset(OcCodeCard(groups: groups)),
        if (!m.loading)
          OcInset(Text(m.t(groups.isEmpty ? 'e2ee.noCode' : 'e2ee.compare', {'name': m.name}), key: const Key('code-what'), textAlign: TextAlign.center, style: OcType.body.copyWith(height: 1.45, color: p.inkSoft))),
        if (!m.loading && groups.isNotEmpty)
          OcInset(OcButton(
            label: m.verified ? m.t('e2ee.verified') : m.t('e2ee.markVerified'),
            icon: m.verified ? Icons.check_circle_outline_rounded : Icons.verified_user_outlined,
            kind: m.verified ? OcButtonKind.soft : OcButtonKind.main,
            onTap: m.toggleVerified,
          )),
      ],
    );
  }

  @override
  SecurityCodeViewModel viewModelBuilder(BuildContext context) => SecurityCodeViewModel(uid: uid);
}
