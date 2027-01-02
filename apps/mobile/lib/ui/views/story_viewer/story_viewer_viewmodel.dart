import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/story_service.dart';
import '../../../services/page_note_service.dart';
import '../../../services/transfer_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_moving.dart';

/// The full-screen story viewer: [people] in the order of the stories row, opened at [start]. Everything shown comes
/// from the phone's copy (StoryService); watching, reactions and answers are sent behind.
class StoryViewerViewModel extends ReactiveViewModel with OcTexts {
  StoryViewerViewModel({required List<String> people, required int start})
      : people = List.of(people),
        page = start;

  final stories = locator<StoryService>();
  final chat = locator<ChatService>();
  final _nav = locator<NavigationService>();
  final _dialogs = locator<DialogService>();
  final _notes = locator<PageNoteService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [stories, chat];

  final List<String> people;

  /// the person shown now
  int page;

  /// the quick reactions under someone's story
  static const reactions = ['😂', '😮', '😢', '👏', '🔥', '❤️'];

  bool isMine(String uid) => uid == chat.uid;
  List<ApiStoryItem> items(String uid) => stories.of(uid);
  int startOf(String uid) => stories.startOf(uid);

  String name(String uid) => isMine(uid) ? t('stories.mine') : chat.nameOf(uid);
  String? gradient(String uid) => chat.personPicture(uid).gradient;
  String? photo(String uid) => chat.personPicture(uid).photo;

  // ---- their files: on this phone first, then shown ----
  final _files = <String, ({String? url, String? thumb, String? overlay})>{};
  ({String? url, String? thumb, String? overlay})? filesOf(ApiStoryItem i) => _files[i.id];

  /// download the files of [i] (when they aren't here); throws when it can't be had
  Future<String?> bring(ApiStoryItem i) async => (_files[i.id] ??= await stories.bring(i)).url;

  /// its file on its way: a ring
  OcMoving moving(ApiStoryItem i) => OcMoving(on: locator<TransferService>().of(StoryService.fileKey(i.id)), text: transferText);

  /// "14:05", "Yesterday"…
  String ago(ApiStoryItem i) => chat.listTime(i.at);

  /// how long a story shows: a video its own length (at most 60 s), the rest 5 s
  Duration lengthOf(ApiStoryItem i) =>
      i.kind == ApiMessageStoryKind.video && (i.duration ?? 0) > 0 ? Duration(seconds: i.duration!.clamp(1, 60)) : const Duration(seconds: 5);

  void watched(ApiStoryItem i) => stories.watched(i.id);

  void react(ApiStoryItem i, String emoji) => stories.react(i.id, emoji);

  /// answer someone's story (a message in our private chat); false when it was not sent
  Future<bool> reply(ApiStoryItem i, String text) async {
    if (text.trim().isEmpty) return false;
    try {
      await stories.reply(i.id, text.trim());
      return true;
    } on OcError catch (e) {
      _notes.say(e.message ?? t('auth.err.generic'));
      return false;
    }
  }

  /// my story: delete it (after asking); true when it went
  Future<bool> delete(ApiStoryItem i) async {
    final ok = await _dialogs.showCustomDialog(
      variant: DialogType.confirm,
      title: t('stories.deleteConfirm'),
      mainButtonTitle: t('stories.delete'),
      secondaryButtonTitle: t('search.cancel'),
      data: true,
    );
    if (ok?.confirmed != true) return false;
    try {
      await stories.delete(i.id);
      return true;
    } on OcError catch (e) {
      _notes.say(e.message ?? t('auth.err.generic'));
      return false;
    }
  }

  bool muted(String uid) => stories.muted(uid);

  Future<void> toggleMute(String uid) async {
    final on = !muted(uid);
    try {
      await stories.mute(uid, on);
    } on OcError catch (e) {
      _notes.say(e.message ?? t('auth.err.generic'));
    }
  }

  Future<void> openViewers(ApiStoryItem i) async => _nav.navigateToStoryViewersView(storyId: i.id);

  void close() => _nav.back();
}
