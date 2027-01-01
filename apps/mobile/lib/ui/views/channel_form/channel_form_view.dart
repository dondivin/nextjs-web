import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'channel_form_viewmodel.dart';

/// E3c New channel: its picture, name and description · E4c Channel settings.
class ChannelFormView extends StackedView<ChannelFormViewModel> {
  const ChannelFormView({super.key, this.groupId});

  final String? groupId;

  @override
  Widget builder(BuildContext context, ChannelFormViewModel m, Widget? child) => OcRoomFormPage(
        m: m,
        title: m.t(m.creating ? 'groups.newChannel' : 'app.channelSettings'),
        intro: m.creating ? m.t('rooms.channelHow') : null,
        fields: [OcRoomDescription(m), if (m.hasRules) OcRoomRules(m)],
        settings: [
          OcRoomWhoSees(m),
          OcRoomHowToJoin(m),
          const SizedBox(height: OcSpace.s),
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            child: Column(children: [OcRoomPreview(m), Divider(height: 1, color: context.oc.line), OcRoomForwarding(m)]),
          )),
          OcRoomColours(m),
          if (m.hasQuestions) OcRoomQuestions(m),
          if (m.hasWords) OcRoomWords(m),
        ],
      );

  @override
  ChannelFormViewModel viewModelBuilder(BuildContext context) => ChannelFormViewModel(groupId: groupId);
}
