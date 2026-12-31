import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'new_chat_viewmodel.dart';

/// New chat: new group, find people, my contacts.
class NewChatView extends StackedView<NewChatViewModel> {
  const NewChatView({super.key});

  @override
  Widget builder(BuildContext context, NewChatViewModel m, Widget? child) {
    final p = context.oc;
    final list = m.people;
    Widget action(Key key, IconData icon, String title, VoidCallback onTap) => OcListRow(
          key: key,
          leading: Icon(icon, size: 24, color: p.action),
          title: title,
          trailing: Icon(Icons.chevron_right_rounded, size: 22, color: p.inkSoft),
          onTap: onTap,
        );
    // (the same card as on the Groups tab)
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('chat.newChat'),
      children: [
        OcInset(OcSearchField(key: const Key('new-chat-search'), controller: m.query, hint: m.t('chat.newChatSearch'), onChanged: m.changed, clearLabel: m.t('app.search.clear'))),
        if (!m.typing && (m.canCreate || m.canFindPeople))
          OcCardGroup(children: [
            if (m.canCreate) action(const Key('new-chat-group'), Icons.group_add_outlined, m.t('groups.new'), m.newGroup),
            if (m.canFindPeople) action(const Key('new-chat-find'), Icons.alternate_email_rounded, m.t('chat.findPeople'), m.findPeople),
          ]),
        if (m.hasContacts) OcSectionTitle(m.t('chat.contactsTitle')),
        if (!m.hasContacts)
          OcInset(Text(m.t('chat.noContacts'), style: OcType.meta.copyWith(color: p.inkSoft)))
        else if (list.isEmpty)
          OcInset(Text(m.t('people.noResults'), style: OcType.meta.copyWith(color: p.inkSoft)))
        else
          for (final id in list)
            OcListRow(
              key: Key('new-chat-$id'),
              leading: OcAvatar(name: m.name(id), gradient: m.gradient(id), photo: m.photo(id), online: m.online(id), size: 48),
              title: m.name(id),
              subtitle: m.handle(id),
              onTap: () => m.open(id),
            ),
        if (m.typing && m.canFindPeople) OcCardGroup(children: [action(const Key('new-chat-find-typed'), Icons.search_rounded, m.t('chat.findPeople'), m.findPeople)]),
        const SizedBox(height: OcSpace.l),
      ],
    );
  }

  @override
  NewChatViewModel viewModelBuilder(BuildContext context) => NewChatViewModel();
}
