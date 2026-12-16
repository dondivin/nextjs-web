import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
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
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: (m.verified ? p.ok : p.action).withValues(alpha: .14), shape: BoxShape.circle),
            child: Icon(m.verified ? Icons.verified_user_rounded : Icons.lock_outline_rounded, size: 30, color: m.verified ? p.ok : p.action),
          ),
        ),
        Text(m.name, textAlign: TextAlign.center, style: OcType.title.copyWith(fontSize: 22, color: p.ink)),
        if (m.loading)
          const Center(child: Padding(padding: EdgeInsets.all(OcSpace.xl), child: CircularProgressIndicator()))
        else if (groups.isNotEmpty)
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            padding: const EdgeInsets.all(OcSpace.l),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: OcSpace.m,
              runSpacing: OcSpace.s,
              children: [
                for (final g in groups)
                  Text(
                    g,
                    style: OcType.body.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: p.ink,
                    ),
                  ),
              ],
            ),
          )),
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
