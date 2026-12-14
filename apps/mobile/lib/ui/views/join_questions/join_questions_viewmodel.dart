import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/room_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// E2 Join a group: its rules and its questions; send → `group-join` (or `group-answers` when [edit]).
class JoinQuestionsViewModel extends OcFormModel {
  JoinQuestionsViewModel({required this.groupId, this.edit = false}) {
    // my earlier answers, to change them
    group?.myAnswers?.forEach((q, a) {
      final question = questions.where((x) => x.id == q).firstOrNull;
      if (question?.kind == ApiQuestionKind.choice) {
        choices[q] = a;
      } else {
        field(q).text = a;
      }
    });
  }

  final String groupId;
  final bool edit;
  final chat = locator<ChatService>();

  static const answerMax = 30;

  ApiGroup? get group => chat.groupOf(OcRoomIds.group(groupId));
  String get name => group?.name ?? '';
  String get rules => group?.rules ?? '';
  List<ApiQuestion> get questions => group?.questions ?? const [];

  /// picked choices: question id → option
  final choices = <String, String>{};

  void pick(String q, String option) {
    choices[q] = option;
    errors.remove(q);
    rebuildUi();
  }

  String answerOf(ApiQuestion q) => q.kind == ApiQuestionKind.choice ? (choices[q.id] ?? '') : value(q.id).trim();

  String? badgeNote(ApiQuestion q) => switch (q.badge) {
        ApiQuestionBadge.everyone => t('app.badgeEveryone'),
        ApiQuestionBadge.admins => t('app.badgeAdmins'),
        _ => null,
      };

  @override
  bool check() {
    var ok = true;
    for (final q in questions) {
      final a = answerOf(q);
      if (q.required && a.isEmpty) {
        errors[q.id] = t('rooms.err.q.required');
        ok = false;
      } else if (a.runes.length > answerMax) {
        errors[q.id] = t('rooms.err.q.long', {'n': answerMax});
        ok = false;
      }
    }
    return ok;
  }

  Future<void> send() async {
    final answers = {for (final q in questions) if (answerOf(q).isNotEmpty) q.id: answerOf(q)};
    ApiGroupJoinResultStatus? status;
    final ok = await submit(() async {
      if (edit) {
        await locator<RoomService>().answer(groupId, answers);
      } else {
        status = await locator<RoomService>().join(groupId, answers: answers);
      }
    });
    if (!ok) return;
    final toast = locator<ToastService>();
    if (edit) {
      toast.show(t('app.answersSaved'), kind: OcToastKind.ok);
      locator<NavigationService>().back();
    } else if (status == ApiGroupJoinResultStatus.member) {
      toast.show(t('groups.joined', {'name': name}), kind: OcToastKind.ok);
      await locator<NavigationService>().replaceWithConversationView(roomId: OcRoomIds.group(groupId));
    } else {
      toast.show(t('groups.requested'), kind: OcToastKind.ok);
      locator<NavigationService>().back();
    }
  }
}
