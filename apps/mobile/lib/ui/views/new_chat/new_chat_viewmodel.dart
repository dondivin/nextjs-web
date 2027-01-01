import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../common/oc_form_model.dart';

/// New chat (the floating button of Chats, like WhatsApp's): new group, find someone by name or @username, then my
/// contacts (found by typing); a tap opens our chat. Everything comes from the phone: no waiting.
class NewChatViewModel extends ReactiveViewModel with OcTexts {
  final chat = locator<ChatService>();
  final _nav = locator<NavigationService>();
  final query = TextEditingController();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  bool get hasContacts => chat.contacts.isNotEmpty;
  List<String> get people => chat.contactsMatching(query.text);
  bool get typing => query.text.trim().isNotEmpty;

  /// my role may create groups (the team always); channels start in Updates
  bool get canCreate => chat.canCreate(ApiGroupKind.group);
  bool get canFindPeople => chat.perms?.privateChats ?? false;

  void changed(String _) => rebuildUi();

  String name(String uid) => chat.nameOf(uid);
  String? handle(String uid) {
    final u = chat.profiles[uid]?.username;
    return u == null || u.isEmpty ? null : '@$u';
  }

  String? gradient(String uid) => chat.personPicture(uid).gradient;
  String? photo(String uid) => chat.personPicture(uid).photo;
  bool online(String uid) => chat.isOnline(uid);

  /// our chat, in place of this page (back goes to the list)
  void open(String uid) => _nav.replaceWithConversationView(roomId: OcRoomIds.pm(uid));

  void newGroup() => _nav.replaceWithNewGroupView();

  /// everyone, by name or @username (the search page, on People)
  void findPeople() => _nav.replaceWithSearchView(people: true, text: query.text);

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }
}
