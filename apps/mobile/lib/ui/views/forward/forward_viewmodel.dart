import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_chat_picks.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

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
      locator<ToastService>().show(t('fwd.err.none'));
      return;
    }
    setBusy(true);
    try {
      final r = await chat.forwardAll(messages, List.of(picked));
      final toast = locator<ToastService>();
      if (r.failed.isNotEmpty) {
        toast.show(r.failed.first.error, kind: OcToastKind.bad);
      } else if (picked.length == 1) {
        toast.show(t('fwd.done1', {'name': titleOf(picked.first)}), kind: OcToastKind.ok);
      } else {
        toast.show(t('fwd.done', {'n': picked.length}), kind: OcToastKind.ok);
      }
      done();
    } on OcError catch (e) {
      locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    } finally {
      setBusy(false);
    }
  }
}
