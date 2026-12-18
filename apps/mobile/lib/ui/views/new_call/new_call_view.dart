import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'new_call_viewmodel.dart';

/// New call: search my contacts, then call one (voice or video).
class NewCallView extends StackedView<NewCallViewModel> {
  const NewCallView({super.key});

  @override
  Widget builder(BuildContext context, NewCallViewModel m, Widget? child) {
    final list = m.people;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('calls.new'),
      children: [
        if (!m.hasContacts)
          Padding(padding: const EdgeInsets.only(top: OcSpace.xl), child: OcEmptyState(icon: Icons.people_outline_rounded, title: m.t('calls.noContacts')))
        else ...[
          OcInset(OcSearchField(key: const Key('new-call-search'), controller: m.query, hint: m.t('calls.searchContacts'), onChanged: m.changed, clearLabel: m.t('app.search.clear'))),
          if (list.isEmpty)
            OcInset(Text(m.t('people.noResults'), style: OcType.meta.copyWith(color: context.oc.inkSoft)))
          else
            for (final id in list)
              OcListRow(
                key: Key('new-call-$id'),
                leading: OcAvatar(name: m.name(id), gradient: m.gradient(id), photo: m.photo(id), online: m.online(id), size: 48),
                title: m.name(id),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  OcIconButton(key: Key('new-call-voice-$id'), bare: true, icon: Icons.call_outlined, label: '${m.t('calls.voiceCall')}, ${m.name(id)}', onTap: () => m.voice(id)),
                  OcIconButton(key: Key('new-call-video-$id'), bare: true, icon: Icons.videocam_outlined, label: '${m.t('calls.videoCall')}, ${m.name(id)}', onTap: () => m.video(id)),
                ]),
              ),
        ],
      ],
    );
  }

  @override
  NewCallViewModel viewModelBuilder(BuildContext context) => NewCallViewModel();
}
