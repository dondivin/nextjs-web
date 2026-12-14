import 'package:stacked/stacked.dart';
import 'package:flutter/widgets.dart';

import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// J4 Report a message: why (and a line when it's something else), then "Thanks, we've got it" with block / hide.
class ReportViewModel extends ReactiveViewModel with OcTexts {
  ReportViewModel({required this.roomId, required this.messageId});

  final String roomId;
  final String messageId;
  final chat = locator<ChatService>();
  final note = TextEditingController();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  /// the choices of the design, in order
  static const reasons = [ApiReportInputReason.selling, ApiReportInputReason.abuse, ApiReportInputReason.spam, ApiReportInputReason.other];

  ApiReportInputReason reason = ApiReportInputReason.selling;
  bool sent = false;

  ApiMessage? get message => chat.messages(roomId).where((m) => m.id == messageId).firstOrNull;
  String? get author => message?.by;
  String get name => chat.nameOf(author);
  String label(ApiReportInputReason r) => t('app.why.${r.wire}');
  String hint(ApiReportInputReason r) => t('app.why.${r.wire}Hint');

  void pick(ApiReportInputReason r) {
    reason = r;
    rebuildUi();
  }

  Future<void> send() async {
    final m = message;
    if (m == null) return;
    try {
      await runBusyFuture(chat.report(m, reason: reason, note: reason == ApiReportInputReason.other ? note.text : null), throwException: true);
      sent = true;
      rebuildUi();
    } on OcError catch (e) {
      locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    }
  }

  // ---- after sending ----
  /// blocking: members only (not the team, not myself)
  bool get canBlock => author != null && author != chat.uid && chat.profiles[author]?.staff != true && !chat.staff;
  bool get blocked => author != null && chat.relationOf(author!) == OcRelation.blocked;
  bool get hidden => chat.hidesAuthor(roomId, author);

  Future<void> setBlocked(bool on) async {
    try {
      await chat.respond(author!, on ? ApiChatRespondInputAction.block : ApiChatRespondInputAction.unblock);
    } on OcError catch (e) {
      locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    }
  }

  Future<void> setHidden(bool on) => chat.hideAuthor(roomId, author!, on);

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }
}
