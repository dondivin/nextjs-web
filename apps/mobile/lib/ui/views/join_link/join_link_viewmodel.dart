import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/page_note_service.dart';
import '../../../services/room_service.dart';
import '../../../services/session_service.dart';
import '../../common/oc_form_model.dart';

/// E8 Join by link: which group it is first (nobody joins something without a name), then Join. E8x when the link doesn't work.
/// Signed out: sign in first, then join.
class JoinLinkViewModel extends BaseViewModel with OcTexts {
  JoinLinkViewModel({required this.token});

  final String token;
  final _nav = locator<NavigationService>();
  final _rooms = locator<RoomService>();

  /// null: still being asked for, or it couldn't be ([problem], [noName])
  ApiJoinLookResultRoom? room;

  /// the link leads nowhere: reset, turned off, or the group is gone
  bool broken = false;

  /// a server that can't say yet what a link leads to
  bool noName = false;

  /// why the group couldn't be shown (no internet…): the page offers to try again
  String? problem;

  bool get looking => room == null && !broken && !noName && problem == null;
  bool get signedIn => locator<SessionService>().signedIn;
  bool get joined => signedIn && room?.joined == true;
  bool get _channel => room?.kind == ApiGroupKind.channel;

  String? get photo => room?.photo == null || room!.photo!.isEmpty ? null : locator<ApiService>().fileUrl(room!.photo!);
  String get over => joined ? t(_channel ? 'app.invited.follows' : 'app.invited.inGroup') : roomText(room?.kind, 'app.joinByLink');
  String get size => groupSize(room!.kind, room!.members);

  /// what the button does
  String? get what => joined
      ? null
      : !signedIn
          ? roomText(room!.kind, 'app.invited.signIn', {'name': room!.name})
          : t(_channel ? 'app.invited.follow' : 'app.invited.group');

  String get button => joined ? t('pm.openChat') : signedIn ? roomText(room?.kind, 'groups.join') : t('auth.submitSignIn');

  Future<void> load() async {
    problem = null;
    rebuildUi();
    try {
      room = await _rooms.lookLink(token);
      broken = room == null;
    } on OcError catch (e) {
      if (e.status == 404) {
        noName = true;
      } else {
        problem = e.message ?? t(e.offline ? 'chat.offline' : 'auth.err.generic');
      }
    }
    if (!disposed) rebuildUi();
  }

  Future<void> join() async {
    if (joined) return _open(room!.id);
    if (!signedIn) {
      await _nav.navigateToSignInView();
      if (!signedIn) return;
    }
    try {
      final r = await runBusyFuture(_rooms.joinLink(token), throwException: true);
      await _open(r.id);
    } on OcError catch (e) {
      if (e.status == 404) {
        broken = true;
        rebuildUi();
      } else {
        locator<PageNoteService>().say(e.message ?? t('auth.err.generic'));
      }
    }
  }

  Future<void> _open(String id) async => _nav.replaceWithConversationView(roomId: OcRoomIds.group(id));

  /// back to where the link was opened
  void close() => _nav.back();
  void toChats() => _nav.popUntil((r) => r.isFirst);
}
