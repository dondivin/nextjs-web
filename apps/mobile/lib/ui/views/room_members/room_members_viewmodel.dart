import 'dart:async';

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/menu_service.dart';
import '../../../services/room_service.dart';
import '../../../services/page_note_service.dart';
import '../../widgets/common/oc_message_menu.dart';
import '../../common/oc_form_model.dart';

/// E5 Members & requests (admins): members (owner, co-admins, members), requests with answers, invitations.
class RoomMembersViewModel extends BaseViewModel with OcTexts {
  RoomMembersViewModel({required this.groupId});

  final String groupId;
  final chat = locator<ChatService>();
  final _rooms = locator<RoomService>();
  final _notes = locator<PageNoteService>();

  ApiRoomMembersResult? data;
  int tab = 0;
  void setTab(int i) {
    tab = i;
    rebuildUi();
  }

  ApiGroup? get group => chat.groupOf(OcRoomIds.group(groupId));
  bool get canAdmin => (group?.isOwner ?? false) || chat.canEdit;

  /// what the phone kept from last time shows at once; the fresh answer replaces it (offline: the kept one stays, quietly)
  Future<void> load() async {
    data ??= await _rooms.keptMembers(groupId);
    if (data != null) rebuildUi();
    try {
      data = await _rooms.members(groupId);
    } on OcError catch (e) {
      if (data == null || !e.offline) _notes.say(e.message ?? t('auth.err.generic'));
    }
    rebuildUi();
  }

  List<ApiRoomMemberRow> _with(String status) => (data?.list ?? const []).where((r) => r.status == status).toList();

  List<ApiRoomMemberRow> get members {
    final list = _with('member');
    int rank(ApiRoomMemberRow r) => r.owner ? 0 : r.admin ? 1 : 2;
    list.sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : name(a.uid).toLowerCase().compareTo(name(b.uid).toLowerCase()));
    return list;
  }

  List<ApiRoomMemberRow> get requests => _with('requested');
  List<ApiRoomMemberRow> get invited => _with('invited');

  String name(String uid) => chat.realName(uid);
  String? gradient(String uid) => chat.profiles[uid]?.gradient;
  String? photo(String uid) {
    final u = chat.profiles[uid]?.avatarUrl;
    return u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
  }

  String role(ApiRoomMemberRow r) => [
        if (r.owner) t('rooms.owner'),
        if (r.admin && !r.owner) t('rooms.coadmin'),
        if (r.team == true) t('gi.team'),
        if (r.uid == chat.uid) t('chat.you'),
      ].join(' · ');

  /// "Block C · Kofi" — their answers, in question order
  String answers(ApiRoomMemberRow r) {
    final a = r.answers ?? const {};
    return [for (final q in data?.questions ?? const <ApiQuestion>[]) if ((a[q.id] ?? '').isNotEmpty) a[q.id]!].join(' · ');
  }

  /// under their name: what they are here, and what they answered
  String about(ApiRoomMemberRow r) => [if (tab == 0 && role(r).isNotEmpty) role(r), if (answers(r).isNotEmpty) answers(r)].join(' · ');

  String? busyWith;

  Future<void> act(ApiRoomMemberRow r, ApiRoomMemberInputAction action) async {
    busyWith = r.uid;
    rebuildUi();
    try {
      await _rooms.member(groupId, r.uid, action);
      await load();
    } on OcError catch (e) {
      _notes.say(e.message ?? t('auth.err.generic'));
    } finally {
      busyWith = null;
      rebuildUi();
    }
  }

  /// a member's options: co-admin (owner / team), remove (admins), their card
  Future<void> options(ApiRoomMemberRow r) async {
    if (r.uid == chat.uid) return;
    final res = await locator<MenuService>().show(
      title: name(r.uid),
      description: answers(r).isEmpty ? null : answers(r),
      closeLabel: t('md.close'),
      actions: [
        OcMenuAction(id: 'card', label: t('gi.about'), icon: Icons.person_outline_rounded),
        if (canAdmin && !r.owner) r.admin ? OcMenuAction(id: 'unadmin', label: t('rooms.unAdmin'), icon: Icons.remove_moderator_outlined) : OcMenuAction(id: 'admin', label: t('rooms.makeAdmin'), icon: Icons.add_moderator_outlined),
        if (!r.owner) OcMenuAction(id: 'remove', label: t('rooms.remove'), icon: Icons.person_remove_outlined, danger: true),
      ],
    );
    switch (res) {
      case 'card':
        await locator<NavigationService>().navigateToPersonView(uid: r.uid, room: OcRoomIds.group(groupId));
      case 'admin':
        await act(r, ApiRoomMemberInputAction.admin);
      case 'unadmin':
        await act(r, ApiRoomMemberInputAction.unadmin);
      case 'remove':
        final ok = await locator<DialogService>().showCustomDialog(
          variant: DialogType.confirm,
          title: roomText(group?.kind, 'rooms.removeConfirm', {'name': name(r.uid)}),
          mainButtonTitle: t('rooms.remove'),
          secondaryButtonTitle: t('search.cancel'),
          data: true,
        );
        if (ok?.confirmed == true) await act(r, ApiRoomMemberInputAction.remove);
    }
  }

  Future<void> invite() async {
    await locator<NavigationService>().navigateToInvitePeopleView(groupId: groupId);
    unawaited(load());
  }

  void inviteLink() => locator<NavigationService>().navigateToInviteLinkView(groupId: groupId);
}
