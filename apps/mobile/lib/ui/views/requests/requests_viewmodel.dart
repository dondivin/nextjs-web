import 'dart:async';

import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/notice_service.dart';
import '../../../services/page_note_service.dart';
import '../../../utils/format.dart';
import '../../../models/chat_room.dart';
import '../../common/oc_form_model.dart';
import '../../common/oc_join.dart';
import '../../common/oc_open_chat.dart';

/// D3 Chat requests: Received (accept / decline) and Sent (withdraw). The stream keeps both lists current.
class RequestsViewModel extends ReactiveViewModel with OcTexts {
  RequestsViewModel({this.sentTab = false});

  final chat = locator<ChatService>();
  final _notes = locator<PageNoteService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  bool sentTab;
  void showSent(bool v) {
    sentTab = v;
    rebuildUi();
  }

  /// seen here: their notification goes
  void opened() => unawaited(locator<NoticeService>().clear(NoticeService.requests));

  List<ApiPmRel> get received => chat.requests;
  List<ApiPmRel> get sent => chat.sentRequests;

  // ---- groups and channels I'm invited to by someone I don't chat with ----
  List<ApiGroup> get invites => chat.invites;
  String invitedBy(ApiGroup g) => g.invitedBy == null ? roomText(g.kind, 'invite.label') : roomText(g.kind, 'invite.from', {'name': chat.nameOf(g.invitedBy)});
  String? groupPhoto(ApiGroup g) => g.photo == null || g.photo!.isEmpty ? null : locator<ApiService>().fileUrl(g.photo!);
  void openGroup(ApiGroup g) => locator<NavigationService>().navigateToGroupInfoView(groupId: g.id);

  /// its questions first when it asks some, then its chat
  Future<void> join(ApiGroup g) => _with(g.id, () async {
        if (await OcJoin.go(g.id) == ApiGroupJoinResultStatus.member) OcOpenChat.over(OcRoomIds.group(g.id));
      });
  Future<void> refuse(ApiGroup g) => _with(g.id, () => chat.leave(g.id));

  String name(String uid) => chat.nameOf(uid);
  String? gradient(String uid) => chat.profiles[uid]?.gradient;
  String? photo(String uid) {
    final u = chat.profiles[uid]?.avatarUrl;
    return u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
  }

  String note(ApiPmRel r) => r.note == null || r.note!.trim().isEmpty ? t('people.wantsToChat') : '“${r.note!.trim()}”';

  String sentOn(ApiPmRel r) {
    if (r.at == null) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(r.at!), now = DateTime.now();
    return t('app.sentOn', {'day': OcFormat.day(d, now, today: t('time.todayLower'), yesterday: t('time.yesterdayLower'))});
  }

  /// who is being answered now (their buttons wait)
  String? busyWith;

  /// answer / withdraw / unblock, with the person's buttons waiting
  Future<void> answer(String uid, ApiChatRespondInputAction a) => _with(uid, () => chat.respond(uid, a));   // (the person leaves the list: that says it)

  Future<void> _with(String id, Future<void> Function() work) async {
    busyWith = id;
    rebuildUi();
    try {
      await work();
    } on OcError catch (e) {
      _notes.say(e.message ?? t('auth.err.generic'));
    } finally {
      busyWith = null;
      rebuildUi();
    }
  }

  Future<void> accept(ApiPmRel r) => answer(r.uid, ApiChatRespondInputAction.accept);
  Future<void> decline(ApiPmRel r) => answer(r.uid, ApiChatRespondInputAction.decline);
  Future<void> withdraw(ApiPmRel r) => answer(r.uid, ApiChatRespondInputAction.cancel);

  Future<void> open(String uid) => locator<NavigationService>().navigateToPersonView(uid: uid);
}
