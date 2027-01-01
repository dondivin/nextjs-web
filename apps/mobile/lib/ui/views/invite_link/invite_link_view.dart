import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'invite_link_viewmodel.dart';

/// E7 Invite link.
class InviteLinkView extends StackedView<InviteLinkViewModel> {
  const InviteLinkView({super.key, required this.groupId});

  final String groupId;

  @override
  Widget builder(BuildContext context, InviteLinkViewModel m, Widget? child) {
    final p = context.oc;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.inviteLinkTitle'),
      about: m.name,
      actions: [
        if (m.loaded && m.token == null) OcButton(label: m.t('rooms.inviteLinkCreate'), icon: Icons.link_rounded, busy: m.isBusy, onTap: m.create, expand: true),
        if (m.url != null) OcButton(label: m.copied ? m.t('rooms.linkCopied') : m.t('rooms.copy'), icon: m.copied ? Icons.check_rounded : Icons.copy_rounded, onTap: m.copy, expand: true),
      ],
      children: [
        // (without a link, the page says what one does instead)
        if (m.token != null) OcInset(Text(m.roomText(m.kind, 'rooms.inviteLinkHint'), style: OcType.body.copyWith(height: 1.45, color: p.inkSoft))),
        if (!m.loaded)
          const SizedBox.shrink()   // (first time only, a moment: no skeleton)
        else if (m.token == null)
          OcInset(Text(m.roomText(m.kind, 'rooms.inviteLinkNone'), style: OcType.body.copyWith(color: p.inkSoft)))
        else ...[
          if (m.url == null)
            OcInset(OcNotice(m.t('app.noLink')))
          else
            OcInset(OcSurface(
              kind: OcSurfaceKind.card,
              radius: 22,
              padding: const EdgeInsets.all(OcSpace.l),
              child: SelectableText(m.url!, style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: p.action)),
            )),
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            child: Column(children: [
              OcListRow(leading: Icon(Icons.refresh_rounded, color: p.action), title: m.t('rooms.inviteLinkReset'), onTap: m.isBusy ? null : m.reset),
              Divider(height: 1, color: p.line),
              OcListRow(leading: Icon(Icons.link_off_rounded, color: p.bad), title: m.t('rooms.inviteLinkOff'), danger: true, onTap: m.isBusy ? null : m.off),
            ]),
          )),
        ],
      ],
    );
  }

  @override
  InviteLinkViewModel viewModelBuilder(BuildContext context) => InviteLinkViewModel(groupId: groupId);

  @override
  void onViewModelReady(InviteLinkViewModel viewModel) => viewModel.load();
}
