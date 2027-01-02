import 'dart:async';

import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/translate_service.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/room_service.dart';
import '../../../services/page_note_service.dart';
import '../../common/oc_gallery.dart';
import '../../common/oc_media_spots.dart';
import '../../common/oc_open_chat.dart';
import '../../common/oc_form_model.dart';
import '../../common/oc_join.dart';
import '../../common/profile_photo.dart';

/// E1 Group info: about a group / channel, its members, and what I can do (join, mute, answers, manage, leave).
class GroupInfoViewModel extends ReactiveViewModel with OcTexts {
  GroupInfoViewModel({required this.groupId});

  final String groupId;
  final chat = locator<ChatService>();
  final _rooms = locator<RoomService>();
  final _nav = locator<NavigationService>();
  final _translate = locator<TranslateService>()..ready().ignore();
  final _notes = locator<PageNoteService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat, _translate];

  ApiGroup? get group => chat.groupOf(OcRoomIds.group(groupId));

  /// an end-to-end encrypted group
  bool get encrypted => group?.e2ee == true;
  ApiRoomInfoResult? info;
  bool failed = false;

  /// what the phone kept from last time shows at once; the fresh answer replaces it (offline: the kept one stays, quietly)
  Future<void> load() async {
    info ??= await _rooms.keptInfo(groupId);
    if (info != null) rebuildUi();
    try {
      info = await _rooms.info(groupId);
      failed = false;
    } on OcError catch (e) {
      if (info == null || !e.offline) {
        failed = info == null;
        _notes.say(e.message ?? t('auth.err.generic'));
      }
    }
    rebuildUi();
  }

  String get name => group?.name ?? info?.name ?? '';
  String get description => group?.description ?? info?.description ?? '';
  String get rules => group?.rules ?? info?.rules ?? '';
  String? get photo => group?.photo == null || group!.photo!.isEmpty ? null : locator<ApiService>().fileUrl(group!.photo!);
  String? get gradient => group?.gradient;
  ApiGroupKind get kind => group?.kind ?? info?.kind ?? ApiGroupKind.group;

  /// a text in the words of a group or of a channel
  String word(String key, [Map<String, Object> vars = const {}]) => roomText(kind, key, vars);

  String get subtitle => groupSize(kind, group?.members ?? info?.count ?? info?.members.length ?? 0);

  String get howToJoin => switch (group?.join ?? info?.join) { ApiGroupJoin.request => word('gi.join.request'), ApiGroupJoin.invite => t('gi.join.invite'), _ => word('gi.join.open') };

  bool get member => group?.status == ApiGroupStatus.member;
  bool get admin => (group?.isAdmin ?? false) || chat.canEdit;
  bool get owner => group?.isOwner ?? false;
  bool get muted => chat.mutedRooms.contains(OcRoomIds.group(groupId));
  /// waiting for the admins
  bool get requested => group?.status == ApiGroupStatus.requested;

  /// "Join" (open, invited) or "Request to join"
  String get joinLabel => groupJoin(group);

  bool get hasQuestions => (group?.questions ?? const []).isNotEmpty;

  /// the group keeps its members apart (its choice, off by default): only the admins are listed, and the other
  /// members can't be opened (the server leaves them out; admins still see everyone)
  bool get membersHidden => info != null && info!.contact == false;

  /// owner first, then admins, then members, A→Z
  List<ApiRoomInfoResultMembersItem> get members {
    final list = List.of(info?.members ?? const <ApiRoomInfoResultMembersItem>[]);
    int rank(ApiRoomInfoResultMembersItem m) => m.role == ApiRoomInfoResultMembersItemRole.owner ? 0 : m.role == ApiRoomInfoResultMembersItemRole.admin ? 1 : 2;
    list.sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : chat.nameOf(a.uid).toLowerCase().compareTo(chat.nameOf(b.uid).toLowerCase()));
    return list;
  }

  String roleOf(ApiRoomInfoResultMembersItem m) => [
        if (m.role == ApiRoomInfoResultMembersItemRole.owner) t('rooms.owner'),
        if (m.role == ApiRoomInfoResultMembersItemRole.admin) t('gi.admin'),
        if (m.team == true) t('gi.team'),
        if (m.uid == chat.uid) t('chat.you'),
      ].join(' · ');

  /// their answers here that show as a badge
  List<String> badges(String uid) => chat.badgesOf(OcRoomIds.group(groupId), uid);

  String? photoOf(String uid) {
    final u = chat.profiles[uid]?.avatarUrl;
    return u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
  }

  // ---- actions ----
  Future<bool> _guard(Future<void> Function() work) async {
    try {
      await runBusyFuture(work(), throwException: true);
      return true;
    } on OcError catch (e) {
      _notes.say(e.message ?? t('auth.err.generic'));
      return false;
    }
  }

  /// join or ask; with questions → E2 first
  Future<void> join() async {
    ApiGroupJoinResultStatus? status;
    if (!await _guard(() async => status = await OcJoin.go(groupId))) return;
    if (status == null) return;   // (at the questions)
    if (status == ApiGroupJoinResultStatus.member) return openChat();   // (in: straight to its chat)
    unawaited(load());
  }

  bool get invited => group != null && OcJoined.invited(group!);

  /// no to the invitation (who sent it isn't told): back to where I came from
  Future<void> decline() async {
    if (await _guard(() => chat.leave(groupId))) _nav.back();
  }

  Future<void> openChat() => OcOpenChat.go(OcRoomIds.group(groupId));
  Future<void> searchChat() => OcOpenChat.go(OcRoomIds.group(groupId), searching: true);

  Future<void> setMuted(bool on) => _guard(() => chat.setMuted(OcRoomIds.group(groupId), on));

  Future<void> leave() async {
    final ok = await locator<DialogService>().showCustomDialog(
      variant: DialogType.confirm,
      title: word('groups.leaveConfirm', {'name': name}),
      description: word('groups.leaveText'),
      mainButtonTitle: word('groups.leave'),
      secondaryButtonTitle: t('search.cancel'),
      data: true,
    );
    if (ok?.confirmed != true) return;
    if (!await _guard(() => chat.leave(groupId))) return;   // (still in it: the page says why)
    await _nav.clearStackAndShow(Routes.chatListView);
  }

  bool get showTimer => chat.hasTimer(OcRoomIds.group(groupId));
  String get timer => chat.timerLabel(chat.timerOf(OcRoomIds.group(groupId)));
  void openTimer() => _nav.navigateToTimerView(room: OcRoomIds.group(groupId));
  String get _trRoom => OcRoomIds.group(groupId);
  bool get canTranslate => _translate.can(_trRoom);
  String? get translated => _translate.auto(_trRoom) ? t('tr.autoOn') : null;
  Future<void> openTranslate() async => _nav.navigateToTranslateLangView(room: _trRoom);
  Future<void> openWallpaper() async => _nav.navigateToWallpaperView(room: OcRoomIds.group(groupId));
  void answers() => _nav.navigateToJoinQuestionsView(groupId: groupId, edit: true);
  Future<void> manage() async {
    await (kind == ApiGroupKind.channel ? _nav.navigateToChannelFormView(groupId: groupId) : _nav.navigateToGroupFormView(groupId: groupId));
    unawaited(load());
  }

  Future<void> manageMembers() async {
    await _nav.navigateToRoomMembersView(groupId: groupId);
    unawaited(load());
  }

  void invite() => _nav.navigateToInvitePeopleView(groupId: groupId);
  void inviteLink() => _nav.navigateToInviteLinkView(groupId: groupId);
  final spots = OcMediaSpots();
  void openPhoto() {
    if (photo != null) _nav.navigateToMediaViewerView(gallery: OcOnePhoto(url: photo!, title: name, closeLabel: t('md.close'), spots: spots), start: OcOnePhoto.id);
  }

  /// an admin adds or changes the picture right here (taking it away: in the settings)
  bool photoBusy = false;
  Future<void> changePhoto() async {
    final file = await pickProfilePhoto(title: t(photo == null ? 'rooms.photoAdd' : 'rooms.photoChange'));
    if (file == null) return;
    photoBusy = true;
    rebuildUi();
    try {
      await _rooms.photo(groupId, file);
    } on OcError catch (e) {
      _notes.say(e.offline ? t('chat.offline') : e.message ?? t('auth.err.generic'));
    } finally {
      photoBusy = false;
      rebuildUi();
    }
  }

  void openPerson(String uid) => _nav.navigateToPersonView(uid: uid, room: OcRoomIds.group(groupId));
  void back() => _nav.back();
}
