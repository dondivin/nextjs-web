import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// C10 Forward to (a full screen, as in the usual chat apps): up to 5 of my chats where I can write (not the one it
/// comes from); back to the conversation once sent.
class ForwardViewModel extends ReactiveViewModel with OcTexts {
  ForwardViewModel({required this.message});

  final ApiMessage message;
  void done() => locator<NavigationService>().back();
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
      locator<ToastService>().show(t('fwd.max', {'n': max}));
      return;
    } else {
      picked.add(id);
    }
    rebuildUi();
  }

  String get sendLabel => picked.isEmpty ? t('fwd.send') : t('fwd.sendN', {'n': picked.length});

  Future<void> send() async {
    if (picked.isEmpty) {
      locator<ToastService>().show(t('fwd.err.none'));
      return;
    }
    setBusy(true);
    try {
      final r = await chat.forward(message, List.of(picked));
      final toast = locator<ToastService>();
      if (r.failed.isNotEmpty) {
        toast.show(r.failed.first.error, kind: OcToastKind.bad);
      } else if (r.sent == 1) {
        toast.show(t('fwd.done1', {'name': chat.rooms.firstWhere((x) => x.id == picked.first, orElse: () => rooms.first).title}), kind: OcToastKind.ok);
      } else {
        toast.show(t('fwd.done', {'n': r.sent}), kind: OcToastKind.ok);
      }
      done();
    } on OcError catch (e) {
      locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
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
