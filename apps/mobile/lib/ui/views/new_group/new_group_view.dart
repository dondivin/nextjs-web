import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../common/oc_contacts.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// New group, its first step: who is in it, from my contacts. It can be skipped; its picture and name come next
/// (`GroupFormView`), and going back from there finds the same people chosen.
class NewGroupViewModel extends ReactiveViewModel with OcTexts, OcContacts {
  /// in the order they were chosen
  final chosen = <String>[];

  void toggle(String uid) {
    if (!chosen.remove(uid)) chosen.add(uid);
    rebuildUi();
  }

  void next() => locator<NavigationService>().navigateToGroupFormView(people: [...chosen]);
}

class NewGroupView extends StackedView<NewGroupViewModel> {
  const NewGroupView({super.key});

  @override
  Widget builder(BuildContext context, NewGroupViewModel m, Widget? child) {
    final p = context.oc;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('groups.new'),
      gap: 0,
      actions: [
        m.chosen.isEmpty
            ? OcButton(key: const Key('group-next'), label: m.t('rooms.peopleSkip'), kind: OcButtonKind.soft, onTap: m.next, expand: true)
            : OcButton(key: const Key('group-next'), label: m.t('rooms.peopleNext', {'n': m.chosen.length}), onTap: m.next, expand: true),
      ],
      children: [
        if (m.hasContacts) ...[
          OcSectionTitle(m.t('rooms.people')),
          OcInset(Text(m.t('rooms.peopleHow'), style: OcType.meta.copyWith(color: p.inkSoft))),
          OcComing(
            child: m.chosen.isEmpty
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: OcSpace.l),
                    child: OcChosenPeople(key: const Key('group-chosen'), chat: m.chat, people: m.chosen, onTakeOut: m.toggle, takeOutLabel: (name) => m.t('rooms.peopleOut', {'name': name})),
                  ),
          ),
          const SizedBox(height: OcSpace.l),
        ],
        OcContactList(
          id: 'group',
          contacts: m,
          hint: m.t('contact.search'),
          empty: m.t('rooms.peopleNone'),
          trailing: (uid) => OcMark(m.chosen.contains(uid)),
          onTap: m.toggle,
          isPicked: m.chosen.contains,
        ),
      ],
    );
  }

  @override
  NewGroupViewModel viewModelBuilder(BuildContext context) => NewGroupViewModel();
}
