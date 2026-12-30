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
    Widget card(Widget child) => OcInset(OcSurface(kind: OcSurfaceKind.card, radius: 22, child: child), margin: OcSpace.l);
    Widget action(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: OcPressable(
            onTap: onTap,
            label: label,
            child: OcSurface(
              kind: OcSurfaceKind.card,
              radius: 18,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: ExcludeSemantics(
                child: Column(children: [
                  Icon(icon, color: p.action, size: 22),
                  const SizedBox(height: 4),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: OcType.tiny.copyWith(color: p.ink))),
                ]),
              ),
            ),
          ),
        );
    final actions = <Widget>[
      if (m.admin) action(Icons.person_add_alt_rounded, m.t('rooms.inviteLabel'), m.invite),
      if (m.admin) action(Icons.link_rounded, m.t('rooms.inviteLink'), m.inviteLink),
      if (m.admin) action(Icons.tune_rounded, m.t('app.settingsTitle'), m.manage),
    ];
    return OcPage(
      back: m.back,
      backLabel: m.t('app.back'),
      top: OcSpace.l,
      gap: OcSpace.l,
      actions: [
        if (!m.member && !m.admin)
          OcButton(label: m.requested ? m.t('groups.requestedShort') : m.joinLabel, busy: m.isBusy, onTap: m.requested ? null : m.join, expand: true),
      ],
      children: [
        Center(
          // (a tap opens the photo; without one the picture is not a button, so it is not faded like one)
          child: m.photo == null
              ? OcAvatar(name: m.name, gradient: m.gradient, size: 100)
              : OcPressable(onTap: m.openPhoto, label: m.t('rooms.photoView'), child: OcMediaSpot(spots: m.spots, id: OcOnePhoto.id, corners: BorderRadius.circular(50), child: OcAvatar(name: m.name, gradient: m.gradient, photo: m.photo, size: 100))),
        ),
        Column(children: [
          Semantics(header: true, child: Text(m.name, textAlign: TextAlign.center, style: OcType.title.copyWith(color: p.ink))),
          const SizedBox(height: 4),
          Text('${m.subtitle} · ${m.howToJoin}', textAlign: TextAlign.center, style: OcType.meta.copyWith(color: p.inkSoft)),
          if (m.encrypted) ...[
            const SizedBox(height: 6),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.lock_outline_rounded, size: 14, color: p.inkSoft),
              const SizedBox(width: 4),
              Text(m.t('e2ee.encryptedGroup'), style: OcType.meta.copyWith(color: p.inkSoft)),
            ]),
          ],
          if (m.owner || m.admin) ...[
            const SizedBox(height: 6),
            Text(m.owner ? m.t('rooms.youOwn') : m.t('rooms.youAdmin'), style: OcType.label.copyWith(color: p.action)),
          ],
        ]),
        if (actions.isNotEmpty) OcInset(Row(children: [for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: OcSpace.s), actions[i]]]), margin: OcSpace.l),
        if (m.description.isNotEmpty || m.rules.isNotEmpty)
          card(Padding(
            padding: const EdgeInsets.all(OcSpace.l),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (m.description.isNotEmpty) Text(m.description, style: OcType.body.copyWith(height: 1.45, color: p.ink)),
              if (m.description.isNotEmpty && m.rules.isNotEmpty) const SizedBox(height: OcSpace.m),
              if (m.rules.isNotEmpty) ...[
                Text(m.t('groups.rulesTitle'), style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: p.inkSoft)),
                const SizedBox(height: 4),
                Text(m.rules, style: OcType.body.copyWith(height: 1.45, color: p.ink)),
              ],
            ]),
          )),
        if (m.member)
          card(Column(children: [
            OcSwitchRow(title: m.t('app.muteGroup'), value: m.muted, onChanged: m.isBusy ? null : m.setMuted),
            Divider(height: 1, color: p.line),
            OcListRow(key: const Key('group-wallpaper'), leading: Icon(Icons.wallpaper_rounded, color: p.ink), title: m.t('app.themeWall'), trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft), onTap: m.openWallpaper),
            if (m.canTranslate) ...[
              Divider(height: 1, color: p.line),
              OcListRow(key: const Key('group-translate'), leading: Icon(Icons.translate_rounded, color: p.ink), title: m.t('tr.chat'), subtitle: m.translated, trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft), onTap: m.openTranslate),
            ],
            if (m.showTimer) ...[
              Divider(height: 1, color: p.line),
              OcListRow(key: const Key('group-timer'), leading: Icon(Icons.timer_outlined, color: p.ink), title: m.t('timer.title'), subtitle: m.timer, trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft), onTap: m.openTimer),
            ],
            if (m.hasQuestions) ...[Divider(height: 1, color: p.line), OcListRow(leading: Icon(Icons.list_alt_rounded, color: p.ink), title: m.t('app.answersTitle'), trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft), onTap: m.answers)],
          ])),
        if (m.members.isNotEmpty) ...[
          OcSectionTitle(m.t('rooms.members'), action: m.admin ? OcTextLink(label: m.t('gi.manage'), onTap: m.manageMembers) : null),
          card(Column(children: [
            for (var i = 0; i < m.members.length && i < 50; i++) ...[
              if (i > 0) Divider(height: 1, indent: 72, color: p.line),
              OcListRow(
                leading: OcAvatar(name: m.chat.realName(m.members[i].uid), gradient: m.chat.profiles[m.members[i].uid]?.gradient, photo: m.photoOf(m.members[i].uid), online: m.chat.isOnline(m.members[i].uid), size: 40),
                title: m.chat.realName(m.members[i].uid),
                subtitle: m.roleOf(m.members[i]).isEmpty ? null : m.roleOf(m.members[i]),
                onTap: m.members[i].uid == m.chat.uid ? null : () => m.openPerson(m.members[i].uid),
              ),
            ],
          ])),
          if (m.membersHidden)
            OcInset(Text(m.t('groups.membersHidden'), key: const Key('members-hidden'), style: OcType.meta.copyWith(color: p.inkSoft))),
        ],
        if (m.member && !m.owner && !m.chat.canEdit)
          card(OcListRow(leading: Icon(Icons.logout_rounded, color: p.bad), title: m.t('groups.leave'), danger: true, onTap: m.isBusy ? null : m.leave)),
      ],
    );
  }

  @override
  GroupInfoViewModel viewModelBuilder(BuildContext context) => GroupInfoViewModel(groupId: groupId);

  @override
  void onViewModelReady(GroupInfoViewModel viewModel) => viewModel.load();
}
