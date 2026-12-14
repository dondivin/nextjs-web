import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// B4: answer private-chat requests (`chat-respond`); the stream updates the list.
class RequestsSheetModel extends ReactiveViewModel with OcTexts {
  RequestsSheetModel({required void Function() close}) : _close = close {
    // the answer reaches the list through the stream, sometimes after the call returns: close once nothing is left
    chat.addListener(_closeWhenDone);
  }

  final void Function() _close;
  final chat = locator<ChatService>();
  bool _closed = false;

  void _closeWhenDone() {
    if (_closed || requests.isNotEmpty) return;
    _closed = true;
    _close();
  }

  @override
  void dispose() {
    chat.removeListener(_closeWhenDone);
    super.dispose();
  }

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  List<ApiPmRel> get requests => chat.requests;

  String name(String uid) => chat.nameOf(uid);
  String? gradient(String uid) => chat.profiles[uid]?.gradient;
  String? photo(String uid) {
    final u = chat.profiles[uid]?.avatarUrl;
    return u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
  }

  String note(ApiPmRel r) => r.note == null || r.note!.trim().isEmpty ? t('people.wantsToChat') : '“${r.note!.trim()}”';

  /// the person being answered (their buttons are busy)
  String? answering;

  Future<void> answer(ApiPmRel r, ApiChatRespondInputAction action) async {
    if (action == ApiChatRespondInputAction.block) {
      final ok = await locator<DialogService>().showCustomDialog(
        variant: DialogType.confirm,
        title: t('pm.blockConfirm', {'name': name(r.uid)}),
        mainButtonTitle: t('pm.block'),
        secondaryButtonTitle: t('search.cancel'),
        data: true,
      );
      if (ok?.confirmed != true) return;
    }
    answering = r.uid;
    rebuildUi();
    try {
      await chat.respond(r.uid, action);
      final who = name(r.uid);
      locator<ToastService>().show(
        switch (action) {
          ApiChatRespondInputAction.accept => t('pm.acceptedMine', {'name': who}),
          ApiChatRespondInputAction.block => t('pm.blockedMine', {'name': who}),
          _ => t('pm.declinedMine'),
        },
        kind: OcToastKind.ok,
      );
    } on OcError catch (e) {
      locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    } finally {
      answering = null;
      _closeWhenDone();
      if (!_closed) rebuildUi();
    }
  }
}
