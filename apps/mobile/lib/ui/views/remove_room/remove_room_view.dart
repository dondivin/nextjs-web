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
        back: () => Navigator.of(context).maybePop(),
        backLabel: m.t('app.back'),
        title: m.t('app.dangerZone'),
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
          if (m.notice != null) OcInset(OcNotice(text: m.notice!)),
          OcInset(OcChoiceCard(title: m.t('rooms.archive'), hint: m.t('app.archiveHint'), selected: !m.deleting, onTap: () => m.pick(ApiRoomRemoveInputMode.archive))),
          OcInset(OcChoiceCard(title: m.t('rooms.delete'), hint: m.t('app.deleteHint'), selected: m.deleting, danger: true, onTap: () => m.pick(ApiRoomRemoveInputMode.delete))),
          if (m.deleting) OcInset(OcTextField(controller: m.field('name'), label: m.t('app.typeName'), hint: m.name)),
        ],
      );

  @override
  RemoveRoomViewModel viewModelBuilder(BuildContext context) => RemoveRoomViewModel(groupId: groupId);
}
