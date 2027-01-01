import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/logger_service.dart';
import '../../common/oc_room_form.dart';

/// E3c New channel and E4c Channel settings: who can find it, how people follow it, and what they may do with its posts.
/// Rules, questions and blocked words are for groups; a channel that has some from before keeps them, and can change them.
class ChannelFormViewModel extends OcRoomForm {
  ChannelFormViewModel({super.groupId}) : super(kind: ApiGroupKind.channel) {
    hasRules = value('rules').isNotEmpty;
    hasQuestions = questions.isNotEmpty;
    hasWords = value('words').isNotEmpty;
  }

  /// it came with some (they stay on the page while they are being emptied)
  late final bool hasRules, hasQuestions, hasWords;

  /// its link, ready to share; without one the page that shows it offers to make it
  @override
  Future<String?> finish(String id) async {
    try {
      await rooms.inviteToken(id, ApiRoomInviteInputAction.get);
    } catch (e) {
      locator<LoggerService>().warn('channel: no link yet', e);
    }
    return null;
  }

  @override
  void opened(String id) => locator<NavigationService>().navigateToInviteLinkView(groupId: id);
}
