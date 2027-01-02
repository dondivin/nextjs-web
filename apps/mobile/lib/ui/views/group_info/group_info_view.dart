import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/oc_gallery.dart';
import '../../common/oc_media_spots.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'group_info_viewmodel.dart';

/// E1 Group info.
class GroupInfoView extends StackedView<GroupInfoViewModel> {
  const GroupInfoView({super.key, required this.groupId});

  final String groupId;

  @override
  Widget builder(BuildContext context, GroupInfoViewModel m, Widget? child) {
    final p = context.oc;
    Widget card(Widget child) => OcInset(OcSurface(kind: OcSurfaceKind.card, radius: 22, child: child));
    final actions = [
      if (m.member) OcPageAction(key: const Key('group-message'), icon: Icons.chat_bubble_outline_rounded, label: m.t('pm.message'), onTap: m.openChat),
      if (m.member && !m.admin) OcPageAction(key: const Key('group-search'), icon: Icons.search_rounded, label: m.t('person.search'), onTap: m.searchChat),
      if (m.admin) ...[
        OcPageAction(icon: Icons.person_add_outlined, label: m.t('rooms.invite'), onTap: m.invite),
        OcPageAction(icon: Icons.link_rounded, label: m.t('app.linkShort'), onTap: m.inviteLink),
        OcPageAction(icon: Icons.tune_rounded, label: m.t('app.settingsTitle'), onTap: m.manage),
      ],
    ];
    return OcPage(
      back: m.back,
      backLabel: m.t('app.back'),
      top: OcSpace.l,
      gap: OcSpace.l,
      actions: [
        if (!m.member && !m.admin)
          OcButton(label: m.requested ? m.t('groups.requestedShort') : m.joinLabel, busy: m.isBusy, onTap: m.requested ? null : m.join, expand: true),
        if (m.invited) OcButton(key: const Key('group-decline'), label: m.t('groups.decline'), kind: OcButtonKind.soft, onTap: m.isBusy ? null : m.decline, expand: true),
      ],
      children: [
        OcGroupHead(
          // (a tap opens the photo; without one the picture is not a button, so it is not faded like one)
          under: !m.admin ? null : OcTextLink(key: const Key('group-photo'), label: m.t(m.photo == null ? 'rooms.photoAdd' : 'rooms.photoChange'), onTap: m.photoBusy ? null : m.changePhoto),
          busy: m.photoBusy,
          picture: m.photo == null
              ? OcAvatar(name: m.name, gradient: m.gradient, size: 100)
              : OcPressable(onTap: m.openPhoto, label: m.t('rooms.photoView'), child: OcMediaSpot(spots: m.spots, id: OcOnePhoto.id, corners: BorderRadius.circular(50), child: OcAvatar(name: m.name, gradient: m.gradient, photo: m.photo, size: 100))),
          name: m.name,
          line: '${m.subtitle} · ${m.howToJoin}',
          encrypted: m.encrypted ? m.t('e2ee.encryptedGroup') : null,
          role: m.owner ? m.word('rooms.youOwn') : m.admin ? m.word('rooms.youAdmin') : null,
        ),
        if (actions.isNotEmpty) OcInset(OcPageActions(actions)),
        if (m.description.isNotEmpty || m.rules.isNotEmpty) OcGroupWords(description: m.description, rules: m.rules, rulesTitle: m.word('groups.rulesTitle')),
        if (m.member)
          card(Column(children: [
            OcListRow(
              key: const Key('group-mute'),
              leading: Icon(m.muted ? Icons.notifications_off_outlined : Icons.notifications_none_rounded, color: p.action),
              title: m.t('push.muteGroup'),
              trailing: OcSwitch(value: m.muted, onChanged: m.isBusy ? null : m.setMuted, label: m.t('push.muteGroup')),
              onTap: m.isBusy ? null : () => m.setMuted(!m.muted),
            ),
            Divider(height: 1, indent: 56, color: p.line),
            OcListRow(key: const Key('group-wallpaper'), leading: Icon(Icons.wallpaper_rounded, color: p.action), title: m.t('app.themeWall'), trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft), onTap: m.openWallpaper),
            if (m.canTranslate) ...[
              Divider(height: 1, indent: 56, color: p.line),
              OcListRow(key: const Key('group-translate'), leading: Icon(Icons.translate_rounded, color: p.action), title: m.t('tr.chat'), subtitle: m.translated, trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft), onTap: m.openTranslate),
            ],
            if (m.showTimer) ...[
              Divider(height: 1, indent: 56, color: p.line),
              OcListRow(key: const Key('group-timer'), leading: Icon(Icons.timer_outlined, color: p.action), title: m.t('timer.title'), subtitle: m.timer, trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft), onTap: m.openTimer),
            ],
            if (m.hasQuestions) ...[Divider(height: 1, indent: 56, color: p.line), OcListRow(leading: Icon(Icons.list_alt_rounded, color: p.action), title: m.t('app.answersTitle'), trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft), onTap: m.answers)],
          ])),
        if (m.members.isNotEmpty) ...[
          OcSectionTitle(m.word('rooms.members'), action: m.admin ? OcTextLink(label: m.t('gi.manage'), onTap: m.manageMembers) : null),
          card(Column(children: [
            for (var i = 0; i < m.members.length && i < 50; i++) ...[
              if (i > 0) Divider(height: 1, indent: 72, color: p.line),
              OcListRow(
                leading: OcAvatar(name: m.chat.realName(m.members[i].uid), gradient: m.chat.profiles[m.members[i].uid]?.gradient, photo: m.photoOf(m.members[i].uid), online: m.chat.isOnline(m.members[i].uid), size: 40),
                title: m.chat.realName(m.members[i].uid),
                tags: OcTag.answers(m.badges(m.members[i].uid)),
                subtitle: m.roleOf(m.members[i]).isEmpty ? null : m.roleOf(m.members[i]),
                onTap: m.members[i].uid == m.chat.uid ? null : () => m.openPerson(m.members[i].uid),
              ),
            ],
          ])),
          if (m.membersHidden)
            OcInset(Text(m.word('groups.membersHidden'), key: const Key('members-hidden'), style: OcType.meta.copyWith(color: p.inkSoft))),
        ],
        if (m.member && !m.owner && !m.chat.canEdit)
          card(OcListRow(leading: Icon(Icons.logout_rounded, color: p.bad), title: m.word('groups.leave'), danger: true, onTap: m.isBusy ? null : m.leave)),
      ],
    );
  }

  @override
  GroupInfoViewModel viewModelBuilder(BuildContext context) => GroupInfoViewModel(groupId: groupId);

  @override
  void onViewModelReady(GroupInfoViewModel viewModel) => viewModel.load();
}
