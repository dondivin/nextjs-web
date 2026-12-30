import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../widgets/common/widgets.dart';
import 'new_call_viewmodel.dart';

/// New call: search my contacts, then call one (voice or video).
class NewCallView extends StackedView<NewCallViewModel> {
  const NewCallView({super.key});

  @override
  Widget builder(BuildContext context, NewCallViewModel m, Widget? child) {
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('calls.new'),
      children: [
        OcContactList(
          id: 'new-call',
          contacts: m,
          hint: m.t('calls.searchContacts'),
          empty: m.t('calls.noContacts'),
          trailing: (id) => Row(mainAxisSize: MainAxisSize.min, children: [
            OcIconButton(key: Key('new-call-voice-$id'), bare: true, icon: Icons.call_outlined, label: '${m.t('calls.voiceCall')}, ${m.name(id)}', onTap: () => m.voice(id)),
            OcIconButton(key: Key('new-call-video-$id'), bare: true, icon: Icons.videocam_outlined, label: '${m.t('calls.videoCall')}, ${m.name(id)}', onTap: () => m.video(id)),
          ]),
        ),
      ],
    );
  }

  @override
  NewCallViewModel viewModelBuilder(BuildContext context) => NewCallViewModel();
}
