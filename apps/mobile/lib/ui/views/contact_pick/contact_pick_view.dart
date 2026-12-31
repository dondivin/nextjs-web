import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/chat_room.dart';
import '../../common/oc_contacts.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';

/// Send a contact: me, or one of my contacts. The page gives back their id; the conversation sends it.
class ContactPickViewModel extends ReactiveViewModel with OcTexts, OcContacts {
  ContactPickViewModel({required this.room});

  final String room;
  String? picked;

  String? get me => chat.uid;

  /// (whoever I am writing to knows themselves)
  @override
  bool leavesOut(String uid) => uid == OcRoomIds.pmUid(room);

  void pick(String uid) {
    picked = picked == uid ? null : uid;
    rebuildUi();
  }

  void send() => locator<NavigationService>().back(result: picked);
}

class ContactPickView extends StackedView<ContactPickViewModel> {
  const ContactPickView({super.key, required this.room});

  final String room;

  @override
  Widget builder(BuildContext context, ContactPickViewModel m, Widget? child) {
    Widget tick(String uid) => OcMark(m.picked == uid);
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('contact.title'),
      about: m.t('app.sendTo', {'name': m.chat.titleOf(room)}),
      gap: OcSpace.m,
      actions: [OcButton(key: const Key('contact-send'), label: m.t('fwd.send'), icon: Icons.send_rounded, expand: true, onTap: m.picked == null ? null : m.send)],
      children: [
        OcContactList(
          id: 'contact',
          contacts: m,
          hint: m.t('contact.search'),
          empty: m.t('contact.none'),
          first: switch (m.me) {
            final me? => OcContactRow(key: const Key('contact-me'), contacts: m, uid: me, title: m.t('contact.me'), trailing: tick(me), onTap: () => m.pick(me), picked: m.picked == me),
            null => null,
          },
          trailing: tick,
          onTap: m.pick,
          isPicked: (x) => m.picked == x,
        ),
      ],
    );
  }

  @override
  ContactPickViewModel viewModelBuilder(BuildContext context) => ContactPickViewModel(room: room);
}
