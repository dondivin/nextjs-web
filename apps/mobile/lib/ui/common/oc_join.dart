import 'package:stacked_services/stacked_services.dart';

import '../../app/app.locator.dart';
import '../../app/app.router.dart';
import '../../models/chat_room.dart';
import '../../models/oc_error.dart';
import '../../services/api/generated/api_models.g.dart';
import '../../services/chat_service.dart';
import '../../services/config_service.dart';
import '../../services/room_service.dart';

/// "Join", "Request to join", "Follow": the same wherever the button is (the chat, the group's page), and whether I come by
/// myself or was invited. A group that asks questions shows them first (E2); they are sent with the join.
abstract final class OcJoin {
  /// The new status; null: the questions are open, and joining goes on there. Throws what the server refuses.
  static Future<ApiGroupJoinResultStatus?> go(String groupId) async {
    if (_asks(groupId)) return null;
    try {
      return await locator<RoomService>().join(groupId);
    } on OcError catch (e) {
      // (questions added since this phone last heard of the group)
      if (e.message != locator<ConfigService>().t('rooms.err.q.required')) rethrow;
      await locator<ChatService>().refreshGroups();
      if (_asks(groupId)) return null;
      rethrow;
    }
  }

  static bool _asks(String groupId) {
    if (locator<ChatService>().groupOf(OcRoomIds.group(groupId))?.questions.isNotEmpty != true) return false;
    locator<NavigationService>().navigateToJoinQuestionsView(groupId: groupId).ignore();
    return true;
  }
}
