import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/room_service.dart';
import '../../../services/session_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// E8 Join by link (E8x when it doesn't work). Signed out: sign in first, then join.
class JoinLinkViewModel extends BaseViewModel with OcTexts {
  JoinLinkViewModel({required this.token});

  final String token;
  final _nav = locator<NavigationService>();

  bool broken = false;
  bool get signedIn => locator<SessionService>().signedIn;

  Future<void> join() async {
    if (!signedIn) {
      await _nav.navigateToSignInView();
      if (!signedIn) return;
    }
    try {
      final r = await runBusyFuture(locator<RoomService>().joinLink(token), throwException: true);
      locator<ToastService>().show(t('rooms.joinedByLink', {'name': r.name}), kind: OcToastKind.ok);
      await _nav.replaceWithConversationView(roomId: OcRoomIds.group(r.id));
    } on OcError catch (e) {
      if (e.status == 404 || e.status == 400 || e.status == 403) {
        broken = true;
        rebuildUi();
      } else {
        locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
      }
    }
  }

  Future<void> toChats() async => _nav.clearStackAndShow(Routes.chatListView);
  void search() => _nav.replaceWithSearchView();
}
