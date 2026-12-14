import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// D3 Chat requests: Received (accept / decline) and Sent (withdraw). The stream keeps both lists current.
class RequestsViewModel extends ReactiveViewModel with OcTexts {
  RequestsViewModel({this.sentTab = false});

  final chat = locator<ChatService>();
  final _toast = locator<ToastService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  bool sentTab;
  void showSent(bool v) {
    sentTab = v;
    rebuildUi();
  }

  List<ApiPmRel> get received => chat.requests;
  List<ApiPmRel> get sent => chat.sentRequests;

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

  /// answer / withdraw / unblock, with the person's buttons waiting and a toast after
  Future<void> answer(String uid, ApiChatRespondInputAction a, String done) async {
    busyWith = uid;
    rebuildUi();
    try {
      await chat.respond(uid, a);
      _toast.show(done, kind: OcToastKind.ok);
    } on OcError catch (e) {
      _toast.show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    } finally {
      busyWith = null;
      rebuildUi();
    }
  }

  Future<void> accept(ApiPmRel r) => answer(r.uid, ApiChatRespondInputAction.accept, t('pm.acceptedMine', {'name': name(r.uid)}));
  Future<void> decline(ApiPmRel r) => answer(r.uid, ApiChatRespondInputAction.decline, t('pm.declinedMine'));
  Future<void> withdraw(ApiPmRel r) => answer(r.uid, ApiChatRespondInputAction.cancel, t('pm.cancelledMine'));

  Future<void> open(String uid) => locator<NavigationService>().navigateToPersonView(uid: uid);
}
