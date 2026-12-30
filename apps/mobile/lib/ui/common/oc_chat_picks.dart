import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';

import '../../app/app.locator.dart';
import '../../models/chat_room.dart';
import '../../services/chat_service.dart';
import '../../services/page_note_service.dart';
import 'oc_form_model.dart';

/// Picking up to 5 of my chats where I can write (Forward to, Send to); drawn by `OcChatPicker`.
mixin OcChatPicks on ReactiveViewModel, OcTexts {
  static const max = 5;

  final chat = locator<ChatService>();
  final search = TextEditingController();
  final picked = <String>[];

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  /// chats that can't be picked here
  bool leavesOut(String room) => false;

  /// said when a sixth is picked
  String get maxKey => 'fwd.max';

  List<OcRoom> get rooms {
    final q = search.text.trim().toLowerCase();
    return chat
        .rows(OcRoomFilter.all)
        .map((r) => r.room)
        .followedBy(chat.rows(OcRoomFilter.matches).map((r) => r.room))
        .where((r) => !leavesOut(r.id) && chat.gate(r.id) == null && (q.isEmpty || r.title.toLowerCase().contains(q)))
        .toList();
  }

  void toggle(String id) {
    if (picked.contains(id)) {
      picked.remove(id);
    } else if (picked.length >= max) {
      locator<PageNoteService>().say(t(maxKey, {'n': max}));
      return;
    } else {
      picked.add(id);
    }
    rebuildUi();
  }

  String get sendLabel => picked.isEmpty ? t('fwd.send') : t('fwd.sendN', {'n': picked.length});

  String titleOf(String id) => chat.rooms.where((x) => x.id == id).firstOrNull?.title ?? '';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }
}
