import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'delete_account_viewmodel.dart';

/// J5 Delete account: "This can't be undone" with what goes in plain lines, a break instead, type DELETE, the red button.
class DeleteAccountView extends StackedView<DeleteAccountViewModel> {
  const DeleteAccountView({super.key});

  @override
  Widget builder(BuildContext context, DeleteAccountViewModel m, Widget? child) {
    final p = context.oc;
    Widget line(String text) => Padding(
          padding: const EdgeInsets.only(top: OcSpace.s),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 18, child: ExcludeSemantics(child: Text('•', style: OcType.body.copyWith(color: p.inkSoft)))),
            Expanded(child: Text(text, style: OcType.body.copyWith(color: p.inkSoft))),
          ]),
        );
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.deleteAccount'),
      actions: [
        OcButton(key: const Key('delete-account'), label: m.t('app.deleteButton'), kind: OcButtonKind.danger, busy: m.isBusy, expand: true, onTap: m.ready ? m.delete : null),
      ],
      children: [
        OcInset(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(m.t('app.deleteWarn'), style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: p.bad))),
          line(m.t('app.deleteLine1')),
          line(m.t('app.deleteLine2')),
          line(m.t('app.deleteLine3')),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OcSectionTitle(m.t('app.beforeYouGo')),
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: OcShapes.cardRadius,
            child: OcListRow(
              leading: Icon(Icons.dark_mode_outlined, color: p.action),
              title: m.t('app.breakInstead'),
              subtitle: m.t('app.breakInsteadHint'),
              trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft),
              onTap: m.takeBreak,
            ),
          )),
        ]),
        OcInset(OcTextField(key: const Key('delete-confirm'), controller: m.confirm, label: m.t('app.typeDelete'), hint: DeleteAccountViewModel.word, onChanged: m.typed)),
      ],
    );
  }

  @override
  DeleteAccountViewModel viewModelBuilder(BuildContext context) => DeleteAccountViewModel();
}
