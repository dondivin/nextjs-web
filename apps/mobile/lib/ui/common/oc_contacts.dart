import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';

import '../../app/app.locator.dart';
import '../../services/chat_service.dart';
import 'oc_form_model.dart';

/// My contacts (accepted private chats) by name, found by typing (New call, Send a contact); drawn by `OcContactList`.
/// Everything comes from the phone: no waiting.
mixin OcContacts on ReactiveViewModel, OcTexts {
  final chat = locator<ChatService>();
  final query = TextEditingController();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  /// someone who can't be picked here
  bool leavesOut(String uid) => false;

  bool get hasContacts => chat.contacts.any((x) => !leavesOut(x));

  /// the contacts whose name or @username has every typed word
  List<String> get people => [for (final x in chat.contactsMatching(query.text)) if (!leavesOut(x)) x];

  void changed(String _) => rebuildUi();

  String name(String uid) => chat.nameOf(uid);

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }
}
