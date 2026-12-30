import 'package:flutter/material.dart';

import '../../app/app.locator.dart';
import '../../models/chat_room.dart';
import '../../models/space.dart';
import '../../services/api/generated/api_models.g.dart' show ApiGroupStatus;
import '../../services/chat_service.dart';
import 'oc_form_model.dart';

/// How a chat and its files are named on the storage pages (Data and storage, a chat's storage).
mixin OcSpaceLabels on OcTexts {
  final chat = locator<ChatService>();

  static const icons = {
    OcFileKind.photo: Icons.photo_outlined,
    OcFileKind.video: Icons.videocam_outlined,
    OcFileKind.doc: Icons.description_outlined,
    OcFileKind.voice: Icons.mic_none_rounded,
  };

  String kindLabel(OcFileKind k) => t(switch (k) {
        OcFileKind.photo => 'app.data.photos',
        OcFileKind.video => 'app.data.videos',
        OcFileKind.doc => 'app.data.docs',
        OcFileKind.voice => 'app.data.voice',
      });

  /// the chat of [stored] (the server's room id), when it is still one of mine
  OcRoom? roomOf(String stored) {
    final id = OcRoomIds.app(stored, uid: chat.uid, staff: chat.staff);
    return chat.rooms.where((r) => r.id == id).firstOrNull;
  }

  /// its name and picture; a person I no longer chat with by their name, anything else is "Older chat"
  OcRoomPicture pictureOf(String stored) {
    final r = roomOf(stored);
    if (r != null) return chat.roomPicture(r);
    final id = OcRoomIds.app(stored, uid: chat.uid, staff: chat.staff) ?? '', other = OcRoomIds.pmUid(id) ?? OcRoomIds.supUid(id);
    return other != null ? chat.personPicture(other) : (name: t('app.data.oldChat'), gradient: null, photo: null, online: false);
  }

  /// I'm still in this chat: its files can be downloaded again
  bool isIn(String stored) {
    final r = roomOf(stored);
    return r != null && (r.group == null || r.group!.status == ApiGroupStatus.member);
  }
}
