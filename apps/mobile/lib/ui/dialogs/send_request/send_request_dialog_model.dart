import '../../../app/app.locator.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../common/oc_form_model.dart';

/// D2 Send a chat request: an optional note (≤ 140, the message rules apply), then `chat-request`.
class SendRequestDialogModel extends OcFormModel {
  SendRequestDialogModel({required this.uid, required this.done});

  final String uid;
  final void Function() done;
  final chat = locator<ChatService>();

  static const noteMax = 140;

  String get name => chat.nameOf(uid);
  String? get gradient => chat.profiles[uid]?.gradient;
  String? get photo {
    final u = chat.profiles[uid]?.avatarUrl;
    return u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
  }

  @override
  bool get ownNotice => true;

  @override
  Map<String, List<String>> get serverErrors => const {'note': ['rule.noLinks', 'rule.unsafeLink', 'rule.emails', 'rule.phones', 'rule.scams', 'rule.language', 'rule.caps', 'rule.spam', 'rule.codes']};

  @override
  bool check() {
    final note = value('note').trim();
    if (note.isEmpty) return true;
    final problem = chat.problem(chat.uid == null ? 'pm:x' : 'pm:$uid', note);
    if (problem == null) return true;
    errors['note'] = problem;
    return false;
  }

  Future<void> send() async {
    final ok = await submit(() => chat.requestChat(uid, note: value('note')));
    if (ok) done();
  }
}
