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
import '../../../services/toast_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_gallery.dart';
import '../../common/oc_media_spots.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// E1 Group info: about a group / channel, its members, and what I can do (join, mute, answers, manage, leave).
class GroupInfoViewModel extends ReactiveViewModel with OcTexts {
  GroupInfoViewModel({required this.groupId});

  final String groupId;
  final chat = locator<ChatService>();
  final _rooms = locator<RoomService>();
  final _nav = locator<NavigationService>();
  final _translate = locator<TranslateService>()..ready().ignore();
  final _toast = locator<ToastService>();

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
        _toast.show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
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

  String get subtitle {
    final n = group?.members ?? info?.count ?? info?.members.length ?? 0;
    return t(n == 1 ? 'groups.sub1' : 'groups.sub', {'kind': t('groups.kind.${kind.wire}'), 'n': OcFormat.count(n)});
  }

  String get howToJoin => switch (group?.join ?? info?.join) { ApiGroupJoin.request => t('gi.join.request'), ApiGroupJoin.invite => t('gi.join.invite'), _ => t('gi.join.open') };

  bool get member => group?.status == ApiGroupStatus.member;
  bool get admin => (group?.isAdmin ?? false) || chat.canEdit;
  bool get owner => group?.isOwner ?? false;
  bool get muted => chat.mutedRooms.contains(OcRoomIds.group(groupId));
  /// waiting for the admins
  bool get requested => group?.status == ApiGroupStatus.requested;

  /// "Join" (open, invited) or "Request to join"
  String get joinLabel => group?.status == ApiGroupStatus.invited || group?.join == ApiGroupJoin.open ? t('groups.join') : t('groups.requestJoin');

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

  String? photoOf(String uid) {
    final u = chat.profiles[uid]?.avatarUrl;
    return u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
  }

  // ---- actions ----
  Future<void> _guard(Future<void> Function() work, {String? done}) async {
    try {
      await runBusyFuture(work(), throwException: true);
      if (done != null) _toast.show(done, kind: OcToastKind.ok);
    } on OcError catch (e) {
      _toast.show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    }
  }

  /// join or ask; with questions → E2 first
  Future<void> join() async {
    if (hasQuestions) {
      await _nav.navigateToJoinQuestionsView(groupId: groupId);
      return;
    }
    final open = group?.join == ApiGroupJoin.open || group?.status == ApiGroupStatus.invited;
    await _guard(() => _rooms.join(groupId), done: open ? t('groups.joined', {'name': name}) : t('groups.requested'));
    unawaited(load());
  }

  Future<void> setMuted(bool on) => _guard(() => chat.setMuted(OcRoomIds.group(groupId), on));

  Future<void> leave() async {
    final ok = await locator<DialogService>().showCustomDialog(
      variant: DialogType.confirm,
      title: t('groups.leaveConfirm', {'name': name}),
      mainButtonTitle: t('groups.leave'),
      secondaryButtonTitle: t('search.cancel'),
      data: true,
    );
    if (ok?.confirmed != true) return;
    await _guard(() => chat.leave(groupId), done: t('groups.left', {'name': name}));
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
    await _nav.navigateToRoomFormView(groupId: groupId);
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

  void openPerson(String uid) => _nav.navigateToPersonView(uid: uid);
  void back() => _nav.back();
}
