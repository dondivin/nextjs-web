import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../models/gif.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';

enum SavedFilter { all, messages, photos, voice, links }

/// I5 Saved: the messages I kept (this phone), newest first, with a filter; a tap opens the chat, the bookmark removes.
class SavedViewModel extends ReactiveViewModel with OcTexts {
  final chat = locator<ChatService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  SavedFilter filter = SavedFilter.all;

  void pick(SavedFilter f) {
    filter = f;
    rebuildUi();
  }

  String label(SavedFilter f) => t('app.saved.${f.name}');

  List<OcSaved> get items => [
        for (final x in chat.saved)
          if (switch (filter) {
            SavedFilter.all => true,
            SavedFilter.messages => !x.isPhoto && !x.isVoice,
            SavedFilter.photos => x.isPhoto,
            SavedFilter.voice => x.isVoice,
            SavedFilter.links => x.hasLink,
          })
            x,
      ];

  /// "in Away Days" (a one-to-one chat: the person's name)
  String where(OcSaved x) => t('app.savedIn', {'room': x.roomTitle});
  String time(OcSaved x) => OcFormat.timeMs(chat.timeOf(x.message));
  String text(OcSaved x) => x.message.text.isNotEmpty ? x.message.text : chat.messagePreview(x.message);
  /// (an encrypted photo not downloaded yet has no picture to show here: its text, or nothing)
  String? photo(OcSaved x) {
    if (OcGif.of(x.message) case final gif?) return gif.url;
    final u = x.message.image?.url;
    return u == null || u.isEmpty || u.startsWith('sealed:') ? null : locator<ApiService>().fileUrl(u);
  }
  OcRoomPicture who(OcSaved x) => x.message.by == null ? (name: x.author, gradient: null, photo: null, online: false) : chat.personPicture(x.message.by!);

  /// the chat is still mine (a group I left, a match no longer on the board: just the copy)
  bool canOpen(OcSaved x) => chat.rooms.any((r) => r.id == x.room);
  void open(OcSaved x) {
    if (canOpen(x)) locator<NavigationService>().navigateToConversationView(roomId: x.room);
  }

  Future<void> remove(OcSaved x) => chat.setSaved(x.room, x.message, false);
}
