import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'invite_people_viewmodel.dart';

/// E6 Invite people.
class InvitePeopleView extends StackedView<InvitePeopleViewModel> {
  const InvitePeopleView({super.key, required this.groupId});

  final String groupId;

  @override
  Widget builder(BuildContext context, InvitePeopleViewModel m, Widget? child) {
    final p = context.oc;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.invitePeople'),
      children: [
        OcInset(OcSearchField(controller: m.query, hint: m.t('rooms.invitePh'), onChanged: m.changed, autofocus: true, clearLabel: m.t('app.search.clear'))),
        if (m.query.text.trim().length < 2)
          OcInset(Text(m.t('app.inviteHint'), style: OcType.meta.copyWith(color: p.inkSoft)))
        else if (m.searching)
          const OcSkeleton(child: Column(children: [OcSkeletonRow(), OcSkeletonRow()]))
        else if (m.people.isEmpty)
          OcInset(Text(m.t('people.noResults'), style: OcType.meta.copyWith(color: p.inkSoft)))
        else
          OcInset(
            OcSurface(
              kind: OcSurfaceKind.card,
              radius: 22,
              child: Column(children: [
                for (var i = 0; i < m.people.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 72, color: p.line),
                  OcListRow(
                    leading: OcAvatar(name: m.people[i].name, gradient: m.people[i].gradient ?? m.people[i].color, photo: m.photo(m.people[i]), size: 44),
                    title: m.people[i].name,
                    trailing: m.busyWith == m.people[i].uid
                        ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
                        : m.invited.contains(m.people[i].uid)
                            ? Icon(Icons.check_circle_rounded, color: p.ok)
                            : OcChip(label: m.t('rooms.invite'), selected: true, onTap: () => m.invite(m.people[i])),
                  ),
                ],
              ]),
            ),
            margin: OcSpace.l,
          ),
      ],
    );
  }

  @override
  InvitePeopleViewModel viewModelBuilder(BuildContext context) => InvitePeopleViewModel(groupId: groupId);
}
