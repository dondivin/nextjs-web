import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'security_viewmodel.dart';

/// J10 Security (V2-Security): two-step password, where the account is signed in, danger zone.
class SecurityView extends StackedView<SecurityViewModel> {
  const SecurityView({super.key});

  @override
  Widget builder(BuildContext context, SecurityViewModel m, Widget? child) {
    final p = context.oc;
    Widget card(List<Widget> rows) => OcInset(OcSurface(
          kind: OcSurfaceKind.card,
          radius: OcShapes.cardRadius,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
        ));
    Widget section(String title, List<Widget> rows, {String? footer}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OcSectionTitle(title),
          card(rows),
          if (footer != null) OcInset(Padding(padding: const EdgeInsets.only(top: OcSpace.xs), child: Text(footer, style: OcType.meta.copyWith(color: p.inkSoft)))),
        ]);
    final current = m.current;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.security.title'),
      children: [
        if (m.loadError != null) OcInset(OcButton(key: const Key('security-retry'), label: m.t('mp.retry'), kind: OcButtonKind.soft, expand: true, onTap: m.load)),
        if (m.resetNotice != null)
          OcInset(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OcNotice(text: m.resetNotice!),
            const SizedBox(height: OcSpace.s),
            OcButton(key: const Key('security-stop-reset'), label: m.t('app.security.resetStop'), kind: OcButtonKind.soft, expand: true, onTap: m.stopReset),
          ])),
        if (!m.loaded && m.loadError == null) OcSkeleton(label: m.t('md.loading'), child: const Column(children: [OcSkeletonRow(), OcSkeletonRow()])),
        if (m.loaded) ...[
          section(
            m.t('app.security.signIn'),
            [
              OcListRow(
                key: const Key('security-two-step'),
                leading: Icon(Icons.password_rounded, color: p.ink),
                title: m.t('auth.twoStepTitle'),
                subtitle: m.hint ?? m.t('app.security.twoStepAbout'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(m.twoStepValue, style: OcType.meta.copyWith(color: p.inkSoft)),
                  Icon(Icons.chevron_right_rounded, color: p.inkSoft),
                ]),
                onTap: m.twoStepScreen,
              ),
            ],
          ),
          section(
            m.t('app.security.device'),
            [
              if (current != null)
                OcListRow(
                  key: const Key('security-current'),
                  leading: Icon(m.isPhone(current) ? Icons.smartphone_rounded : Icons.computer_rounded, color: p.ink),
                  title: m.deviceTitle(current),
                  subtitle: m.deviceLine(current, here: true),
                  bold: true,
                ),
            ],
            footer: m.t('app.security.oneDevice'),
          ),
          if (m.earlier.isNotEmpty)
            section(m.t('app.security.earlier'), [
              for (final d in m.earlier)
                OcListRow(
                  leading: Icon(m.isPhone(d) ? Icons.smartphone_rounded : Icons.computer_rounded, color: p.inkSoft),
                  title: m.deviceTitle(d),
                  subtitle: m.deviceLine(d),
                ),
            ]),
        ],
        section(m.t('app.security.danger'), [
          OcListRow(
            leading: Icon(Icons.person_off_outlined, color: p.ink),
            title: m.t('app.blockedTitle'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (m.blocked > 0) Text('${m.blocked}', style: OcType.meta.copyWith(color: p.inkSoft)),
              Icon(Icons.chevron_right_rounded, color: p.inkSoft),
            ]),
            onTap: m.blockedScreen,
          ),
          OcListRow(key: const Key('security-delete'), leading: Icon(Icons.delete_outline_rounded, color: p.bad), title: m.t('app.deleteAccount'), danger: true, onTap: m.deleteAccount),
        ]),
        const SizedBox(height: OcSpace.xl),
      ],
    );
  }

  @override
  SecurityViewModel viewModelBuilder(BuildContext context) => SecurityViewModel();

  @override
  void onViewModelReady(SecurityViewModel viewModel) => viewModel.load();
}
