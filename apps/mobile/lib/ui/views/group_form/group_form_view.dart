import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'group_form_viewmodel.dart';

/// E3 New group: its picture and name, with the people chosen before (`NewGroupView`) · E4 Group settings.
class GroupFormView extends StackedView<GroupFormViewModel> {
  const GroupFormView({super.key, this.groupId, this.people = const []});

  final String? groupId;
  final List<String> people;

  @override
  Widget builder(BuildContext context, GroupFormViewModel m, Widget? child) {
    final p = context.oc, line = Divider(height: 1, color: p.line);
    final about = [OcRoomDescription(m), OcRoomRules(m)];
    return OcRoomFormPage(
      m: m,
      title: m.t(m.creating ? 'groups.new' : 'app.groupSettings'),
      fields: m.creating ? const [] : about,
      before: people.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: OcSpace.l),
              child: OcChosenPeople(key: const Key('group-people'), chat: m.chat, people: people, title: m.t('rooms.peopleChosen', {'n': people.length})),
            ),
      settings: [
        if (m.creating) ...[const SizedBox(height: OcSpace.l), OcInset(Column(children: [about.first, const SizedBox(height: OcSpace.s), about.last]))],
        OcRoomColours(m),
        OcRoomHowToJoin(m, closed: m.closed),
        OcRoomWhoSees(m, closed: m.closed),
        const SizedBox(height: OcSpace.s),
        OcInset(OcSurface(
          kind: OcSurfaceKind.card,
          radius: 22,
          child: Column(children: [
            if (m.creating) ...[
              OcSwitchRow(
                key: const ValueKey('room.e2ee'),
                title: m.t('rooms.e2ee'),
                hint: m.t(m.e2eeAllowed ? 'rooms.e2eeHint' : 'rooms.e2eeNeeds'),
                value: m.e2ee,
                onChanged: m.e2eeAllowed ? (v) => m.set(() => m.e2ee = v) : null,
              ),
              line,
            ] else if (m.e2ee) ...[
              OcListRow(leading: Icon(Icons.lock_outline_rounded, color: p.action), title: m.t('e2ee.encryptedGroup')),
              line,
            ],
            OcComing(child: m.e2ee ? null : Column(children: [OcRoomPreview(m), line])),
            OcSwitchRow(key: const ValueKey('room.post'), title: m.t('rooms.post'), hint: m.t('rooms.postHint'), value: m.membersPost, onChanged: (v) => m.set(() => m.membersPost = v)),
            line,
            // (who can't write can't send a link either)
            OcComing(
              child: !m.membersPost
                  ? null
                  : Column(children: [
                      OcSwitchRow(key: const ValueKey('room.links'), title: m.t('rooms.links'), hint: m.t('rooms.linksHint'), value: m.membersLink, onChanged: (v) => m.set(() => m.membersLink = v)),
                      line,
                    ]),
            ),
            OcSwitchRow(key: const ValueKey('room.contact'), title: m.t('rooms.meet'), hint: m.t(m.shows ? 'rooms.meetShown' : 'rooms.meetHint'), value: m.contact, onChanged: (v) => m.set(() => m.contact = v)),
            line,
            OcRoomForwarding(m),
          ]),
        )),
        OcRoomQuestions(m),
        OcRoomWords(m),
      ],
    );
  }

  @override
  GroupFormViewModel viewModelBuilder(BuildContext context) => GroupFormViewModel(groupId: groupId, people: people);
}
