import 'dart:async';

import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/story_service.dart';
import '../../common/oc_form_model.dart';

/// Who watched my story: the list kept on the phone shows at once, the server's answer replaces it.
class StoryViewersViewModel extends ReactiveViewModel with OcTexts {
  StoryViewersViewModel(this.storyId);

  final String storyId;
  final chat = locator<ChatService>();
  final _stories = locator<StoryService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  ApiStoryViewersResult? result;

  Future<void> load() async {
    result ??= await _stories.keptViewers(storyId);
    rebuildUi();
    try {
      result = await _stories.viewers(storyId);
    } on OcError {
      // offline / gone: what the phone has stays
    }
    rebuildUi();
  }

  String name(String uid) => chat.nameOf(uid);
  String? gradient(String uid) => chat.personPicture(uid).gradient;
  String? photo(String uid) => chat.personPicture(uid).photo;
  String time(int at) => chat.listTime(at);
}
