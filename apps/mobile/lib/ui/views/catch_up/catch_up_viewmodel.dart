import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';

typedef CatchUpMatch = ({OcRoom room, List<ApiMessage> goals, int count});

/// J2 While you were away: matches that had goals since I left (jump to the goal, or read all), then the other chats
/// with new messages. Seen once opened: it comes back the next time I leave.
class CatchUpViewModel extends ReactiveViewModel with OcTexts {
  final chat = locator<ChatService>();
  final _nav = locator<NavigationService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  /// fixed when the page opens (reading chats changes the lists)
  late final DateTime? since = chat.awayAt;
  late final matches = chat.catchUpMatches();
  late final chats = chat.catchUpChats();

  String get sinceLabel => since == null ? '' : t('app.since', {'time': OcFormat.time(since!)});

  String matchStatus(OcRoom r) => chat.matchStatus(r.match!);
  String score(OcRoom r) => '${r.match!.home} ${r.match!.hs ?? 0}–${r.match!.asValue ?? 0} ${r.match!.away}';

  /// "2 goals since you left · 140 messages"
  String matchLine(CatchUpMatch x) =>
      [t(x.goals.length == 1 ? 'app.goalSince1' : 'app.goalsSince', {'n': x.goals.length}), if (x.count > 0) t('app.messagesN', {'n': x.count})].join(' · ');

  /// the first goal I missed
  int firstGoal(CatchUpMatch x) => x.goals.first.ev!.min;

  Future<void> jump(OcRoom r, int minute) => _nav.navigateToConversationView(roomId: r.id, fromMinute: minute);
  Future<void> open(OcRoom r) => _nav.navigateToConversationView(roomId: r.id);
  Future<void> readAll(OcRoom r) => chat.markSeen(r.id);

  /// leaving the page: seen
  Future<void> done() => chat.doneCatchUp();
}
