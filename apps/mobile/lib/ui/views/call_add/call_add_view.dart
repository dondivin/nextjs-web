import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/group_call_service.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'call_add_viewmodel.dart';

/// Add people to the call: my contacts to choose from, as for a new group, and one button that rings them.
class CallAddView extends StackedView<CallAddViewModel> {
  const CallAddView({super.key});

  @override
  Widget builder(BuildContext context, CallAddViewModel m, Widget? child) {
    final p = context.oc;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('gcall.add'),
      gap: 0,
      actions: [if (m.hasContacts) OcButton(key: const Key('call-add-go'), label: m.t('gcall.addTo'), onTap: m.chosen.isEmpty ? null : m.add, expand: true)],
      children: [
        if (m.hasContacts) ...[
          OcInset(Text(
            m.full ? m.fullLine : m.t('gcall.addHow', {'n': GroupCallService.maxPeople}),
            key: const Key('call-add-how'),
            style: OcType.meta.copyWith(color: m.full ? p.ink : p.inkSoft),
          )),
          OcComing(
            child: m.chosen.isEmpty
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: OcSpace.l),
                    child: OcChosenPeople(key: const Key('call-add-chosen'), chat: m.chat, people: m.chosen, onTakeOut: m.toggle, takeOutLabel: (name) => m.t('rooms.peopleOut', {'name': name})),
                  ),
          ),
          const SizedBox(height: OcSpace.l),
        ],
        OcContactList(
          id: 'call-add',
          contacts: m,
          hint: m.t('contact.search'),
          empty: m.t('gcall.addNone'),
          trailing: (uid) => OcMark(m.chosen.contains(uid)),
          onTap: m.toggle,
          isPicked: m.chosen.contains,
        ),
      ],
    );
  }

  @override
  CallAddViewModel viewModelBuilder(BuildContext context) => CallAddViewModel();
}
