import '../../../constants/oc_brand.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/translate_service.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/break_service.dart';
import '../../../services/call_service.dart';
import '../../../services/group_call_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/menu_service.dart';
import '../../../services/config_service.dart';
import '../../../services/e2ee_service.dart';
import '../../../constants/oc_features.dart';
import '../../../services/live_service.dart';
import '../../../services/session_service.dart';
import '../../../services/story_service.dart';
import '../story_post/story_post_viewmodel.dart';
import '../../../services/page_note_service.dart';
import '../../../utils/format.dart';
import '../../widgets/common/oc_message_menu.dart';
import '../../common/oc_form_model.dart';

/// How a room's picture is drawn.

/// B1 Chat list (B1m/B1l tabs, B3 online strip, B4 requests, B6 row actions). Members only: the app
/// has no guests.
class ChatListViewModel extends ReactiveViewModel with OcTexts {
  final chat = locator<ChatService>();
  final _live = locator<LiveService>();
  final _session = locator<SessionService>();
  final _config = locator<ConfigService>();
  final _nav = locator<NavigationService>();
  final _translate = locator<TranslateService>()..ready().ignore();
  final _menus = locator<MenuService>();
  final _dialogs = locator<DialogService>();
  final _notes = locator<PageNoteService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat, _live, _session, _config, _break, stories, calls, _groupCalls];

  // ---- stories (the Updates tab: mine first, then people with new ones, then the rest) ----
  final stories = locator<StoryService>();
  bool get showStories => !onBreak;
  String get myUid => chat.uid ?? '';
  List<String> get storyPeople => [for (final a in stories.others) a.uid];

  /// my ring: none when I have no story (a +), seen-style when I have some
  bool get hasMyStory => stories.mine.isNotEmpty;
  bool get postingStory => stories.posting != null;

  /// open someone's stories; the viewer goes on through the row
  void openStories(String uid) {
    final people = storyPeople;
    final i = people.indexOf(uid);
    if (i < 0) return;
    _nav.navigateToStoryViewerView(people: people, start: i);
  }

  /// watch my own story
  Future<void> openMyStory() async => _nav.navigateToStoryViewerView(people: [myUid], start: 0);

  Future<void> newStory(OcStoryStart start) async => _nav.navigateToStoryPostView(start: start);
  Future<void> openStoryPrivacy() async => _nav.navigateToStoryPrivacyView();

  OcRoomFilter filter = OcRoomFilter.all;

  /// I6: a folder tab picked (its id), else null
  String? folder;

  /// the tabs: the filters, then my folders (by id)
  void setFilter(Object tab) {
    if (tab is OcRoomFilter) {
      filter = tab;
      folder = null;
    } else if (tab is String) {
      folder = tab;
    }
    rebuildUi();
  }

  Object get selectedTab => folder != null && chat.folders.any((f) => f.id == folder) ? folder! : filter;

  /// nothing to show yet: the first chats are being kept on the phone and read back (only right after signing in)
  bool get loading => !chat.listReady && !onBreak;

  // ---- I7 on a break: chats paused, nobody sees me online ----
  final _break = locator<BreakService>();
  bool get onBreak => _break.on;
  String get breakUntil => _break.until == null ? '' : t('app.breakUntil', {'time': OcFormat.until(_break.until!, BreakService.now())});
  Future<void> endBreak() => _break.stop();
  String get siteName => OcBrand.name;
  String get myName => _session.name ?? '';
  String? get myGradient => chat.uid == null ? null : chat.profiles[chat.uid]?.gradient;
  String? get myPhoto => chat.uid == null ? null : chat.personPicture(chat.uid!).photo;

  /// the Chats tab: channels live in Updates (WhatsApp's way), so they are not listed here
  List<OcRoomRow> get rows => [for (final r in selectedTab is String ? chat.folderRows(folder!) : chat.rows(filter)) if (!r.room.channel) r];

  /// match tabs show cards
  bool get matchTab => selectedTab is OcRoomFilter && (filter == OcRoomFilter.matches || filter == OcRoomFilter.live || filter == OcRoomFilter.upcoming);

  String tabLabel(Object tab) {
    if (tab is String) {
      final f = chat.folders.where((x) => x.id == tab).firstOrNull;
      if (f == null) return '';
      final unread = chat.folderRows(f.id).fold<int>(0, (n, r) => n + r.unread);
      return unread > 0 && folder != f.id ? '${f.name} ${OcFormat.compact(unread)}' : f.name;
    }
    return _filterLabel(tab as OcRoomFilter);
  }

  String _filterLabel(OcRoomFilter f) => switch (f) {
        OcRoomFilter.all => t('chat.filter.all'),
        OcRoomFilter.matches => chat.matchUnread > 0 && filter != OcRoomFilter.matches ? '${t('chat.filter.matches')} ${OcFormat.compact(chat.matchUnread)}' : t('chat.filter.matches'),
        OcRoomFilter.live => chat.liveCount > 0 ? '${t('chat.filter.live')} ${chat.liveCount}' : t('chat.filter.live'),
        OcRoomFilter.upcoming => t('chat.filter.upcoming'),
        OcRoomFilter.groups => t('app.tab.groups'),
        OcRoomFilter.unread => t('app.tab.unread'),
      };

  /// the filters above the chats (groups have their own tab in the bottom menu)
  List<Object> get tabs => [
        OcRoomFilter.all,
        if (OcFeatures.matches) ...[OcRoomFilter.matches, OcRoomFilter.live, OcRoomFilter.upcoming],
        OcRoomFilter.unread,
        for (final f in chat.folders) f.id,
      ];

  // ---- I6 folders: move a chat, new folder, rename / delete from the tab ----
  Future<String?> _askName(String title, {String current = ''}) async {
    final r = await _dialogs.showCustomDialog(variant: DialogType.name, title: title, description: current, mainButtonTitle: t('app.editSave'), secondaryButtonTitle: t('search.cancel'));
    return r?.confirmed == true ? r!.data as String? : null;
  }

  /// the row menu's "Move to folder": my folders, a new one, or out of its folder
  Future<void> moveToFolder(OcRoom r) async {
    final now = chat.folderOf(r.id);
    final pick = await _menus.show(
      title: t('app.moveToFolder'),
      closeLabel: t('md.close'),
      actions: [
        for (final f in chat.folders) OcMenuAction(id: 'f:${f.id}', label: f.name, icon: f.id == now?.id ? Icons.check_rounded : Icons.folder_outlined),
        if (chat.folders.length < ChatService.maxFolders) OcMenuAction(id: 'new', label: t('app.newFolder'), icon: Icons.create_new_folder_outlined),
        if (now != null) OcMenuAction(id: 'out', label: t('app.outOfFolder', {'name': now.name}), icon: Icons.folder_off_outlined),
      ],
    );
    if (pick == null) return;
    if (pick == 'new') {
      final name = await _askName(t('app.newFolder'));
      if (name != null) await _guard(() => chat.createFolder(name, room: r.id));
    } else if (pick == 'out') {
      await _guard(() => chat.moveToFolder(r.id, null));
    } else if (pick.startsWith('f:')) {
      await _guard(() => chat.moveToFolder(r.id, pick.substring(2)));
    }
  }

  /// a folder tab held down: rename or delete it (its chats stay in All)
  Future<void> folderActions(Object tab) async {
    if (tab is! String) return;
    final f = chat.folders.where((x) => x.id == tab).firstOrNull;
    if (f == null) return;
    final pick = await _menus.show(
      title: f.name,
      closeLabel: t('md.close'),
      actions: [
        OcMenuAction(id: 'rename', label: t('app.renameFolder'), icon: Icons.edit_outlined),
        OcMenuAction(id: 'delete', label: t('app.deleteFolder'), icon: Icons.delete_outline_rounded, danger: true),
      ],
    );
    if (pick == 'rename') {
      final name = await _askName(t('app.renameFolder'), current: f.name);
      if (name != null) await _guard(() => chat.renameFolder(f.id, name));
    } else if (pick == 'delete') {
      final ok = await _dialogs.showCustomDialog(variant: DialogType.confirm, title: t('app.deleteFolderConfirm', {'name': f.name}), description: t('app.deleteFolderHint'), mainButtonTitle: t('app.deleteFolder'), secondaryButtonTitle: t('search.cancel'), data: true);
      if (ok?.confirmed == true && await _guard(() => chat.deleteFolder(f.id))) {
        if (folder == f.id) folder = null;
        rebuildUi();
      }
    }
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
  List<ApiGroup> get invites => chat.invites;
  bool get hasRequests => requests.isNotEmpty || invites.isNotEmpty;
  int get requestsN => requests.length + invites.length;

  /// the pictures on the card: people first, then groups
  List<OcRoomPicture> get requestsFaces => [
        for (final r in requests.take(2)) person(r.uid),
        for (final g in invites.take(2)) chat.roomPicture(OcRoom(id: OcRoomIds.group(g.id), kind: OcRoomKind.group, title: g.name, group: g)),
      ].take(2).toList();

  /// "2 chat requests · 1 invitation"
  String get requestsTitle => [
        if (requests.isNotEmpty) requests.length == 1 ? t('app.requests1') : t('app.requests', {'n': requests.length}),
        if (invites.isNotEmpty) invites.length == 1 ? t('invite.one') : t('invite.many', {'n': invites.length}),
      ].join(' · ');
  String get requestsWho {
    if (invites.isNotEmpty) return [for (final r in requests) chat.nameOf(r.uid), for (final g in invites) g.name].join(', ');
    final names = requests.take(2).map((r) => chat.nameOf(r.uid)).join(', ');
    final more = requests.length - 2;
    if (requests.length == 1) return t('app.requestsWho1', {'name': names});
    return more > 0 ? t('app.requestsWhoMore', {'names': names, 'n': more}) : t('app.requestsWho', {'names': names});
  }

  Future<void> openRequests() => _nav.navigateToRequestsView();

  Future<void> openPerson(String uid) => _nav.navigateToPersonView(uid: uid);

  // ---- rows ----
  OcRoomPicture picture(OcRoom r) => chat.roomPicture(r);

  /// a lock by the name: the chat is end-to-end encrypted (E2eeService)
  bool isLocked(OcRoom r) => locator<E2eeService>().sealedChat(r.id);

  String time(OcRoomRow row) => chat.listTime(row.ts);

  /// tags by a chat's name: none for now (channels sit under their own heading, the team chat's name says who it is)
  List<String> tags(OcRoom r) => const [];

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
    if (onBreak) return locator<PageNoteService>().say(t('app.pausedToast'), problem: false);
    await _nav.navigateToConversationView(roomId: r.id);
  }

  void search() => _nav.navigateToSearchView();

  /// my role may create groups (the team always); first who is in it, then its name
  bool get canCreate => chat.canCreate(ApiGroupKind.group);
  void newRoom() => _nav.navigateToNewGroupView();

  /// Chats: new chat (my contacts, new group, find people)
  void newChat() => _nav.navigateToNewChatView();

  /// The floating button of the tab on screen (WhatsApp's): Chats → new chat, Updates → a story from the camera,
  /// Groups → new group, Calls → new call. None on the other tabs, or for what my role can't do.
  ({IconData icon, String label, VoidCallback onTap})? get fab => switch (homeTab) {
        OcHomeTab.chats => (icon: Icons.add_comment_outlined, label: t('chat.newChat'), onTap: newChat),
        OcHomeTab.updates when showStories => (icon: Icons.photo_camera_outlined, label: t('stories.add'), onTap: () => newStory(OcStoryStart.camera)),
        OcHomeTab.groups when canCreate => (icon: Icons.group_add_outlined, label: t('groups.new'), onTap: newRoom),
        OcHomeTab.calls => (icon: Icons.add_call, label: t('calls.new'), onTap: newCall),
        _ => null,
      };

  /// "New channel" in Updates
  bool get canCreateChannel => chat.canCreate(ApiGroupKind.channel);
  void newChannel() => _nav.navigateToChannelFormView();

  /// the bottom menu, left to right (WhatsApp's way): Chats, Updates, Groups, what is switched on in `OcFeatures`,
  /// Calls. Settings are behind my picture at the top.
  List<OcHomeTab> get homeTabs => [
        OcHomeTab.chats,
        OcHomeTab.updates,
        OcHomeTab.groups,
        if (OcFeatures.matches) OcHomeTab.matches,
        if (OcFeatures.streaming) ...[OcHomeTab.watch, OcHomeTab.radio],
        if (OcFeatures.calls) OcHomeTab.calls,
      ];

  /// the tab on screen (an index of [homeTabs])
  int tabIndex = 0;

  /// where the home pages are while a finger swipes them (1.4 = between the 2nd and 3rd), so the dock's pill follows
  final swipe = ValueNotifier<double?>(null);

  @override
  void dispose() {
    swipe.dispose();
    super.dispose();
  }
  OcHomeTab get homeTab => homeTabs[tabIndex];

  static const _built = {OcHomeTab.chats, OcHomeTab.updates, OcHomeTab.groups, OcHomeTab.calls};

  void dock(int i) {
    final tab = homeTabs[i];
    if (_built.contains(tab)) {
      tabIndex = i;
      rebuildUi();
    } else {
      _notes.say(t('app.soon'));   // switched on in OcFeatures but not built yet
    }
  }

  /// B6: what can be done with a row (long-press)
  /// B6: the row lifts with its actions (no sheet); [preview] is the row as drawn
  Future<void> rowActions(OcRoomRow row, {Widget? preview, Rect? from}) async {
    final r = row.room, g = r.group;
    final options = <OcMenuAction>[
      if (chat.canFile(r))
        chat.isPinned(r.id)
            ? OcMenuAction(id: 'unpin', label: t('app.unpin'), icon: Icons.push_pin_rounded)
            : OcMenuAction(id: 'pin', label: t('app.pin'), icon: Icons.push_pin_outlined),
      if (row.isUnread)
        OcMenuAction(id: 'read', label: t('app.markRead'), icon: Icons.done_rounded)
      else if (!r.isMatch && chat.canClear(r.id))
        OcMenuAction(id: 'unread', label: t('app.markUnread'), icon: Icons.mark_chat_unread_outlined),
      if (g != null && g.status == ApiGroupStatus.member)
        row.muted
            ? OcMenuAction(id: 'unmute', label: t('push.unmuteGroup'), icon: Icons.notifications_active_outlined)
            : OcMenuAction(id: 'mute', label: t('push.muteGroup'), icon: Icons.notifications_off_outlined),
      if (chat.canFile(r))
        chat.isArchived(r.id)
            ? OcMenuAction(id: 'unarchive', label: t('app.unarchive'), icon: Icons.unarchive_outlined)
            : OcMenuAction(id: 'archive', label: t('app.archive'), icon: Icons.archive_outlined),
      OcMenuAction(id: 'wallpaper', label: t('app.themeWall'), icon: Icons.wallpaper_rounded),
      if (_translate.can(r.id)) OcMenuAction(id: 'translate', label: t('tr.chat'), hint: _translate.auto(r.id) ? t('tr.autoOn') : null, icon: Icons.translate_rounded),
      if (chat.canFile(r)) OcMenuAction(id: 'folder', label: t('app.moveToFolder'), hint: chat.folderOf(r.id)?.name, icon: Icons.folder_outlined),
      if (!r.isMatch && chat.canClear(r.id)) OcMenuAction(id: 'clear', label: t('app.clearChat'), icon: Icons.cleaning_services_outlined, danger: true),
      if (g != null && g.status == ApiGroupStatus.member && !g.isOwner && !chat.canEdit) OcMenuAction(id: 'leave', label: roomText(g.kind, 'groups.leave'), icon: Icons.logout_rounded, danger: true),
    ];
    if (options.isEmpty) return;
    final res = await _menus.show(title: preview == null ? r.title : null, preview: preview, from: from, actions: options, closeLabel: t('md.close'));
    switch (res) {
      case 'pin':
      case 'unpin':
        await _guard(() => chat.setPin(r.id, res == 'pin'));
      case 'folder':
        await moveToFolder(r);
      case 'wallpaper':
        await locator<NavigationService>().navigateToWallpaperView(room: r.id);
      case 'translate':
        await locator<NavigationService>().navigateToTranslateLangView(room: r.id);
      case 'archive':
        await _guard(() => chat.setArchive(r.id, true));   // (it leaves the list: that says it)
      case 'unarchive':
        await _guard(() => chat.setArchive(r.id, false));
      case 'read':
        await chat.markSeen(r.id);
      case 'unread':
        await chat.markUnread(r.id);
      case 'clear':
        final sure = await _dialogs.showCustomDialog(
          variant: DialogType.confirm,
          title: t('app.clearChatConfirm', {'name': r.title}),
          description: t('app.clearChatText'),
          mainButtonTitle: t('app.clearChat'),
          secondaryButtonTitle: t('search.cancel'),
          data: true,
        );
        if (sure?.confirmed == true) await chat.clearChat(r.id);   // (the row says it)
      case 'mute':
      case 'unmute':
        await _guard(() => chat.setMuted(r.id, res == 'mute'));
      case 'leave':
        final ok = await _dialogs.showCustomDialog(
          variant: DialogType.confirm,
          title: roomText(g?.kind, 'groups.leaveConfirm', {'name': r.title}),
          description: roomText(g?.kind, 'groups.leaveText'),
          mainButtonTitle: roomText(g?.kind, 'groups.leave'),
          secondaryButtonTitle: t('search.cancel'),
          data: true,
        );
        if (ok?.confirmed == true) {
          await _guard(() => chat.leave(g!.id));
        }
    }
  }

  // ---- J2 while you were away ----
  bool get catchUp => OcFeatures.matches && !onBreak && chat.catchUpReady;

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
  int get archivedCount => chat.archivedRows().length;
  void openArchive() => _nav.navigateToArchivedView();

  Future<bool> _guard(Future<void> Function() work) async {
    try {
      await work();
      return true;
    } on OcError catch (e) {
      _notes.say(e.message ?? t('auth.err.generic'));
      return false;
    }
  }

  // ---- account: F1 ----
  Future<void> account() => _nav.navigateToAccountView();

  // ---- Groups and Updates tabs: the same rows as the chat list ----
  /// my groups (not channels), as the chat list orders them
  List<OcRoomRow> get groupRows => [for (final r in chat.rows(OcRoomFilter.groups)) if (!r.room.channel) r];

  /// Find channels / Find groups
  void findChannels() => _nav.navigateToFindGroupsView(channels: true);
  void findGroups() => _nav.navigateToFindGroupsView(channels: false);

  /// the channels I follow (the Updates tab)
  List<OcRoomRow> get channelRows => [for (final r in chat.rows(OcRoomFilter.groups)) if (r.room.channel) r];

  // ---- Calls tab ----
  final calls = locator<CallService>();
  final _groupCalls = locator<GroupCallService>();

  /// calls without a group that go on without me (I left, or didn't answer): I can still go in
  List<ApiGroupCall> get openCalls => _groupCalls.open;
  String openCallNames(ApiGroupCall c) => _groupCalls.titleOf(c);
  bool openCallVideo(ApiGroupCall c) => c.kind == ApiMessageCallKind.video;
  void joinCall(ApiGroupCall c) => _groupCalls.join(c.room);
  List<ApiCallInfo> get callHistory => calls.history;
  bool missedCall(ApiCallInfo c) => CallService.missed(c);

  /// "Today, 14:05" / "Yesterday" / a date, as in the chat list
  String callTime(ApiCallInfo c) => chat.listTime(c.at);

  /// "Incoming · 2:31", "Outgoing", "Missed"
  String callLine(ApiCallInfo c) {
    final dir = missedCall(c) ? t('calls.missed') : c.out ? t('calls.outgoing') : t('calls.incoming');
    return c.duration > 0 ? '$dir · ${OcFormat.duration(c.duration)}' : dir;
  }

  /// the Calls tab: one-to-one and group calls together, newest first
  List<OcCallRow> get callRows => [
        for (final c in callHistory)
          OcCallRow(id: c.id, who: person(c.withValue), at: c.at, line: callLine(c), missed: missedCall(c), out: c.out, video: c.kind == ApiMessageCallKind.video, call: c),
        for (final g in calls.groupHistory)
          OcCallRow(
            id: g.id,
            who: _groupPicture(g),
            at: g.at,
            line: g.missed ? t('gcall.missed') : (g.duration > 0 ? '${t('gcall.short')} · ${OcFormat.duration(g.duration)}' : t('gcall.short')),
            missed: g.missed,
            out: g.by == chat.uid,
            video: g.kind == ApiMessageCallKind.video,
            group: g,
          ),
      ]..sort((a, b) => b.at - a.at);

  OcRoom? _roomOf(String id) => chat.rooms.where((r) => r.id == id).firstOrNull;
  List<String> _peopleOf(ApiGroupCallInfo g) => [for (final u in g.invited ?? const <String>[]) if (u != chat.uid) u];
  OcRoomPicture _groupPicture(ApiGroupCallInfo g) {
    // (without a group: its people)
    if (_peopleOf(g) case final who when who.isNotEmpty) {
      final first = chat.personPicture(who.first);
      return (name: _groupCalls.namesOf(who), gradient: first.gradient, photo: who.length == 1 ? first.photo : null, online: false);
    }
    final r = _roomOf(g.room);
    // (a group I left: the call stays in my history, without its name)
    return r == null ? (name: t(g.kind == ApiMessageCallKind.video ? 'gcall.video' : 'gcall.voice'), gradient: null, photo: null, online: false) : chat.roomPicture(r);
  }

  /// a tap on a call: call this person back; a group's call opens its chat (calling again is asked there); a call of
  /// several people without a group: which of them to call (those I have a private chat with)
  Future<void> openCall(OcCallRow c) async {
    if (c.call != null) return callBack(c.call!);
    if (c.group!.invited != null) {
      final who = [for (final u in _peopleOf(c.group!)) if (chat.contacts.contains(u)) u];
      if (who.isEmpty) return callActions(c);
      final uid = await _menus.show(
        title: t('gcall.again'),
        actions: [for (final u in who) OcMenuAction(id: u, label: chat.nameOf(u), icon: c.video ? Icons.videocam_outlined : Icons.call_outlined)],
        closeLabel: t('md.close'),
      );
      if (uid != null) await calls.start(uid, video: c.video);
      return;
    }
    final r = _roomOf(c.group!.room);
    if (r != null) await _nav.navigateToConversationView(roomId: r.id);
  }

  /// New call: my contacts, to call one
  void newCall() => _nav.navigateToNewCallView();

  /// call this person back (the same kind of call)
  void callBack(ApiCallInfo c) => calls.start(c.withValue, video: c.kind == ApiMessageCallKind.video);

  /// a call row held down: remove it from my history
  Future<void> callActions(OcCallRow c) async {
    final id = await _menus.show(
      title: c.who.name,
      actions: [OcMenuAction(id: 'remove', label: t('calls.remove'), icon: Icons.delete_outline_rounded, danger: true)],
      closeLabel: t('md.close'),
    );
    if (id == 'remove') await calls.remove([c.id]);
  }
}

/// One line of the Calls tab: a call with one person ([call]) or in a group ([group]).
class OcCallRow {
  const OcCallRow({required this.id, required this.who, required this.at, required this.line, required this.missed, required this.out, required this.video, this.call, this.group});

  final String id, line;
  final OcRoomPicture who;
  final int at;
  final bool missed, out, video;
  final ApiCallInfo? call;
  final ApiGroupCallInfo? group;
}
