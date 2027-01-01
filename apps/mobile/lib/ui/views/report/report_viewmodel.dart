import 'package:stacked/stacked.dart';
import 'package:flutter/widgets.dart';

import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/page_note_service.dart';
import '../../common/oc_form_model.dart';

/// J4 Report a message: why (and a line when it's something else), then "Thanks, we've got it" with block / hide.
class ReportViewModel extends ReactiveViewModel with OcTexts {
  ReportViewModel({required this.roomId, required this.messageId});

  final String roomId;
  final String messageId;
  final chat = locator<ChatService>();
  final note = TextEditingController();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  static const reasons = [ApiReportInputReason.spam, ApiReportInputReason.abuse, ApiReportInputReason.selling, ApiReportInputReason.other];

  /// null: not said yet (none is picked for me, and the report waits for it)
  ApiReportInputReason? reason;
  bool sent = false;

  /// a group's or a channel's message
  ApiGroupKind? get kind => chat.groupOf(roomId)?.kind;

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
    final m = message, reason = this.reason;
    if (m == null || reason == null) return;
    try {
      await runBusyFuture(chat.report(m, reason: reason, note: reason == ApiReportInputReason.other ? note.text : null), throwException: true);
      sent = true;
      rebuildUi();
    } on OcError catch (e) {
      locator<PageNoteService>().say(e.message ?? t('auth.err.generic'));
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
      locator<PageNoteService>().say(e.message ?? t('auth.err.generic'));
    }
  }

  Future<void> setHidden(bool on) => chat.hideAuthor(roomId, author!, on);

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }
}
