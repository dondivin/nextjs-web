import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/call_service.dart';
import '../../../services/chat_service.dart';
import '../../common/oc_form_model.dart';

/// New call (WhatsApp's "New call"): my contacts (accepted private chats) by name, found by typing, each with a voice
/// and a video button. Everything comes from the phone: no waiting.
class NewCallViewModel extends ReactiveViewModel with OcTexts {
  final chat = locator<ChatService>();
  final _calls = locator<CallService>();
  final query = TextEditingController();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  /// my contacts, by name
  List<String> get _contacts => [for (final r in chat.rels.values) if (r.status == ApiPmRelStatus.accepted) r.uid]
    ..sort((a, b) => chat.nameOf(a).toLowerCase().compareTo(chat.nameOf(b).toLowerCase()));

  bool get hasContacts => _contacts.isNotEmpty;

  /// the contacts whose name has every typed word
  List<String> get people {
    final words = query.text.trim().toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    return [for (final id in _contacts) if (words.every(chat.nameOf(id).toLowerCase().contains)) id];
  }

  void changed(String _) => rebuildUi();

  String name(String uid) => chat.nameOf(uid);
  String? gradient(String uid) => chat.personPicture(uid).gradient;
  String? photo(String uid) => chat.personPicture(uid).photo;
  bool online(String uid) => chat.isOnline(uid);

  void voice(String uid) => _calls.start(uid);
  void video(String uid) => _calls.start(uid, video: true);

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }
}
