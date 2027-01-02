import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'room_members_viewmodel.dart';

/// E5 Members and requests.
class RoomMembersView extends StackedView<RoomMembersViewModel> {
  const RoomMembersView({super.key, required this.groupId});

  final String groupId;

  @override
  Widget builder(BuildContext context, RoomMembersViewModel m, Widget? child) {
    final p = context.oc;
    final list = switch (m.tab) { 1 => m.requests, 2 => m.invited, _ => m.members };
    Widget trailing(ApiRoomMemberRow r) {
      if (m.busyWith == r.uid) return const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2));
      return switch (m.tab) {
        1 => Row(mainAxisSize: MainAxisSize.min, children: [
            OcChip(label: m.t('rooms.accept'), selected: true, onTap: () => m.act(r, ApiRoomMemberInputAction.accept)),
            const SizedBox(width: 6),
            OcIconButton(icon: Icons.close_rounded, label: m.t('rooms.decline'), size: 36, onTap: () => m.act(r, ApiRoomMemberInputAction.decline)),
          ]),
        2 => OcChip(label: m.t('rooms.cancelInvite'), onTap: () => m.act(r, ApiRoomMemberInputAction.remove)),
        _ => r.uid == m.chat.uid ? const SizedBox.shrink() : Icon(Icons.more_horiz_rounded, color: p.inkSoft),
      };
    }

    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.roomText(m.group?.kind, 'rooms.members'),
      about: m.chat.titleOf(OcRoomIds.group(groupId)),
      headerActions: [OcIconButton(icon: Icons.person_add_outlined, label: m.t('rooms.inviteLabel'), onTap: m.invite)],
      children: [
        OcInset(OcSegmented(
          items: [
            '${m.roomText(m.group?.kind, 'rooms.members')} ${m.members.length}',
            m.requests.isEmpty ? m.t('app.requestsTab') : '${m.t('app.requestsTab')} ${m.requests.length}',
            m.invited.isEmpty ? m.t('app.invitedTab') : '${m.t('app.invitedTab')} ${m.invited.length}',
          ],
          selected: m.tab,
          onSelect: m.setTab,
        )),
        if (m.data == null)
          const SizedBox.shrink()   // (first time only, a moment: no skeleton)
        else if (list.isEmpty)
          Padding(padding: const EdgeInsets.only(top: OcSpace.xl), child: OcEmptyState(icon: Icons.group_outlined, title: m.roomText(m.group?.kind, const ['rooms.noMembers', 'app.noRequestsHere', 'app.noInvited'][m.tab])))
        else
          OcInset(
            OcSurface(
              kind: OcSurfaceKind.card,
              radius: 22,
              child: Column(children: [
                for (var i = 0; i < list.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 72, color: p.line),
                  OcListRow(
                    leading: OcAvatar(name: m.name(list[i].uid), gradient: m.gradient(list[i].uid), photo: m.photo(list[i].uid), online: m.chat.isOnline(list[i].uid), size: 44),
                    title: m.name(list[i].uid),
                    subtitle: m.about(list[i]).isEmpty ? null : m.about(list[i]),
                    subtitleLines: 4,   // (an admin reads every answer)
                    trailing: trailing(list[i]),
                    onTap: m.tab == 0 ? () => m.options(list[i]) : null,
                  ),
                ],
              ]),
            ),
          ),
        OcInset(OcSurface(
          kind: OcSurfaceKind.card,
          radius: 22,
          child: OcListRow(leading: Icon(Icons.link_rounded, color: p.action), title: m.t('rooms.inviteLink'), trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft), onTap: m.inviteLink),
        )),
      ],
    );
  }

  @override
  RoomMembersViewModel viewModelBuilder(BuildContext context) => RoomMembersViewModel(groupId: groupId);

  @override
  void onViewModelReady(RoomMembersViewModel viewModel) => viewModel.load();
}
