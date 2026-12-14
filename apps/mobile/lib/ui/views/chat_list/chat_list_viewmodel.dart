import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../constants/oc_env.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/break_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/menu_service.dart';
import '../../../services/config_service.dart';
import '../../../services/live_service.dart';
import '../../../services/session_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/format.dart';
import '../../widgets/common/oc_message_menu.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// How a room's picture is drawn.

/// B1 Chat list (B1m/B1l tabs, B1g guest, B1x offline, B3 online strip, B4 requests, B6 row actions).
class ChatListViewModel extends ReactiveViewModel with OcTexts {
  final chat = locator<ChatService>();
  final _live = locator<LiveService>();
  final _session = locator<SessionService>();
  final _config = locator<ConfigService>();
  final _nav = locator<NavigationService>();
  final _menus = locator<MenuService>();
  final _dialogs = locator<DialogService>();
  final _toast = locator<ToastService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat, _live, _session, _config, _break];

  OcRoomFilter filter = OcRoomFilter.all;
  void setFilter(OcRoomFilter f) {
    filter = f;
    rebuildUi();
  }

  bool get loading => !chat.ready && !onBreak;

  // ---- I7 on a break: chats paused, nobody sees me online ----
  final _break = locator<BreakService>();
  bool get onBreak => _break.on && !guest;
  String get breakUntil => _break.until == null ? '' : t('app.breakUntil', {'time': OcFormat.until(_break.until!, BreakService.now())});
  Future<void> endBreak() => _break.stop();
  bool get guest => !_session.signedIn;
  String get siteName => _config.config?.siteName ?? 'OddsClub';
  String get myName => _session.name ?? '';
  String? get myGradient => chat.uid == null ? null : chat.profiles[chat.uid]?.gradient;
  String? get myPhoto => chat.uid == null ? null : chat.personPicture(chat.uid!).photo;

  List<OcRoomRow> get rows => chat.rows(filter);

  /// match tabs show cards
  bool get matchTab => filter == OcRoomFilter.matches || filter == OcRoomFilter.live || filter == OcRoomFilter.upcoming;

  String tabLabel(OcRoomFilter f) => switch (f) {
        OcRoomFilter.all => t('chat.filter.all'),
        OcRoomFilter.matches => chat.matchUnread > 0 && filter != OcRoomFilter.matches ? '${t('chat.filter.matches')} ${OcFormat.compact(chat.matchUnread)}' : t('chat.filter.matches'),
        OcRoomFilter.live => chat.liveCount > 0 ? '${t('chat.filter.live')} ${chat.liveCount}' : t('chat.filter.live'),
        OcRoomFilter.upcoming => t('chat.filter.upcoming'),
        OcRoomFilter.groups => t('app.tab.groups'),
        OcRoomFilter.unread => t('app.tab.unread'),
      };

  /// tabs worth showing: groups only when there are groups
  List<OcRoomFilter> get tabs => [
        OcRoomFilter.all,
        OcRoomFilter.matches,
        OcRoomFilter.live,
        OcRoomFilter.upcoming,
        if (chat.groups.isNotEmpty) OcRoomFilter.groups,
        if (!guest) OcRoomFilter.unread,
      ];

  // ---- B1x offline / connecting ----
  bool get offline => !onBreak && chat.ready && (chat.fromKept || _live.state == OcLiveState.unavailable);
  String get offlineText => t('app.offlineSince', {'time': chat.dataAt == null ? '' : OcFormat.time(chat.dataAt!)});
  void retry() => _live.restart();
  Future<void> refresh() async {
    _live.restart();
    await Future<void>.delayed(const Duration(milliseconds: 600));
  }

  // ---- B3 online now ----
  List<String> get online {
    final ids = chat.onlineIds.toList();
    ids.sort((a, b) {
      final sa = chat.profiles[a]?.staff == true ? 0 : 1, sb = chat.profiles[b]?.staff == true ? 0 : 1;
      return sa != sb ? sa - sb : chat.nameOf(a).toLowerCase().compareTo(chat.nameOf(b).toLowerCase());
    });
    return ids;
  }

  String get onlineTitle => '${t('people.online')} · ${chat.onlineIds.length}';
  String? get guestsLine => chat.guestsOnline > 0 ? t('people.guests', {'n': chat.guestsOnline}) : null;

  OcRoomPicture person(String id) => chat.personPicture(id);

  // ---- B4 requests ----
  List<ApiPmRel> get requests => chat.requests;
  String get requestsTitle => requests.length == 1 ? t('app.requests1') : t('app.requests', {'n': requests.length});
  String get requestsWho {
    final names = requests.take(2).map((r) => chat.nameOf(r.uid)).join(', ');
    final more = requests.length - 2;
    if (requests.length == 1) return t('app.requestsWho1', {'name': names});
    return more > 0 ? t('app.requestsWhoMore', {'names': names, 'n': more}) : t('app.requestsWho', {'names': names});
  }

  Future<void> openRequests() => _nav.navigateToRequestsView();

  Future<void> openPerson(String uid) => _nav.navigateToPersonView(uid: uid);

  // ---- rows ----
  OcRoomPicture picture(OcRoom r) => chat.roomPicture(r);

  String time(OcRoomRow row) => chat.listTime(row.ts);

  /// "Partner", "Channel"
  List<String> tags(OcRoom r) => [
        if (r.kind == OcRoomKind.support) t('chat.partnerTag'),
        if (r.channel) t('groups.channelTag'),
      ];

  String rowLabel(OcRoomRow row) {
    final base = row.unread > 0 ? t('chat.roomUnreadAria', {'title': row.room.title, 'n': row.unread}) : row.room.title;
    return chat.isPinned(row.room.id) ? '$base, ${t('app.pinnedLabel')}' : base;
  }

  // ---- match cards ----
  String matchStatus(ApiMatch m) => chat.matchStatus(m);

  String matchInfo(OcRoomRow row) {
    final m = row.room.match!;
    final league = m.league ?? t('chat.eventRoom');
    return row.here > 0 ? '$league · ${t('app.here', {'n': OcFormat.count(row.here)})}' : league;
  }

  /// the last line of a match room (not its hint)
  String? matchPreview(OcRoomRow row) => row.previewKind == OcPreviewKind.hint ? null : row.preview;

  // ---- actions ----
  Future<void> open(OcRoom r) async {
    if (onBreak) return locator<ToastService>().show(t('app.pausedToast'), kind: OcToastKind.info);
    await _nav.navigateToConversationView(roomId: r.id);
  }

  void search() => _nav.navigateToSearchView();

  /// my role may create groups or channels (the team always)
  bool get canCreate => !guest && (chat.canEdit || (chat.perms?.createGroups ?? false) || (chat.perms?.createChannels ?? false));
  void newRoom() => _nav.navigateToRoomFormView();

  /// the team: help chats waiting for an answer
  bool get team => chat.canEdit;
  int get waiting => chat.waitingThreads.length;
  void inbox() => _nav.navigateToTeamInboxView();

  void dock(int i) {
    if (i != 0) _toast.show(t('app.soon'));
  }

  /// B6: what can be done with a row (long-press)
  /// B6: the row lifts with its actions (no sheet); [preview] is the row as drawn
  Future<void> rowActions(OcRoomRow row, {Widget? preview}) async {
    final r = row.room, g = r.group;
    final options = <OcMenuAction>[
      if (chat.canFile(r))
        chat.isPinned(r.id)
            ? OcMenuAction(id: 'unpin', label: t('app.unpin'), icon: Icons.push_pin_rounded)
            : OcMenuAction(id: 'pin', label: t('app.pin'), icon: Icons.push_pin_outlined),
      if (row.unread > 0) OcMenuAction(id: 'read', label: t('app.markRead'), icon: Icons.done_rounded),
      if (g != null && !guest && g.status == ApiGroupStatus.member)
        row.muted
            ? OcMenuAction(id: 'unmute', label: t('push.unmuteGroup'), icon: Icons.notifications_active_outlined)
            : OcMenuAction(id: 'mute', label: t('push.muteGroup'), icon: Icons.notifications_off_outlined),
      if (chat.canFile(r))
        chat.isArchived(r.id)
            ? OcMenuAction(id: 'unarchive', label: t('app.unarchive'), icon: Icons.unarchive_outlined)
            : OcMenuAction(id: 'archive', label: t('app.archive'), icon: Icons.archive_outlined),
      if (g != null && g.status == ApiGroupStatus.member && !g.isOwner && !chat.canEdit) OcMenuAction(id: 'leave', label: t('groups.leave'), icon: Icons.logout_rounded, danger: true),
    ];
    if (options.isEmpty) return;
    final res = await _menus.show(title: preview == null ? r.title : null, preview: preview, actions: options, closeLabel: t('md.close'));
    switch (res) {
      case 'pin':
      case 'unpin':
        await _guard(() => chat.setPin(r.id, res == 'pin'));
      case 'archive':
        if (await _guard(() => chat.setArchive(r.id, true))) _toast.show(t('app.archivedDone'), kind: OcToastKind.ok);
      case 'unarchive':
        await _guard(() => chat.setArchive(r.id, false));
      case 'read':
        await chat.markSeen(r.id);
      case 'mute':
      case 'unmute':
        await _guard(() => chat.setMuted(r.id, res == 'mute'));
      case 'leave':
        final ok = await _dialogs.showCustomDialog(
          variant: DialogType.confirm,
          title: t('groups.leaveConfirm', {'name': r.title}),
          mainButtonTitle: t('groups.leave'),
          secondaryButtonTitle: t('search.cancel'),
          data: true,
        );
        if (ok?.confirmed == true) {
          final done = await _guard(() => chat.leave(g!.id));
          if (done) _toast.show(t('groups.left', {'name': r.title}), kind: OcToastKind.ok);
        }
    }
  }

  // ---- J2 while you were away ----
  bool get catchUp => !guest && !onBreak && chat.catchUpReady;

  /// "1 match · 3 chats since 17:30"
  String get catchUpLine {
    final n = chat.catchUpMatches().length, c = chat.catchUpChats().length;
    return [
      if (n > 0) t(n == 1 ? 'app.matchN1' : 'app.matchN', {'n': n}),
      if (c > 0) t(c == 1 ? 'app.chatN1' : 'app.chatN', {'n': c}),
    ].join(' · ');
  }

  void openCatchUp() => _nav.navigateToCatchUpView();
  Future<void> dismissCatchUp() => chat.doneCatchUp();

  // ---- B6 the archive: a row at the bottom of All, opening its own list ----
  int get archivedCount => guest ? 0 : chat.archivedRows().length;
  void openArchive() => _nav.navigateToArchivedView();

  Future<bool> _guard(Future<void> Function() work) async {
    try {
      await work();
      return true;
    } on OcError catch (e) {
      _toast.show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
      return false;
    }
  }

  // ---- account: members open F1; guests get sign in / create account ----
  Future<void> account() async {
    if (!guest) {
      await _nav.navigateToAccountView();
      return;
    }
    final res = await _menus.show(
      title: t('app.guestTitle'),
      align: OcMenuAlign.end,
      closeLabel: t('md.close'),
      actions: [
        OcMenuAction(id: 'signup', label: t('auth.submitSignUp'), icon: Icons.person_add_alt_rounded),
        OcMenuAction(id: 'signin', label: t('auth.submitSignIn'), icon: Icons.login_rounded),
        OcMenuAction(id: 'language', label: t('app.language'), icon: Icons.language_rounded),
        if (OcEnv.devTools) OcMenuAction(id: 'gallery', label: t('app.devGallery'), icon: Icons.palette_outlined),
      ],
    );
    switch (res) {
      case 'signup':
        await _nav.navigateToSignUpView();
      case 'signin':
        await _nav.navigateToSignInView();
      case 'language':
        await _nav.navigateToLanguageView();
      case 'gallery':
        await _nav.navigateToFoundationsView();
    }
  }

  void signUp() => _nav.navigateToSignUpView();
  void signIn() => _nav.navigateToSignInView();
}
