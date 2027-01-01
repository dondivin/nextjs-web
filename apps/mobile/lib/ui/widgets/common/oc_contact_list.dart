import 'package:flutter/material.dart';

import '../../../services/chat_service.dart';
import '../../common/oc_contacts.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'widgets.dart';

/// Search and my contacts (New call, Send a contact). [id] starts the keys: "(id)-search", "(id)-(member)".
class OcContactList extends StatelessWidget {
  const OcContactList({super.key, required this.id, required this.contacts, required this.hint, required this.empty, required this.trailing, this.onTap, this.isPicked, this.first});

  final String id, hint;
  final OcContacts contacts;

  /// said when I have none
  final String empty;
  final Widget Function(String uid) trailing;
  final void Function(String uid)? onTap;

  /// a row before them ("My own contact"), while nothing is typed
  final Widget? first;

  /// told to screen readers
  final bool Function(String uid)? isPicked;

  @override
  Widget build(BuildContext context) {
    final m = contacts, list = m.people;
    if (!m.hasContacts) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [?first, Padding(padding: const EdgeInsets.only(top: OcSpace.xl), child: OcEmptyState(icon: Icons.people_outline_rounded, title: empty))]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      OcInset(OcSearchField(key: Key('$id-search'), controller: m.query, hint: hint, onChanged: m.changed, clearLabel: m.t('app.search.clear'))),
      const SizedBox(height: OcSpace.m),
      if (m.query.text.trim().isEmpty) ?first,
      if (list.isEmpty)
        OcInset(Text(m.t('people.noResults'), style: OcType.meta.copyWith(color: context.oc.inkSoft)))
      else
        for (final uid in list) OcContactRow(key: Key('$id-$uid'), contacts: m, uid: uid, trailing: trailing(uid), onTap: onTap == null ? null : () => onTap!(uid), picked: isPicked?.call(uid)),
    ]);
  }
}

/// One person: their picture, name and what is at the end of the row.
class OcContactRow extends StatelessWidget {
  const OcContactRow({super.key, required this.contacts, required this.uid, required this.trailing, this.title, this.onTap, this.picked});

  final OcContacts contacts;
  final String uid;
  final Widget trailing;

  /// default: their name
  final String? title;
  final VoidCallback? onTap;
  final bool? picked;

  @override
  Widget build(BuildContext context) {
    final pic = contacts.chat.personPicture(uid);
    return Semantics(
      checked: picked,
      child: OcListRow(leading: OcAvatar(name: contacts.chat.avatarName(uid), gradient: pic.gradient, photo: pic.photo, online: pic.online, size: 48), title: title ?? pic.name, trailing: trailing, onTap: onTap),
    );
  }
}

/// Who was chosen, in a row (a new group): with [onTakeOut] a tap takes someone out again.
class OcChosenPeople extends StatelessWidget {
  const OcChosenPeople({super.key, required this.chat, required this.people, this.title, this.onTakeOut, this.takeOutLabel});

  final ChatService chat;
  final List<String> people;
  final String? title;
  final ValueChanged<String>? onTakeOut;

  /// "Take Ben out", for screen readers
  final String Function(String name)? takeOutLabel;

  @override
  Widget build(BuildContext context) => OcPeopleStrip(title: title, onTap: onTakeOut, people: [for (final uid in people) _one(context, uid)]);

  OcStripPerson _one(BuildContext context, String uid) {
    final pic = chat.personPicture(uid), p = context.oc;
    final avatar = OcAvatar(name: chat.avatarName(uid), gradient: pic.gradient, photo: pic.photo, size: 52);
    return OcStripPerson(
      id: uid,
      name: pic.name,
      label: takeOutLabel?.call(pic.name),
      avatar: onTakeOut == null
          ? avatar
          : Stack(clipBehavior: Clip.none, children: [
              avatar,
              // (the cross is cut out of the mark: what is under it shows it)
              PositionedDirectional(end: -4, bottom: -2, child: Icon(Icons.cancel_rounded, size: 22, color: p.ink)),
            ]),
    );
  }
}
