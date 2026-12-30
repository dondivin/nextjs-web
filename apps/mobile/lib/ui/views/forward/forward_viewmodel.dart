import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/page_note_service.dart';
import '../../common/oc_chat_picks.dart';
import '../../common/oc_form_model.dart';

/// C10 Forward to (a full screen, as in the usual chat apps): up to 5 of my chats where I can write (not the one it
/// comes from); back to the conversation once sent.
class ForwardViewModel extends ReactiveViewModel with OcTexts, OcChatPicks {
  ForwardViewModel({required this.messages});

  final List<ApiMessage> messages;

  /// what goes: the message's own line, or how many
  String get line => messages.length == 1 ? chat.messagePreview(messages.single) : t('app.messagesN', {'n': messages.length});
  void done() => locator<NavigationService>().back();

  @override
  bool leavesOut(String room) => room == OcRoomIds.app(messages.first.room, uid: chat.uid, staff: chat.staff);

  Future<void> send() async {
    if (picked.isEmpty) {
      locator<PageNoteService>().say(t('fwd.err.none'));
      return;
    }
    setBusy(true);
    try {
      final r = await chat.forwardAll(messages, List.of(picked));
      // (this page closes: the chat it came from says what was refused)
      if (r.failed.isNotEmpty) locator<PageNoteService>().say(r.failed.first.error, leaving: true);
      done();
    } on OcError catch (e) {
      locator<PageNoteService>().say(e.message ?? t('auth.err.generic'));
    } finally {
      setBusy(false);
    }
  }
}
