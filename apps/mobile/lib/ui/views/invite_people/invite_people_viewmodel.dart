import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/room_service.dart';
import '../../../services/page_note_service.dart';
import '../../common/oc_form_model.dart';

/// E6 Invite people: the people I chat with who are not in it yet, or anyone by username (`people {q, room}`); invite each one.
class InvitePeopleViewModel extends ReactiveViewModel with OcTexts {
  InvitePeopleViewModel({required this.groupId});

  final String groupId;
  final chat = locator<ChatService>();
  final query = TextEditingController();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  /// who is in it already (what the phone kept, then the server's answer)
  final _inside = <String>{};
  Future<void> load() async {
    final rooms = locator<RoomService>();
    void take(ApiRoomInfoResult? i) {
      _inside.addAll([for (final m in i?.members ?? const <ApiRoomInfoResultMembersItem>[]) m.uid]);
      if (!disposed) rebuildUi();
    }

    take(await rooms.keptInfo(groupId));
    try {
      take(await rooms.info(groupId));
    } on OcError catch (_) {
      // (offline: what was kept; the server refuses someone who is in it already)
    }
  }

  bool get finding => query.text.trim().length >= 2;

  /// found by typing, else the people I chat with
  List<({String uid, OcRoomPicture picture})> get shown => finding
      ? [for (final x in people) (uid: x.uid, picture: (name: x.name, gradient: x.gradient ?? x.color, photo: photo(x), online: false))]
      : [for (final x in chat.contacts) if (!_inside.contains(x) || invited.contains(x)) (uid: x, picture: chat.personPicture(x))];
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
        locator<PageNoteService>().say(e.message ?? t('auth.err.generic'));
      }
      searching = false;
      rebuildUi();
    });
  }

  String? photo(ApiPerson x) => x.avatarUrl == null || x.avatarUrl!.isEmpty ? null : locator<ApiService>().fileUrl(x.avatarUrl!);

  String? busyWith;

  Future<void> invite(String uid) async {
    busyWith = uid;
    rebuildUi();
    try {
      await locator<RoomService>().member(groupId, uid, ApiRoomMemberInputAction.invite);
      invited.add(uid);
    } on OcError catch (e) {
      locator<PageNoteService>().say(e.message ?? t('auth.err.generic'));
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
