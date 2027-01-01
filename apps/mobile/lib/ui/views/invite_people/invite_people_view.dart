import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../models/chat_room.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'invite_people_viewmodel.dart';

/// E6 Invite people.
class InvitePeopleView extends StackedView<InvitePeopleViewModel> {
  const InvitePeopleView({super.key, required this.groupId});

  final String groupId;

  @override
  Widget builder(BuildContext context, InvitePeopleViewModel m, Widget? child) {
    final p = context.oc, list = m.shown;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.invitePeople'),
      about: m.chat.titleOf(OcRoomIds.group(groupId)),
      children: [
        OcInset(OcSearchField(controller: m.query, hint: m.t('rooms.invitePh'), onChanged: m.changed, clearLabel: m.t('app.search.clear'))),
        OcInset(Text(m.roomText(m.chat.groupOf(OcRoomIds.group(groupId))?.kind, 'app.inviteHow'), style: OcType.meta.copyWith(color: p.inkSoft))),
        if (m.finding && m.searching)
          const OcSkeleton(child: Column(children: [OcSkeletonRow(), OcSkeletonRow()]))
        else if (list.isEmpty && m.finding)
          OcInset(Text(m.t('people.noResults'), style: OcType.body.copyWith(color: p.ink)))
        else if (list.isNotEmpty)
          OcInset(
            OcSurface(
              kind: OcSurfaceKind.card,
              radius: 22,
              child: Column(children: [
                for (final (i, x) in list.indexed) ...[
                  if (i > 0) Divider(height: 1, indent: 72, color: p.line),
                  OcListRow(
                    leading: OcAvatar(name: x.picture.name, gradient: x.picture.gradient, photo: x.picture.photo, online: x.picture.online, size: 44),
                    title: x.picture.name,
                    trailing: m.busyWith == x.uid
                        ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
                        : m.invited.contains(x.uid)
                            ? Icon(Icons.check_circle_rounded, color: p.ok)
                            : OcChip(label: m.t('rooms.invite'), selected: true, onTap: () => m.invite(x.uid)),
                  ),
                ],
              ]),
            ),
          ),
      ],
    );
  }

  @override
  InvitePeopleViewModel viewModelBuilder(BuildContext context) => InvitePeopleViewModel(groupId: groupId);

  @override
  void onViewModelReady(InvitePeopleViewModel viewModel) => viewModel.load();
}
