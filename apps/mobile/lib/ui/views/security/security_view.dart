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
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final (i, r) in rows.indexed) ...[if (i > 0) Divider(height: 1, indent: 58, color: p.line), r]]),
        ));
    Widget section(String title, List<Widget> rows, {String? footer}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OcSectionTitle(title),
          if (rows.isNotEmpty) card(rows),
          if (footer != null) OcInset(Padding(padding: const EdgeInsets.only(top: OcSpace.xs), child: Text(footer, style: OcType.meta.copyWith(color: p.inkSoft)))),
        ]);
    final current = m.current;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.security.title'),
      children: [
        if (m.loadError != null) OcInset(OcButton(key: const Key('security-retry'), label: m.t('mp.retry'), kind: OcButtonKind.soft, expand: true, onTap: m.load)),
        if (!m.loaded && m.loadError == null) OcSkeleton(label: m.t('md.loading'), child: const Column(children: [OcSkeletonRow(), OcSkeletonRow()])),
        if (m.loaded) ...[
          section(
            m.t('app.security.signIn'),
            [
              OcListRow(
                key: const Key('security-two-step'),
                leading: Icon(Icons.password_rounded, color: p.action),
                title: m.t('auth.twoStepTitle'),
                subtitle: m.hint ?? m.t('app.security.twoStepAbout'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(m.twoStepValue, style: OcType.meta.copyWith(color: p.inkSoft)),
                  Icon(Icons.chevron_right_rounded, color: p.inkSoft),
                ]),
                onTap: m.twoStepScreen,
              ),
              if (m.resetNotice != null)
                OcListRow(key: const Key('security-stop-reset'), leading: Icon(Icons.front_hand_outlined, color: p.bad), title: m.t('app.security.resetStop'), danger: true, onTap: m.stopReset),
            ],
            footer: m.resetNotice,
          ),
          section(
            m.t('app.security.device'),
            [
              if (current != null)
                OcListRow(
                  key: const Key('security-current'),
                  leading: Icon(_icon(m, current.name, phone: m.isPhone(current)), color: p.action),
                  title: m.deviceTitle(current),
                  subtitle: m.deviceLine(current, here: true),
                  subtitleLines: 2,
                  bold: true,
                ),
            ],
            footer: m.linked ? m.t('app.devices.linkedHere') : null,
          ),
          if (m.others.isNotEmpty || !m.linked)
            section(
              m.t('app.devices.others'),
              [
                for (final d in m.others)
                  OcListRow(
                    key: Key('security-other-${d.id}'),
                    leading: Icon(_icon(m, d.name), color: p.action),
                    title: m.otherTitle(d),
                    subtitle: m.otherLine(d),
                    subtitleLines: 2,
                    bold: d.waiting,
                    trailing: m.linked ? null : Icon(d.waiting ? Icons.chevron_right_rounded : Icons.logout_rounded, color: p.inkSoft),
                    onTap: m.linked ? null : () => m.other(d),
                  ),
              ],
              footer: m.linked ? null : m.t('app.devices.how', {'n': m.devices.max}),
            ),
          if (m.earlier.isNotEmpty)
            section(m.t('app.security.earlier'), [
              for (final d in m.earlier)
                OcListRow(
                  leading: Icon(_icon(m, d.name, phone: m.isPhone(d)), color: p.inkSoft),
                  title: m.deviceTitle(d),
                  subtitle: m.deviceLine(d),
                  subtitleLines: 2,
                ),
            ]),
        ],
        section(m.t('app.security.danger'), [
          OcListRow(key: const Key('security-delete'), leading: Icon(Icons.delete_outline_rounded, color: p.bad), title: m.t('app.deleteAccount'), danger: true, onTap: m.deleteAccount),
        ]),
        const SizedBox(height: OcSpace.xl),
      ],
    );
  }

  static IconData _icon(SecurityViewModel m, String name, {bool phone = true}) => !phone
      ? Icons.computer_rounded
      : m.isTablet(name)
          ? Icons.tablet_mac_rounded
          : Icons.smartphone_rounded;

  @override
  SecurityViewModel viewModelBuilder(BuildContext context) => SecurityViewModel();

  @override
  void onViewModelReady(SecurityViewModel viewModel) => viewModel.load();
}
