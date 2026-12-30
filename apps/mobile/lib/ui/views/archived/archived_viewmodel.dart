import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/chat_service.dart';
import '../../../services/menu_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_message_menu.dart';
import '../../widgets/common/oc_toast.dart';

/// B6 Archived chats: they stay here (new messages too) until moved out.
class ArchivedViewModel extends ReactiveViewModel with OcTexts {
  final chat = locator<ChatService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  List<OcRoomRow> get rows => chat.archivedRows();

  String time(OcRoomRow row) => chat.listTime(row.ts);
  OcRoomPicture picture(OcRoom r) => chat.roomPicture(r);

  void open(OcRoom r) => locator<NavigationService>().navigateToConversationView(roomId: r.id);

  Future<void> actions(OcRoomRow row, {Widget? preview}) async {
    final res = await locator<MenuService>().show(
      title: preview == null ? row.room.title : null,
      preview: preview,
      closeLabel: t('md.close'),
      actions: [
        OcMenuAction(id: 'unarchive', label: t('app.unarchive'), icon: Icons.unarchive_outlined),
        if (row.isUnread)
          OcMenuAction(id: 'read', label: t('app.markRead'), icon: Icons.done_rounded)
        else if (chat.canClear(row.room.id))
          OcMenuAction(id: 'unread', label: t('app.markUnread'), icon: Icons.mark_chat_unread_outlined),
      ],
    );
    try {
      if (res == 'unarchive') await chat.setArchive(row.room.id, false);
      if (res == 'read') await chat.markSeen(row.room.id);
      if (res == 'unread') await chat.markUnread(row.room.id);
    } on OcError catch (e) {
      locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    }
  }
}
