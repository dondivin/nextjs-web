import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/room_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// E6 Invite people: search members by username (`people {q, room}`), invite each one.
class InvitePeopleViewModel extends BaseViewModel with OcTexts {
  InvitePeopleViewModel({required this.groupId});

  final String groupId;
  final chat = locator<ChatService>();
  final query = TextEditingController();
  Timer? _debounce;
  int _seq = 0;

  List<ApiPerson> people = const [];
  final invited = <String>{};
  bool searching = false;

  void changed(String _) {
    _debounce?.cancel();
    final q = query.text.trim();
    if (q.length < 2) {
      people = const [];
      searching = false;
      rebuildUi();
      return;
    }
    searching = true;
    rebuildUi();
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final mine = ++_seq;
      try {
        final r = await locator<RoomService>().findPeople(groupId, q);
        if (mine != _seq) return;
        people = r.where((x) => x.uid != chat.uid).toList();
      } on OcError catch (e) {
        locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
      }
      searching = false;
      rebuildUi();
    });
  }

  String? photo(ApiPerson x) => x.avatarUrl == null || x.avatarUrl!.isEmpty ? null : locator<ApiService>().fileUrl(x.avatarUrl!);

  String? busyWith;

  Future<void> invite(ApiPerson x) async {
    busyWith = x.uid;
    rebuildUi();
    try {
      await locator<RoomService>().member(groupId, x.uid, ApiRoomMemberInputAction.invite);
      invited.add(x.uid);
      locator<ToastService>().show(t('rooms.invitedToast', {'name': x.name}), kind: OcToastKind.ok);
    } on OcError catch (e) {
      locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    } finally {
      busyWith = null;
      rebuildUi();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    query.dispose();
    super.dispose();
  }
}
