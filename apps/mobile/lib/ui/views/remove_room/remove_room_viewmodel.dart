import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/room_service.dart';
import '../../common/oc_form_model.dart';

/// E9 Archive or delete a room (owner / team). Deleting needs the room's name typed, then a confirm.
class RemoveRoomViewModel extends OcFormModel {
  RemoveRoomViewModel({required this.groupId}) {
    field('name').addListener(rebuildUi);
  }

  final String groupId;
  ApiRoomRemoveInputMode mode = ApiRoomRemoveInputMode.archive;

  ApiGroup? get _group => locator<ChatService>().groupOf(OcRoomIds.group(groupId));
  String get name => _group?.name ?? '';
  ApiGroupKind? get kind => _group?.kind;
  bool get deleting => mode == ApiRoomRemoveInputMode.delete;
  bool get nameMatches => value('name').trim() == name.trim();

  void pick(ApiRoomRemoveInputMode m) {
    mode = m;
    rebuildUi();
  }

  @override
  bool check() => !deleting || nameMatches;

  Future<void> go() async {
    final ok = await locator<DialogService>().showCustomDialog(
      variant: DialogType.confirm,
      title: deleting ? t('rooms.deleteConfirm', {'name': name}) : t('rooms.archiveConfirm', {'name': name}),
      mainButtonTitle: deleting ? t('rooms.delete') : t('rooms.archive'),
      secondaryButtonTitle: t('search.cancel'),
      data: deleting,
    );
    if (ok?.confirmed != true) return;
    final done = await submit(() => locator<RoomService>().remove(groupId, mode));
    if (!done) return;
    await locator<NavigationService>().clearStackAndShow(Routes.chatListView);
  }
}
