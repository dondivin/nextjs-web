import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/page_note_service.dart';
import '../../common/oc_form_model.dart';

/// C10 Forward to: up to 5 of my chats where I can write (not the one it comes from).
class ForwardSheetModel extends ReactiveViewModel with OcTexts {
  ForwardSheetModel({required this.message, required this.done});

  final ApiMessage message;
  final void Function() done;
  final chat = locator<ChatService>();
  final search = TextEditingController();

  static const max = 5;

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  final picked = <String>[];

  List<OcRoom> get rooms {
    final from = OcRoomIds.app(message.room, uid: chat.uid, staff: chat.staff);
    final q = search.text.trim().toLowerCase();
    return chat
        .rows(OcRoomFilter.all)
        .map((r) => r.room)
        .followedBy(chat.rows(OcRoomFilter.matches).map((r) => r.room))
        .where((r) => r.id != from && chat.gate(r.id) == null && (q.isEmpty || r.title.toLowerCase().contains(q)))
        .toList();
  }

  void toggle(String id) {
    if (picked.contains(id)) {
      picked.remove(id);
    } else if (picked.length >= max) {
      locator<PageNoteService>().say(t('fwd.max', {'n': max}));
      return;
    } else {
      picked.add(id);
    }
    rebuildUi();
  }

  String get sendLabel => picked.isEmpty ? t('fwd.send') : t('fwd.sendN', {'n': picked.length});

  Future<void> send() async {
    if (picked.isEmpty) {
      locator<PageNoteService>().say(t('fwd.err.none'));
      return;
    }
    setBusy(true);
    try {
      final r = await chat.forward(message, List.of(picked));
      if (r.failed.isNotEmpty) locator<PageNoteService>().say(r.failed.first.error);
      done();
    } on OcError catch (e) {
      locator<PageNoteService>().say(e.message ?? t('auth.err.generic'));
    } finally {
      setBusy(false);
    }
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }
}
