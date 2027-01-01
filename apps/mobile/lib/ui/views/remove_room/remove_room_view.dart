import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/api/generated/api_models.g.dart';
import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'remove_room_viewmodel.dart';

/// E9 Archive or delete a room.
class RemoveRoomView extends StackedView<RemoveRoomViewModel> {
  const RemoveRoomView({super.key, required this.groupId});

  final String groupId;

  @override
  Widget builder(BuildContext context, RemoveRoomViewModel m, Widget? child) => OcPage(
        wrong: m.wrong,
        back: () => Navigator.of(context).maybePop(),
        backLabel: m.t('app.back'),
        title: m.t('app.dangerZone'),
        about: m.name,
        gap: OcSpace.m,
        actions: [
          OcButton(
            label: m.deleting ? m.t('rooms.delete') : m.t('rooms.archive'),
            kind: m.deleting ? OcButtonKind.danger : OcButtonKind.main,
            busy: m.isBusy,
            onTap: m.deleting && !m.nameMatches ? null : m.go,
            expand: true,
          ),
        ],
        children: [
          OcInset(OcChoiceCard(title: m.t('rooms.archive'), hint: m.t('app.archiveWhat'), selected: !m.deleting, onTap: () => m.pick(ApiRoomRemoveInputMode.archive))),
          Column(children: [
            OcInset(OcChoiceCard(title: m.t('rooms.delete'), hint: m.roomText(m.kind, 'app.deleteHint'), selected: m.deleting, danger: true, onTap: () => m.pick(ApiRoomRemoveInputMode.delete))),
            OcComing(child: !m.deleting ? null : Padding(padding: const EdgeInsets.only(top: OcSpace.m), child: OcInset(OcTextField(controller: m.field('name'), label: m.roomText(m.kind, 'app.typeName'), hint: m.name)))),
          ]),
        ],
      );

  @override
  RemoveRoomViewModel viewModelBuilder(BuildContext context) => RemoveRoomViewModel(groupId: groupId);
}
