import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../common/oc_form_model.dart';

/// Choose people among my contacts (who sees a story, or who it is hidden from). Done returns the list.
class StoryPeopleViewModel extends ReactiveViewModel with OcTexts {
  StoryPeopleViewModel(List<String> selected) : chosen = {...selected};

  final chat = locator<ChatService>();
  final _nav = locator<NavigationService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  final Set<String> chosen;

  /// my contacts (accepted private chats) and anyone already chosen, by name
  List<String> get people {
    final ids = {
      for (final r in chat.rels.values) if (r.status == ApiPmRelStatus.accepted) r.uid,
      ...chosen,
    }.toList()
      ..sort((a, b) => chat.nameOf(a).toLowerCase().compareTo(chat.nameOf(b).toLowerCase()));
    return ids;
  }

  void toggle(String uid) {
    chosen.contains(uid) ? chosen.remove(uid) : chosen.add(uid);
    rebuildUi();
  }

  String name(String uid) => chat.nameOf(uid);
  String? gradient(String uid) => chat.personPicture(uid).gradient;
  String? photo(String uid) => chat.personPicture(uid).photo;

  void done() => _nav.back(result: chosen.toList());
}
